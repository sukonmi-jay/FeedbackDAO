# FeedbackDAO Smart Contract

## Overview
A complete on-chain feedback aggregation protocol for application improvements using token-weighted user voting and feature prioritization via oracle-fed usage analytics.

## Contract Features

### Core Functionality

1. **Feature Proposal System**
   - Users can propose new features with title and description
   - Requires minimum token balance to propose (default: 100 tokens)
   - Each feature gets a unique ID and tracks metadata

2. **Token-Weighted Voting**
   - Users vote with their token balance as weight
   - One vote per user per feature
   - Votes are immutable once cast
   - Only works on PROPOSED or ACTIVE features

3. **Oracle Integration**
   - Designated oracle can update usage analytics scores
   - Usage scores combine with votes to calculate priority
   - Owner-controlled oracle address

4. **Feature Prioritization**
   - Priority Score = Total Votes + Usage Analytics Score
   - Automatically updated when votes are cast or usage scores updated
   - Enables data-driven feature prioritization

### Feature Lifecycle States
- **PROPOSED (0)**: Initial state, accepts votes
- **ACTIVE (1)**: Active development, accepts votes
- **IMPLEMENTED (2)**: Feature completed
- **REJECTED (3)**: Feature declined

### Public Functions

#### User Functions
- `propose-feature(title, description)` - Create new feature request
- `vote-on-feature(feature-id, vote-weight)` - Cast weighted vote
- `transfer-tokens(recipient, amount)` - Transfer voting power

#### Admin Functions (Owner Only)
- `mint-tokens(recipient, amount)` - Issue voting tokens
- `update-feature-status(feature-id, new-status)` - Update feature state
- `set-oracle(new-oracle)` - Set oracle address
- `set-min-tokens-to-propose(new-min)` - Update minimum tokens required

#### Oracle Functions
- `update-usage-score(feature-id, usage-score)` - Update analytics score

### Read-Only Functions
- `get-feature(feature-id)` - Get feature details
- `get-vote(feature-id, voter)` - Get specific vote
- `get-user-balance(user)` - Get token balance
- `get-feature-priority(feature-id)` - Get priority score
- `get-feature-nonce()` - Get current feature count
- `get-min-tokens-to-propose()` - Get minimum required tokens
- `get-oracle-address()` - Get oracle address
- `has-voted(feature-id, voter)` - Check if user voted

## Data Structures

### Maps
- `features` - Feature metadata and voting totals
- `votes` - Individual vote records
- `user-tokens` - Token balances for voting power
- `feature-priorities` - Calculated priority scores

## Error Codes
- `u100` - Owner only operation
- `u101` - Feature not found
- `u102` - User already voted
- `u103` - Insufficient tokens
- `u104` - Invalid status
- `u105` - Unauthorized (oracle operations)
- `u106` - Invalid priority

## Compilation Status
✅ Contract compiles successfully with Clarity 3
✅ All syntax validated
✅ Ready for deployment

## Usage Example Flow
1. Owner mints tokens to users
2. Owner sets oracle address
3. Users propose features (requires min tokens)
4. Users vote on features with token weight
5. Oracle updates usage analytics scores
6. Priority scores automatically calculated
7. Owner updates feature status based on priority
