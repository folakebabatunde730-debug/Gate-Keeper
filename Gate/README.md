# Access Registry (access-registry.clar)

A Clarity smart contract for tiered whitelist management with quota tracking, approval workflows, and capacity controls for NFT mints, token sales, and exclusive access programs.

## Overview

Access Registry provides a sophisticated whitelist system with four membership tiers, each offering different quota limits and privileges. Auto-approval for lower tiers and manual approval for premium tiers ensure flexible access control for various use cases like NFT launches, token presales, and community programs.

## Features

- **Four-Tier System**: Bronze, Silver, Gold, and Platinum membership levels
- **Tiered Quotas**: Different usage limits per tier (10 to 100 actions)
- **Capacity Management**: Maximum members per tier to maintain exclusivity
- **Approval Workflows**: Auto-approval for basic tiers, manual for premium
- **Quota Tracking**: Monitor and enforce usage limits per member
- **Referral System**: Track who referred new members
- **Application History**: Full audit trail of applications
- **Member Management**: Revoke access or upgrade tiers
- **Real-Time Analytics**: Track tier capacity and total whitelisted

## Use Cases

- **NFT Launches**: Tiered mint allowlists with quantity limits
- **Token Sales**: Presale whitelist with purchase quotas
- **DeFi Protocols**: Early access with transaction limits
- **Gaming**: Beta access tiers with different privileges
- **DAO Governance**: Tiered voting rights or proposal limits
- **Event Access**: VIP levels with different perks
- **Content Platforms**: Subscription tiers with usage limits
- **Marketplace Access**: Seller tiers with listing quotas

## Tier Structure

| Tier | Capacity | Quota Limit | Approval Required | Use Case |
|------|----------|-------------|-------------------|----------|
| **Bronze** | 1,000 | 10 actions | Auto | Public access |
| **Silver** | 500 | 25 actions | Auto | Standard users |
| **Gold** | 100 | 50 actions | Manual | Premium members |
| **Platinum** | 20 | 100 actions | Manual | VIP/Founders |

### Example: NFT Launch

```
Bronze (1,000 spots): Mint up to 10 NFTs
Silver (500 spots): Mint up to 25 NFTs
Gold (100 spots): Mint up to 50 NFTs
Platinum (20 spots): Mint up to 100 NFTs

Total Max Capacity: 1,620 whitelisted addresses
Total Max NFTs: 22,000 (if all quotas used)
```

## Contract Functions

### Public Functions

#### `apply-for-whitelist`
Apply for whitelist membership at a specific tier.

**Parameters:**
- `tier` (uint): Desired tier (u1=Bronze, u2=Silver, u3=Gold, u4=Platinum)
- `referrer` (optional principal): Address of referring member

**Returns:** Application ID (uint)

**Approval:** Bronze & Silver auto-approved, Gold & Platinum pending

**Example:**
```clarity
;; Apply for Silver tier with no referrer
(contract-call? .access-registry apply-for-whitelist u2 none)
;; Returns: (ok u0)  <- Application ID
;; Status: APPROVED immediately (Silver is auto-approved)

;; Apply for Gold tier with referrer
(contract-call? .access-registry apply-for-whitelist 
    u3 
    (some 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
)
;; Returns: (ok u1)
;; Status: PENDING (Gold requires manual approval)
```

#### `approve-application`
Approve a pending whitelist application (admin only).

**Parameters:**
- `application-id` (uint): Application to approve

**Returns:** Success boolean

**Restrictions:** Only contract owner, application must be pending

**Example:**
```clarity
;; Approve the Gold tier application
(contract-call? .access-registry approve-application u1)
;; Returns: (ok true)
;; User now has Gold tier access with 50 quota limit
```

#### `use-quota`
Use whitelist quota for an action (e.g., minting NFT).

**Parameters:**
- `amount` (uint): Quota amount to use

**Returns:** Success boolean

**Restrictions:** Must be whitelisted and active, within quota limit

**Example:**
```clarity
;; Mint 5 NFTs using whitelist quota
(contract-call? .access-registry use-quota u5)
;; Returns: (ok true)
;; Quota used: 5, Remaining: 20 (if Silver tier with 25 limit)

;; Try to mint 30 more (would exceed Silver's 25 limit)
(contract-call? .access-registry use-quota u30)
;; Returns: (err u1104)  <- err-quota-exceeded
```

#### `revoke-whitelist`
Revoke a member's whitelist access (admin only).

**Parameters:**
- `user` (principal): Member to revoke

**Returns:** Success boolean

**Restrictions:** Only contract owner

**Example:**
```clarity
;; Revoke access for policy violation
(contract-call? .access-registry revoke-whitelist 
    'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE
)
;; Returns: (ok true)
;; User's is-active flag set to false
```

#### `upgrade-tier`
Upgrade a member to a higher tier (admin only).

**Parameters:**
- `user` (principal): Member to upgrade
- `new-tier` (uint): Target tier (must be higher than current)

**Returns:** Success boolean

**Restrictions:** Only contract owner, new tier must be higher

**Example:**
```clarity
;; Upgrade loyal Bronze member to Silver
(contract-call? .access-registry upgrade-tier
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
    u2  ;; Silver tier
)
;; Returns: (ok true)
;; User's quota limit increased from 10 to 25
```

### Read-Only Functions

#### `get-member-info`
Retrieves complete member details.

**Parameters:**
- `user` (principal)

**Returns:** Member object
```clarity
{
    tier: uint,
    approved-at: uint,
    approved-by: principal,
    quota-used: uint,
    quota-limit: uint,
    referrer: (optional principal),
    is-active: bool
}
```

**Example:**
```clarity
(contract-call? .access-registry get-member-info tx-sender)
;; Returns: {
;;   tier: u2,           <- Silver
;;   approved-at: u1000,
;;   quota-used: u5,     <- Used 5 of 25
;;   quota-limit: u25,
;;   is-active: true
;; }
```

#### `get-tier-info`
Retrieves tier configuration and current status.

**Parameters:**
- `tier` (uint)

**Returns:** Tier config object
```clarity
{
    name: (string-ascii 16),
    max-capacity: uint,
    current-count: uint,
    quota-limit: uint,
    requires-approval: bool
}
```

**Example:**
```clarity
(contract-call? .access-registry get-tier-info u4)
;; Returns: {
;;   name: "Platinum",
;;   max-capacity: u20,
;;   current-count: u12,    <- 12 of 20 spots filled
;;   quota-limit: u100,
;;   requires-approval: true
;; }
```

#### `get-application-info`
Retrieves application details and status.

**Parameters:**
- `application-id` (uint)

**Returns:** Application object
```clarity
{
    applicant: principal,
    requested-tier: uint,
    applied-at: uint,
    status: uint,
    processed-by: (optional principal),
    referrer: (optional principal)
}
```

#### `get-user-applications`
Lists all applications submitted by a user.

**Parameters:**
- `user` (principal)

**Returns:** List of application IDs (up to 10)

#### `is-whitelisted`
Check if a user is currently whitelisted and active.

**Parameters:**
- `user` (principal)

**Returns:** Boolean

**Example:**
```clarity
(contract-call? .access-registry is-whitelisted tx-sender)
;; Returns: (ok true)  <- You're on the whitelist!
```

#### `get-quota-remaining`
Shows how much quota a member has left.

**Parameters:**
- `user` (principal)

**Returns:** Remaining quota amount

**Example:**
```clarity
(contract-call? .access-registry get-quota-remaining tx-sender)
;; Returns: (ok u20)  <- 20 actions remaining
```

#### `get-tier-members`
Lists all members in a specific tier.

**Parameters:**
- `tier` (uint)

**Returns:** List of member principals (up to 1,000)

**Example:**
```clarity
(contract-call? .access-registry get-tier-members u4)
;; Returns: [SP2J6Z..., SP3FBR..., ...]  <- All Platinum members
```

#### `get-total-whitelisted`
Returns total number of approved members across all tiers.

**Returns:** Total count

**Example:**
```clarity
(contract-call? .access-registry get-total-whitelisted)
;; Returns: (ok u487)  <- 487 total whitelisted members
```

## Status Codes

### Application Status
| Code | Status | Description |
|------|--------|-------------|
| u1 | PENDING | Awaiting approval |
| u2 | APPROVED | Approved and active |
| u3 | REJECTED | Application denied |
| u4 | REVOKED | Access revoked |

### Tier Codes
| Code | Tier | Description |
|------|------|-------------|
| u1 | BRONZE | Entry level, auto-approved |
| u2 | SILVER | Standard level, auto-approved |
| u3 | GOLD | Premium level, manual approval |
| u4 | PLATINUM | VIP level, manual approval |

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u1100 | err-owner-only | Only admin can perform action |
| u1101 | err-not-found | Member or application not found |
| u1102 | err-already-whitelisted | User already has whitelist |
| u1103 | err-not-whitelisted | User not on whitelist |
| u1104 | err-quota-exceeded | Exceeded quota limit |
| u1105 | err-tier-full | Tier at maximum capacity |
| u1106 | err-invalid-tier | Invalid tier specified |
| u1107 | err-pending-approval | Application still pending |
| u1108 | err-already-used | Application already processed |

## Complete Workflow Examples

### NFT Launch Whitelist

```clarity
;; === PROJECT SETUP ===

;; 1. Project announces NFT mint with 4 tiers
;; Bronze: Mint 10 NFTs at 5 tokens each
;; Silver: Mint 25 NFTs at 4 tokens each
;; Gold: Mint 50 NFTs at 3 tokens each
;; Platinum: Mint 100 NFTs at 2 tokens each

;; === COMMUNITY MEMBER APPLICATIONS ===

;; 2. Alice applies for Bronze (public sale)
(contract-call? .access-registry apply-for-whitelist u1 none)
;; Returns: (ok u0)
;; Auto-approved instantly!

;; 3. Check Alice's status
(contract-call? .access-registry get-member-info 'SP2J6Z...)
;; Returns: { tier: u1, quota-used: u0, quota-limit: u10, is-active: true }

;; 4. Bob applies for Silver with Alice's referral
(contract-call? .access-registry apply-for-whitelist 
    u2 
    (some 'SP2J6Z...)  ;; Alice referred Bob
)
;; Returns: (ok u1)
;; Auto-approved!

;; 5. Charlie applies for Gold (whale investor)
(contract-call? .access-registry apply-for-whitelist u3 none)
;; Returns: (ok u2)
;; Status: PENDING (requires manual approval)

;; 6. Check Charlie's application
(contract-call? .access-registry get-application-info u2)
;; Returns: { status: u1 (PENDING), requested-tier: u3 }

;; 7. Admin reviews and approves Charlie
(contract-call? .access-registry approve-application u2)
;; Charlie now has Gold tier with 50 NFT quota

;; === MINT DAY ===

;; 8. Check tier capacity before mint
(contract-call? .access-registry get-tier-info u1)
;; Returns: current-count: u847, max-capacity: u1000 (153 spots left)

;; 9. Alice mints 10 NFTs
(contract-call? .access-registry use-quota u10)
;; Returns: (ok true)

;; 10. Alice tries to mint 1 more (exceeds quota)
(contract-call? .access-registry use-quota u1)
;; Returns: (err u1104)  <- err-quota-exceeded

;; 11. Bob mints 15 NFTs (half his Silver quota)
(contract-call? .access-registry use-quota u15)
;; Returns: (ok true)

;; 12. Check Bob's remaining quota
(contract-call? .access-registry get-quota-remaining 'SP3FBR...)
;; Returns: (ok u10)  <- 10 of 25 remaining

;; 13. Charlie mints 50 NFTs (full Gold quota)
(contract-call? .access-registry use-quota u50)
;; Returns: (ok true)

;; === POST-MINT ANALYTICS ===

;; 14. Check total whitelisted
(contract-call? .access-registry get-total-whitelisted)
;; Returns: (ok u1475)  <- 1,475 total members

;; 15. View Gold tier members
(contract-call? .access-registry get-tier-members u3)
;; Returns: List of 89 Gold members

;; 16. Calculate mint success rate
;; Gold tier: 50 quota × 89 members = 4,450 max possible
;; Check actual usage via off-chain tracking
```

### Token Presale Whitelist

```clarity
;; === PRESALE SETUP ===

;; Token presale: $0.10 per token
;; Bronze: Buy up to 10,000 tokens ($1,000)
;; Silver: Buy up to 25,000 tokens ($2,500)
;; Gold: Buy up to 50,000 tokens ($5,000)
;; Platinum: Buy up to 100,000 tokens ($10,000)

;; 1. Early supporter applies for Platinum
(contract-call? .access-registry apply-for-whitelist u4 none)
;; Returns: (ok u0)
;; Status: PENDING (requires approval)

;; 2. Admin vets applicant and approves
(contract-call? .access-registry approve-application u0)
;; Platinum access granted!

;; 3. Check Platinum capacity
(contract-call? .access-registry get-tier-info u4)
;; Returns: current-count: u1, max-capacity: u20 (19 spots left)

;; 4. Supporter buys 50,000 tokens
(contract-call? .access-registry use-quota u50000)
;; Returns: (ok true)

;; 5. Tries to buy 60,000 more (would exceed 100k limit)
(contract-call? .access-registry use-quota u60000)
;; Returns: (err u1104)  <- Only 50k quota remaining
```

### Member Management

```clarity
;; === TIER UPGRADES ===

;; 1. Alice (Bronze) is a loyal community member
;; Admin upgrades her to Silver
(contract-call? .access-registry upgrade-tier 'SP2J6Z... u2)
;; Returns: (ok true)
;; Alice's quota increased from 10 to 25

;; 2. Verify Alice's upgrade
(contract-call? .access-registry get-member-info 'SP2J6Z...)
;; Returns: { tier: u2, quota-limit: u25, quota-used: u10 }
;; Previous usage carries over!

;; === REVOCATIONS ===

;; 3. Bob violated terms of service
(contract-call? .access-registry revoke-whitelist 'SP3FBR...)
;; Returns: (ok true)

;; 4. Check Bob's status
(contract-call? .access-registry is-whitelisted 'SP3FBR...)
;; Returns: (ok false)  <- No longer active

;; 5. Bob tries to use quota
(contract-call? .access-registry use-quota u5)
;; Returns: (err u1103)  <- err-not-whitelisted
```

### Referral Tracking

```clarity
;; === REFERRAL PROGRAM ===

;; 1. View all applications you referred
;; Check each application's referrer field
(contract-call? .access-registry get-application-info u5)
;; Returns: { referrer: (some 'SP2J6Z...), ... }

;; 2. Build off-chain referral leaderboard
;; Query all applications, count referrers
;; Top referrer: Alice with 25 referrals
;; Reward: Upgrade to Gold tier

(contract-call? .access-registry upgrade-tier 'SP2J6Z... u3)
;; Alice upgraded to Gold for referrals!
```

## Quota Strategy Guide

### For Project Organizers

**Setting Tier Quotas:**
```
Factor in:
- Total supply (NFTs, tokens, etc.)
- Desired distribution
- Price per tier
- Community size

Example NFT Launch (10,000 supply):
- Bronze: 10 each × 1,000 = 10,000 max (100% of supply)
- Silver: 25 each × 500 = 12,500 max (125% oversubscription)
- Gold: 50 each × 100 = 5,000 max
- Platinum: 100 each × 20 = 2,000 max
Total theoretical max: 29,500 (almost 3x supply)

Ensures sellout even if not all quotas used
```

**Setting Tier Capacity:**
```
Conservative: Limit to ensure exclusivity
Growth: Higher capacity for community growth
Balanced: Mix of both

Example:
- Bronze: 1,000 (accessibility)
- Silver: 500 (standard)
- Gold: 100 (exclusive)
- Platinum: 20 (ultra-exclusive)
```

### For Whitelist Members

**Choosing a Tier:**
```
Bronze: Minimum commitment, test the waters
Silver: Standard allocation, most popular
Gold: Serious participant, higher quota
Platinum: Maximum allocation, VIP status

Budget Check:
Silver tier: 25 NFTs × 5 tokens = 125 tokens needed
Can you afford it? If not, Bronze tier instead
```

## Real-World Applications

### NFT Generative Art Launch
```
Project: 10,000 NFT collection
Whitelist: 1,475 members across 4 tiers
Mint price: 5 tokens per NFT
Result: Sold out in 2 hours, $50,000 raised
Distribution: Fair across community tiers
```

### DeFi Token Presale
```
Token: 100M supply, 10M presale
Whitelist: 1,300 members
Price: $0.10 per token
Result: Raised $1M in presale
Vesting: 6-month lock for Platinum
```

### Gaming Beta Access
```
Game: New MMORPG launch
Whitelist: 1,620 beta testers
Quotas: Number of character slots
Tiers: Different class access levels
Result: Successful beta, balanced testing
```

## Advantages Over Simple Whitelists

✅ **Tiered Access**: Different privileges per member level  
✅ **Quota Management**: Prevent single-user dominance  
✅ **Capacity Control**: Maintain exclusivity per tier  
✅ **Approval Workflow**: Vet high-tier members  
✅ **Upgrade Path**: Reward loyal community members  
✅ **Referral Tracking**: Track growth and ambassadors  
✅ **Analytics**: Rich data on tier distribution  
✅ **Revocation**: Remove bad actors instantly  

## Security Considerations

- **Owner Control**: Only admin can approve, revoke, upgrade
- **Quota Enforcement**: Hard limits prevent abuse
- **Capacity Limits**: Tiers cannot exceed max capacity
- **Active Status**: Revoked members lose all access
- **Application Tracking**: Full audit trail
- **Single Membership**: One tier per address
- **Immutable History**: All actions recorded on-chain

## Limitations

- **No Tier Downgrade**: Can only upgrade, not downgrade
- **No Quota Refunds**: Used quota cannot be restored
- **Fixed Tier Config**: Cannot modify tier settings after deployment
- **Single Application**: Cannot apply for multiple tiers simultaneously
- **No Quota Transfer**: Cannot transfer quota to another address
- **Manual Approvals**: High-tier approvals require admin action

## Future Enhancements

- **Dynamic Tiers**: Add/remove tiers via governance
- **Quota Trading**: Transfer unused quota to others
- **Time-Based Quotas**: Quota refreshes monthly
- **Automated Approvals**: Criteria-based auto-approval for Gold/Platinum
- **Sub-Tiers**: Micro-tiers within main tiers
- **Staking Requirements**: Stake tokens for higher tiers
- **Merit Upgrades**: Automatic upgrades based on activity
- **Referral Rewards**: On-chain rewards for referrals
- **Tier Benefits**: NFT badges for each tier
- **Expiration**: Time-limited whitelist memberships

## Integration Example

```clarity
;; Building a whitelist-gated NFT mint

(define-public (mint-nft (quantity uint))
    (let
        (
            (is-member (unwrap! (contract-call? .access-registry is-whitelisted tx-sender) err-not-whitelisted))
            (quota-ok (try! (contract-call? .access-registry use-quota quantity)))
        )
        (asserts! is-member err-not-whitelisted)
        ;; Proceed with NFT minting
        (mint-nfts tx-sender quantity)
    )
)
```
