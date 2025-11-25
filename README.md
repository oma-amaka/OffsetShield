# OffsetShield

On-chain insurance coverage for carbon credit delivery and project performance risks on the Stacks blockchain.

## Overview

OffsetShield is a decentralized insurance protocol that provides financial protection for carbon credit projects against delivery failures and performance risks. The smart contract enables project owners to purchase insurance policies, file claims when issues arise, and receive payouts from a community-funded insurance pool. Insurers can contribute liquidity to the pool and earn premiums from policy sales.

## Features

- **Policy Purchase**: Project owners can purchase insurance coverage for their carbon credit projects with customizable coverage amounts and durations
- **Premium Calculation**: Automatic premium calculation based on coverage amount (5% of coverage) and policy duration (0.01 STX per block)
- **Claims Management**: File claims against active policies with detailed reasoning and specified claim amounts
- **Claims Adjudication**: Contract owner can approve or reject claims with automatic fund disbursement
- **Insurance Pool**: Community-funded pool where contributors provide liquidity to back insurance policies
- **Pool Contributions**: Anyone can contribute STX to the insurance pool to support coverage
- **Policy Management**: Track policy status throughout lifecycle (pending, active, claimed, expired, cancelled)
- **Ownership Verification**: Secure ownership tracking to ensure only policy holders can file claims
- **Comprehensive Reporting**: Read-only functions for querying policies, claims, pool balances, and contribution data

## Technical Specifications

### Blockchain
- **Network**: Stacks
- **Language**: Clarity
- **Clarity Version**: 3
- **Epoch**: Latest

### Policy Status Types
- `status-pending (0)`: Policy created but not yet active
- `status-active (1)`: Policy is active and coverage is in effect
- `status-claimed (2)`: A claim has been filed against the policy
- `status-expired (3)`: Policy duration has ended
- `status-cancelled (4)`: Policy was cancelled by the owner

### Claim Status Types
- `claim-pending (0)`: Claim filed and awaiting review
- `claim-approved (1)`: Claim approved and payout issued
- `claim-rejected (2)`: Claim rejected and policy restored to active

### Configuration Parameters
- **Minimum Premium**: 1 STX (1,000,000 microSTX)
- **Maximum Coverage**: 1,000,000 STX (1,000,000,000,000 microSTX)
- **Premium Formula**: (coverage-amount × 5%) + (duration-blocks × 0.01 STX)

### Data Structures

#### Policy
```clarity
{
    project-owner: principal,
    project-name: (string-ascii 100),
    coverage-amount: uint,
    premium-paid: uint,
    start-block: uint,
    end-block: uint,
    status: uint,
    carbon-credits: uint
}
```

#### Claim
```clarity
{
    policy-id: uint,
    claimant: principal,
    claim-amount: uint,
    reason: (string-ascii 500),
    status: uint,
    filed-at-block: uint,
    resolved-at-block: (optional uint)
}
```

#### Pool Contribution
```clarity
{
    amount: uint
}
```

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) v1.0 or higher
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (optional)
- Node.js v16+ (for testing)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/yourusername/OffsetShield.git
cd OffsetShield
```

2. Navigate to the contract directory:
```bash
cd OffsetShield_contract
```

3. Check the contract:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## Usage Examples

### Purchase an Insurance Policy

```clarity
(contract-call? .OffsetShield purchase-policy
    "Amazon Rainforest Preservation"  ;; project-name
    u100000000                         ;; coverage-amount (100 STX)
    u14400                             ;; duration-blocks (~100 days)
    u50000                             ;; carbon-credits
)
;; Returns: (ok u1) - policy ID
```

### Calculate Premium Before Purchase

```clarity
(contract-call? .OffsetShield calculate-premium
    u100000000  ;; coverage-amount (100 STX)
    u14400      ;; duration-blocks
)
;; Returns: 5000000 + 144000000 = 149000000 microSTX (149 STX)
```

### File a Claim

```clarity
(contract-call? .OffsetShield file-claim
    u1                                    ;; policy-id
    u50000000                             ;; claim-amount (50 STX)
    "Carbon credits not delivered as per agreement. Project verification failed."
)
;; Returns: (ok u1) - claim ID
```

### Contribute to Insurance Pool

```clarity
(contract-call? .OffsetShield contribute-to-pool
    u500000000  ;; amount (500 STX)
)
;; Returns: (ok true)
```

### Query Policy Details

```clarity
(contract-call? .OffsetShield get-policy u1)
;; Returns policy details or none
```

### Check Pool Balance

```clarity
(contract-call? .OffsetShield get-pool-balance)
;; Returns: (ok uint) - total pool balance in microSTX
```

### Verify Policy Status

```clarity
(contract-call? .OffsetShield is-policy-active u1)
;; Returns: (ok true) or (ok false)
```

## Contract Functions Documentation

### Public Functions

#### `purchase-policy`
Purchases an insurance policy for a carbon credit project.

**Parameters:**
- `project-name` (string-ascii 100): Name of the carbon credit project
- `coverage-amount` (uint): Maximum coverage in microSTX
- `duration-blocks` (uint): Policy duration in blocks
- `carbon-credits` (uint): Number of carbon credits covered

**Returns:** `(response uint uint)` - Policy ID on success

**Validations:**
- Coverage amount must be greater than 0
- Coverage must be >= minimum premium (1 STX)
- Coverage must be <= maximum coverage (1M STX)
- Duration must be greater than 0
- Carbon credits must be greater than 0

#### `file-claim`
Files a claim against an active insurance policy.

**Parameters:**
- `policy-id` (uint): ID of the policy to claim against
- `claim-amount` (uint): Amount claimed in microSTX
- `reason` (string-ascii 500): Detailed reason for the claim

**Returns:** `(response uint uint)` - Claim ID on success

**Validations:**
- Caller must be the policy owner
- Policy must be active
- Policy must not be expired
- Claim amount must be <= coverage amount
- Claim amount must be > 0

#### `approve-claim`
Approves a pending claim and issues payout (owner only).

**Parameters:**
- `claim-id` (uint): ID of the claim to approve

**Returns:** `(response bool uint)`

**Access:** Contract owner only

**Validations:**
- Caller must be contract owner
- Claim must be pending
- Pool must have sufficient funds

#### `reject-claim`
Rejects a pending claim and restores policy to active (owner only).

**Parameters:**
- `claim-id` (uint): ID of the claim to reject

**Returns:** `(response bool uint)`

**Access:** Contract owner only

**Validations:**
- Caller must be contract owner
- Claim must be pending

#### `contribute-to-pool`
Adds funds to the insurance pool.

**Parameters:**
- `amount` (uint): Amount to contribute in microSTX

**Returns:** `(response bool uint)`

**Validations:**
- Amount must be greater than 0

#### `withdraw-from-pool`
Withdraws contributions from the pool (owner only).

**Parameters:**
- `amount` (uint): Amount to withdraw in microSTX

**Returns:** `(response bool uint)`

**Access:** Contract owner only

**Validations:**
- Caller must be contract owner
- Contributor must have sufficient balance
- Pool must have sufficient funds

#### `cancel-policy`
Cancels an active policy before it is claimed.

**Parameters:**
- `policy-id` (uint): ID of the policy to cancel

**Returns:** `(response bool uint)`

**Validations:**
- Caller must be policy owner
- Policy must be active

### Read-Only Functions

#### `get-policy`
Retrieves policy details by policy ID.

**Parameters:**
- `policy-id` (uint)

**Returns:** `(optional {policy-data})`

#### `get-claim`
Retrieves claim details by claim ID.

**Parameters:**
- `claim-id` (uint)

**Returns:** `(optional {claim-data})`

#### `get-pool-contribution`
Retrieves pool contribution for a specific contributor.

**Parameters:**
- `contributor` (principal)

**Returns:** `(optional {amount: uint})`

#### `get-pool-balance`
Returns the total balance in the insurance pool.

**Returns:** `(response uint uint)`

#### `get-next-policy-id`
Returns the next available policy ID.

**Returns:** `(response uint uint)`

#### `get-next-claim-id`
Returns the next available claim ID.

**Returns:** `(response uint uint)`

#### `is-policy-active`
Checks if a policy is currently active and not expired.

**Parameters:**
- `policy-id` (uint)

**Returns:** `(response bool uint)`

#### `calculate-premium`
Calculates the premium for a given coverage amount and duration.

**Parameters:**
- `coverage-amount` (uint)
- `duration-blocks` (uint)

**Returns:** `uint` - Premium in microSTX

**Formula:** (coverage-amount × 5%) + (duration-blocks × 10,000)

#### `get-contract-owner`
Returns the contract owner's principal.

**Returns:** `(response principal uint)`

## Deployment Guide

### Local Development Network (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy the contract (automatically deployed in console):
```clarity
(contract-call? .OffsetShield get-contract-owner)
```

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deploy --testnet
```

3. Verify deployment:
```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Review and test thoroughly on testnet first

2. Configure mainnet settings in `settings/Mainnet.toml`

3. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

4. Verify contract deployment on Stacks Explorer

### Post-Deployment Steps

1. **Initialize Pool**: Contract owner should contribute initial liquidity
```clarity
(contract-call? .OffsetShield contribute-to-pool u1000000000)
```

2. **Configure Parameters**: Review minimum premium and maximum coverage settings

3. **Monitor Pool**: Regularly check pool balance to ensure sufficient liquidity for claims

4. **Set Up Monitoring**: Implement monitoring for claims, policy expirations, and pool balance

## Security Notes

### Access Control
- **Contract Owner Privileges**: Only the contract owner can approve/reject claims and withdraw from the pool
- **Policy Owner Rights**: Only policy owners can file claims and cancel their own policies
- **Pool Contributions**: Anyone can contribute to the insurance pool

### Security Considerations

1. **Premium Calculation**: The premium formula is fixed in the contract. Ensure adequate premiums are collected to maintain pool solvency.

2. **Pool Solvency**: Monitor the pool balance to ensure sufficient funds are available for claim payouts. The contract checks for sufficient funds before approving claims.

3. **Claim Verification**: Claims are manually reviewed and approved by the contract owner. Implement robust off-chain verification procedures before approving claims.

4. **Time-Based Validation**: Policies expire based on block height. Account for Stacks block time (~10 minutes) when setting durations.

5. **No Refund Mechanism**: Premiums are non-refundable. Policy cancellation does not return the premium paid.

6. **Single Owner**: The contract has a single owner with significant privileges. Consider implementing multi-sig or DAO governance for production use.

7. **No Upgrade Path**: The contract is immutable once deployed. Thoroughly test before mainnet deployment.

### Recommended Security Practices

- **Audit**: Conduct a professional security audit before mainnet deployment
- **Testing**: Implement comprehensive unit and integration tests
- **Monitoring**: Set up real-time monitoring for claims and pool balance
- **Documentation**: Maintain detailed documentation of claim approval criteria
- **Governance**: Consider implementing decentralized governance for claim approvals
- **Insurance**: Ensure the pool has adequate reserves to handle multiple simultaneous claims
- **Oracle Integration**: Consider integrating oracles for automated claim verification

### Known Limitations

1. **Centralized Claims**: Claim approval is centralized to the contract owner
2. **Static Premium**: Premium calculation cannot be updated without redeployment
3. **No Partial Claims**: Claims are all-or-nothing; partial claims are not supported
4. **Limited Pool Withdrawals**: Only the owner can withdraw, limiting liquidity provider flexibility
5. **No Yield Generation**: Pool funds do not generate yield while idle

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Caller is not the contract owner |
| u101 | err-not-found | Policy or claim not found |
| u102 | err-unauthorized | Caller is not authorized for this action |
| u103 | err-insufficient-funds | Insufficient funds in pool or contribution balance |
| u104 | err-policy-expired | Policy has expired |
| u105 | err-policy-not-active | Policy is not in active status |
| u106 | err-claim-already-exists | Claim already exists for this policy |
| u107 | err-invalid-amount | Invalid amount provided |
| u108 | err-policy-already-exists | Policy already exists |
| u109 | err-invalid-status | Invalid status for this operation |

## License

This project is licensed under the MIT License.

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Add tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with a clear description

## Support

For questions, issues, or suggestions:
- Open an issue on GitHub
- Contact the development team
- Review the Clarity documentation: https://docs.stacks.co/clarity

## Acknowledgments

Built on the Stacks blockchain using Clarity smart contract language. Part of the growing ecosystem of decentralized climate finance solutions.
