;; title: FeedbackDAO
;; version: 1.0.0
;; summary: On-chain feedback aggregation protocol for application improvements
;; description: Token-weighted user voting and feature prioritization via oracle-fed usage analytics

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-voted (err u102))
(define-constant err-insufficient-tokens (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-invalid-priority (err u106))

;; Feature status constants
(define-constant STATUS-PROPOSED u0)
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-IMPLEMENTED u2)
(define-constant STATUS-REJECTED u3)

;; data vars
(define-data-var feature-nonce uint u0)
(define-data-var min-tokens-to-propose uint u100)
(define-data-var oracle-address (optional principal) none)

;; data maps

;; Feature requests with metadata
(define-map features
  { feature-id: uint }
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    status: uint,
    total-votes: uint,
    created-at: uint,
    usage-score: uint  ;; Oracle-fed usage analytics score
  }
)

;; Token-weighted votes for each feature
(define-map votes
  { feature-id: uint, voter: principal }
  {
    weight: uint,
    voted-at: uint
  }
)

;; User token balances for voting power
(define-map user-tokens
  { user: principal }
  { balance: uint }
)

;; Feature priority scores (calculated from votes + usage analytics)
(define-map feature-priorities
  { feature-id: uint }
  { priority-score: uint }
)

;; read only functions

;; Get feature details
(define-read-only (get-feature (feature-id uint))
  (map-get? features { feature-id: feature-id })
)

;; Get user's vote on a feature
(define-read-only (get-vote (feature-id uint) (voter principal))
  (map-get? votes { feature-id: feature-id, voter: voter })
)

;; Get user's token balance
(define-read-only (get-user-balance (user principal))
  (default-to { balance: u0 } (map-get? user-tokens { user: user }))
)

;; Get feature priority score
(define-read-only (get-feature-priority (feature-id uint))
  (map-get? feature-priorities { feature-id: feature-id })
)

;; Get current feature nonce
(define-read-only (get-feature-nonce)
  (var-get feature-nonce)
)

;; Get minimum tokens required to propose
(define-read-only (get-min-tokens-to-propose)
  (var-get min-tokens-to-propose)
)

;; Get oracle address
(define-read-only (get-oracle-address)
  (var-get oracle-address)
)

;; Check if user has voted on a feature
(define-read-only (has-voted (feature-id uint) (voter principal))
  (is-some (map-get? votes { feature-id: feature-id, voter: voter }))
)

;; public functions

;; Mint tokens to user (simplified for demo - in production, this would be more controlled)
(define-public (mint-tokens (recipient principal) (amount uint))
  (let
    (
      (current-balance (get balance (get-user-balance recipient)))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set user-tokens
      { user: recipient }
      { balance: (+ current-balance amount) }
    ))
  )
)

;; Propose a new feature
(define-public (propose-feature (title (string-ascii 100)) (description (string-ascii 500)))
  (let
    (
      (user-balance (get balance (get-user-balance tx-sender)))
      (new-feature-id (+ (var-get feature-nonce) u1))
    )
    ;; Check if user has enough tokens to propose
    (asserts! (>= user-balance (var-get min-tokens-to-propose)) err-insufficient-tokens)

    ;; Create the feature
    (map-set features
      { feature-id: new-feature-id }
      {
        proposer: tx-sender,
        title: title,
        description: description,
        status: STATUS-PROPOSED,
        total-votes: u0,
        created-at: stacks-block-height,
        usage-score: u0
      }
    )

    ;; Initialize priority score
    (map-set feature-priorities
      { feature-id: new-feature-id }
      { priority-score: u0 }
    )

    ;; Increment nonce
    (var-set feature-nonce new-feature-id)

    (ok new-feature-id)
  )
)

;; Vote on a feature with token-weighted voting
(define-public (vote-on-feature (feature-id uint) (vote-weight uint))
  (let
    (
      (feature (unwrap! (map-get? features { feature-id: feature-id }) err-not-found))
      (user-balance (get balance (get-user-balance tx-sender)))
      (current-votes (get total-votes feature))
      (current-priority (default-to { priority-score: u0 }
        (map-get? feature-priorities { feature-id: feature-id })))
    )
    ;; Check if user hasn't voted already
    (asserts! (is-none (map-get? votes { feature-id: feature-id, voter: tx-sender }))
      err-already-voted)

    ;; Check if user has enough tokens
    (asserts! (>= user-balance vote-weight) err-insufficient-tokens)

    ;; Check if feature is in valid status for voting
    (asserts! (or (is-eq (get status feature) STATUS-PROPOSED)
                  (is-eq (get status feature) STATUS-ACTIVE))
      err-invalid-status)

    ;; Record the vote
    (map-set votes
      { feature-id: feature-id, voter: tx-sender }
      {
        weight: vote-weight,
        voted-at: stacks-block-height
      }
    )

    ;; Update feature total votes
    (map-set features
      { feature-id: feature-id }
      (merge feature { total-votes: (+ current-votes vote-weight) })
    )

    ;; Update priority score (votes + usage score)
    (map-set feature-priorities
      { feature-id: feature-id }
      { priority-score: (+ (+ current-votes vote-weight) (get usage-score feature)) }
    )

    (ok true)
  )
)

;; Update feature status (owner only)
(define-public (update-feature-status (feature-id uint) (new-status uint))
  (let
    (
      (feature (unwrap! (map-get? features { feature-id: feature-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-status STATUS-REJECTED) err-invalid-status)

    (ok (map-set features
      { feature-id: feature-id }
      (merge feature { status: new-status })
    ))
  )
)

;; Update usage analytics score (oracle only)
(define-public (update-usage-score (feature-id uint) (usage-score uint))
  (let
    (
      (feature (unwrap! (map-get? features { feature-id: feature-id }) err-not-found))
      (current-priority (default-to { priority-score: u0 }
        (map-get? feature-priorities { feature-id: feature-id })))
      (oracle (var-get oracle-address))
    )
    ;; Check if oracle is set and caller is oracle
    (asserts! (is-some oracle) err-unauthorized)
    (asserts! (is-eq tx-sender (unwrap-panic oracle)) err-unauthorized)

    ;; Update usage score
    (map-set features
      { feature-id: feature-id }
      (merge feature { usage-score: usage-score })
    )

    ;; Recalculate priority score (total votes + usage score)
    (map-set feature-priorities
      { feature-id: feature-id }
      { priority-score: (+ (get total-votes feature) usage-score) }
    )

    (ok true)
  )
)

;; Set oracle address (owner only)
(define-public (set-oracle (new-oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set oracle-address (some new-oracle)))
  )
)

;; Update minimum tokens required to propose (owner only)
(define-public (set-min-tokens-to-propose (new-min uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set min-tokens-to-propose new-min))
  )
)

;; Transfer tokens between users (for voting power trading)
(define-public (transfer-tokens (recipient principal) (amount uint))
  (let
    (
      (sender-balance (get balance (get-user-balance tx-sender)))
      (recipient-balance (get balance (get-user-balance recipient)))
    )
    (asserts! (>= sender-balance amount) err-insufficient-tokens)

    ;; Update sender balance
    (map-set user-tokens
      { user: tx-sender }
      { balance: (- sender-balance amount) }
    )

    ;; Update recipient balance
    (map-set user-tokens
      { user: recipient }
      { balance: (+ recipient-balance amount) }
    )

    (ok true)
  )
)

;; private functions

;; Calculate feature priority based on votes and usage
(define-private (calculate-priority (vote-count uint) (usage-score uint))
  (+ vote-count usage-score)
)
