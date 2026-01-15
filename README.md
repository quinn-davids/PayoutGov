# PayoutGov

A shareholder voting protocol for dividend policy decisions and capital distribution strategies featuring oracle-fed yield optimization and automated payout mechanisms built on the Stacks blockchain.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)

## Overview

PayoutGov is a decentralized governance protocol that enables shareholders to collectively decide on dividend distributions and yield strategies. The protocol implements a token-based voting system where shareholders can propose, vote on, and execute capital distribution decisions.

The protocol features:
- Fungible governance tokens representing shareholder stakes
- Time-bound proposal voting with quorum and approval thresholds
- Oracle integration for dynamic yield rate optimization
- Automated dividend distribution with epoch-based claiming

## Features

### Governance System
- **Proposal Creation**: Shareholders can create dividend proposals and yield strategy proposals
- **Weighted Voting**: Votes are weighted by share ownership
- **Quorum Requirements**: 20% of total shares must participate for a valid vote
- **Approval Threshold**: 51% approval needed for proposals to pass
- **Voting Period**: Approximately 10 days (1,440 blocks)

### Share Management
- **Fungible Token Standard**: Shares are implemented as SIP-010 compatible fungible tokens
- **Share Issuance**: Contract owner can issue shares to shareholders
- **Share Transfers**: Shareholders can freely transfer shares between accounts

### Oracle Integration
- **External Yield Data**: Oracle can provide real-time yield rate updates
- **Rate Limits**: Maximum yield rate capped at 100% (10,000 basis points)
- **Update Tracking**: All oracle updates are timestamped

### Payout Automation
- **Epoch-Based Distributions**: Dividends are distributed in discrete epochs
- **Pro-Rata Distribution**: Payouts calculated based on share ownership
- **Cooldown Period**: Approximately 1 day (144 blocks) between payouts
- **Claim Mechanism**: Shareholders must claim their dividends per epoch

### Treasury Management
- **Deposit Functionality**: Anyone can deposit STX to the treasury
- **Balance Tracking**: Real-time treasury balance monitoring
- **Protected Withdrawals**: Only through approved proposals

## Technical Specifications

| Parameter | Value | Description |
|-----------|-------|-------------|
| Blockchain | Stacks | Built on Bitcoin via Stacks |
| Language | Clarity 3 | Smart contract language |
| Voting Period | 1,440 blocks | ~10 days |
| Quorum | 20% | Minimum participation required |
| Approval Threshold | 51% | Minimum votes for passage |
| Payout Cooldown | 144 blocks | ~1 day between payouts |
| Max Yield Rate | 10,000 | 100% in basis points |
| Basis Points | 10,000 | 100% = 10,000 BP |

### Proposal Types

| Type | Constant | Description |
|------|----------|-------------|
| Dividend | u1 | Distribute treasury funds to shareholders |
| Yield Strategy | u2 | Modify the target yield rate |
| Parameter Change | u3 | Reserved for future parameter updates |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-ALREADY-INITIALIZED | Contract already initialized |
| u102 | ERR-NOT-INITIALIZED | Contract not yet initialized |
| u103 | ERR-PROPOSAL-NOT-FOUND | Invalid proposal ID |
| u104 | ERR-PROPOSAL-EXPIRED | Voting period has ended |
| u105 | ERR-PROPOSAL-ACTIVE | Proposal still in voting period |
| u106 | ERR-ALREADY-VOTED | User has already voted |
| u107 | ERR-INSUFFICIENT-SHARES | Not enough shares for action |
| u108 | ERR-INVALID-AMOUNT | Invalid amount specified |
| u109 | ERR-PAYOUT-NOT-READY | No payout available to claim |
| u110 | ERR-NO-CLAIMABLE-AMOUNT | Nothing to claim |
| u111 | ERR-ORACLE-NOT-SET | Oracle address not configured |
| u112 | ERR-INVALID-YIELD-RATE | Yield rate exceeds maximum |
| u113 | ERR-COOLDOWN-ACTIVE | Payout cooldown in effect |
| u114 | ERR-TRANSFER-FAILED | STX transfer failed |
| u115 | ERR-PROPOSAL-NOT-PASSED | Proposal did not pass |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) - For running tests
- [Stacks Wallet](https://www.hiro.so/wallet) - For deployment

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/PayoutGov.git
cd PayoutGov
```

2. Navigate to the contract directory:
```bash
cd PayoutGov_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
clarinet test
```

5. Check contract syntax:
```bash
clarinet check
```

### Development Console

Launch the interactive Clarinet console for testing:
```bash
clarinet console
```

## Usage Examples

### Initialize the Contract

```clarity
;; Initialize with 1,000,000 microSTX in treasury
(contract-call? .PayoutGov initialize u1000000)
```

### Issue Shares

```clarity
;; Issue 1,000 shares to a shareholder (owner only)
(contract-call? .PayoutGov issue-shares 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u1000)
```

### Transfer Shares

```clarity
;; Transfer 100 shares to another address
(contract-call? .PayoutGov transfer-shares u100 tx-sender 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG)
```

### Set Oracle Address

```clarity
;; Configure oracle address (owner only)
(contract-call? .PayoutGov set-oracle 'ST3NBRSFKX28FQ2ZJ1MAKX58HKHSDGNV5N7R21XCP)
```

### Update Yield Rate (Oracle)

```clarity
;; Update yield rate to 7.5% (750 basis points)
(contract-call? .PayoutGov update-yield-rate u750)
```

### Create a Dividend Proposal

```clarity
;; Propose a 500,000 microSTX dividend distribution
(contract-call? .PayoutGov create-dividend-proposal
    "Q4 Dividend Distribution"
    "Distribute Q4 profits to all shareholders based on stake ownership"
    u500000)
```

### Create a Yield Strategy Proposal

```clarity
;; Propose changing the target yield to 8%
(contract-call? .PayoutGov create-yield-strategy-proposal
    "Increase Target Yield"
    "Adjust portfolio allocation to target 8% annual yield"
    u800)
```

### Vote on a Proposal

```clarity
;; Vote in favor of proposal #1
(contract-call? .PayoutGov vote u1 true)

;; Vote against proposal #1
(contract-call? .PayoutGov vote u1 false)
```

### Execute Proposals

```clarity
;; Execute a passed dividend proposal
(contract-call? .PayoutGov execute-dividend-proposal u1)

;; Execute a passed yield strategy proposal
(contract-call? .PayoutGov execute-yield-strategy-proposal u2)
```

### Claim Dividends

```clarity
;; Claim your dividend payout for the current epoch
(contract-call? .PayoutGov claim-dividend)
```

### Deposit to Treasury

```clarity
;; Deposit 100,000 microSTX to treasury
(contract-call? .PayoutGov deposit-to-treasury u100000)
```

### Query Protocol Status

```clarity
;; Get overall protocol status
(contract-call? .PayoutGov get-protocol-status)
;; Returns: {initialized, total-shares, treasury-balance, current-yield-rate, current-epoch, proposal-count}

;; Get shareholder information
(contract-call? .PayoutGov get-shareholder-info 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Get proposal details
(contract-call? .PayoutGov get-proposal u1)

;; Get proposal voting status
(contract-call? .PayoutGov get-proposal-status u1)

;; Get claimable dividend amount
(contract-call? .PayoutGov get-claimable-amount tx-sender)

;; Get oracle information
(contract-call? .PayoutGov get-oracle-info)

;; Get current payout information
(contract-call? .PayoutGov get-payout-info)
```

## Contract Functions

### Administrative Functions

| Function | Access | Description |
|----------|--------|-------------|
| `initialize` | Owner | Initialize contract with treasury balance |
| `issue-shares` | Owner | Mint and issue shares to shareholders |
| `set-oracle` | Owner | Configure the oracle address |

### Oracle Functions

| Function | Access | Description |
|----------|--------|-------------|
| `update-yield-rate` | Oracle | Update the current yield rate |

### Shareholder Functions

| Function | Access | Description |
|----------|--------|-------------|
| `transfer-shares` | Sender | Transfer shares to another address |
| `create-dividend-proposal` | Shareholders | Create a dividend distribution proposal |
| `create-yield-strategy-proposal` | Shareholders | Create a yield strategy proposal |
| `vote` | Shareholders | Vote on an active proposal |
| `claim-dividend` | Shareholders | Claim dividend for current epoch |
| `deposit-to-treasury` | Anyone | Deposit STX to the treasury |

### Execution Functions

| Function | Access | Description |
|----------|--------|-------------|
| `execute-dividend-proposal` | Anyone | Execute a passed dividend proposal |
| `execute-yield-strategy-proposal` | Anyone | Execute a passed yield strategy proposal |

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-protocol-status` | Get overall protocol state |
| `get-shareholder-info` | Get shareholder details |
| `get-proposal` | Get full proposal data |
| `get-proposal-status` | Get proposal voting status |
| `get-vote` | Get vote details for a voter |
| `get-claimable-amount` | Get claimable dividend amount |
| `get-oracle-info` | Get oracle configuration |
| `get-payout-info` | Get current payout state |
| `has-claimed-epoch` | Check if address claimed epoch |
| `get-share-balance` | Get share token balance |
| `get-total-shares` | Get total share supply |

## Deployment Guide

### Testnet Deployment

1. Configure your Stacks testnet wallet in `settings/Devnet.toml`:
```toml
[accounts.deployer]
mnemonic = "your testnet mnemonic here"
balance = 100000000000000
```

2. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

### Mainnet Deployment

1. Create a mainnet deployment plan:
```bash
clarinet deployments generate --mainnet
```

2. Review and customize `deployments/default.mainnet-plan.yaml`

3. Deploy with your mainnet wallet:
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

### Post-Deployment Steps

1. Initialize the contract with treasury funds:
```clarity
(contract-call? .PayoutGov initialize u<initial-treasury-amount>)
```

2. Set up the oracle address:
```clarity
(contract-call? .PayoutGov set-oracle '<oracle-principal>)
```

3. Issue initial shares to founding shareholders:
```clarity
(contract-call? .PayoutGov issue-shares '<shareholder-principal> u<share-amount>)
```

4. Deposit additional funds to treasury as needed:
```clarity
(contract-call? .PayoutGov deposit-to-treasury u<amount>)
```

## Security Notes

### Access Control

- **Contract Owner**: The deploying address becomes the permanent contract owner with exclusive rights to initialize the contract, issue shares, and configure the oracle
- **Oracle**: A designated address that can update yield rates; should be a trusted data provider or multi-sig
- **Shareholders**: Any address holding shares can vote and claim dividends

### Important Considerations

1. **Immutable Owner**: The contract owner is set at deployment and cannot be changed. Ensure the deploying wallet is properly secured or consider using a multi-sig

2. **Oracle Trust**: The oracle has significant influence over yield rates. Use a reputable oracle service or implement a decentralized oracle solution

3. **Voting Security**: Votes are weighted by share balance at voting time. Large shareholders have proportionally more influence

4. **Cooldown Protection**: The 144-block cooldown between payouts prevents rapid treasury depletion

5. **Quorum Requirements**: The 20% quorum ensures meaningful participation before proposals can pass

6. **Integer Arithmetic**: All calculations use integer math with basis points (10,000 = 100%) to maintain precision

7. **Reentrancy**: The contract follows checks-effects-interactions pattern for STX transfers

### Recommendations

- Use a hardware wallet or multi-sig for the contract owner account
- Implement time-locks for large proposals in production
- Consider implementing emergency pause functionality for critical situations
- Audit all oracle data sources before trusting yield rate updates
- Monitor voting patterns for potential governance attacks
- Ensure adequate treasury reserves before executing large dividend proposals

### Audit Status

This contract has not been formally audited. Use at your own risk. A professional security audit is recommended before mainnet deployment with significant value.

## License

MIT License

## Contributing

Contributions are welcome. Please submit issues and pull requests to the repository.

## Support

For questions and support, please open an issue in the GitHub repository.
