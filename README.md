# BoardVote

Board governance contract enabling executive compensation approval and director selection through committee-gated voting and multi-signature authorization.

## Overview

BoardVote is a Clarity smart contract designed for corporate governance on the Stacks blockchain. It provides a secure, transparent framework for board-level decision making, including executive compensation approval, director elections and removals, and policy changes. The contract implements a dual-layer authorization system combining committee-gated voting with multi-signature execution requirements.

## Features

### Committee-Gated Proposal System
- Only authorized committee members can create proposals
- Support for multiple committee types (governance, compensation, etc.)
- Committee member management with type classification

### Multi-Signature Authorization
- Minimum 3 signatures required for proposal execution (configurable)
- Prevents unilateral execution of approved proposals
- Full signature tracking and verification

### Board Voting Mechanism
- Exclusive voting rights for board members
- One vote per member per proposal
- Configurable approval threshold (default 50%)
- Time-bound voting periods (~7 days default)

### Proposal Types
1. **Compensation Approval** - Executive salary and bonus packages
2. **Director Election** - Adding new board members
3. **Director Removal** - Removing existing board members
4. **Policy Change** - General governance policy modifications

### Comprehensive State Management
- Full proposal lifecycle tracking (Active, Approved, Rejected, Executed, Expired)
- Historical compensation records
- Vote and signature audit trails

## Technical Specifications

| Parameter | Value |
|-----------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Default Voting Duration | 1008 blocks (~7 days) |
| Minimum Signatures | 3 |
| Default Approval Threshold | 50% (5000/10000) |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-ALREADY-MEMBER | Address is already a member |
| u102 | ERR-NOT-MEMBER | Address is not a member |
| u103 | ERR-PROPOSAL-NOT-FOUND | Proposal ID does not exist |
| u104 | ERR-PROPOSAL-EXPIRED | Voting period has ended |
| u105 | ERR-ALREADY-VOTED | Member has already voted |
| u106 | ERR-PROPOSAL-NOT-ACTIVE | Proposal is not in active state |
| u107 | ERR-INSUFFICIENT-SIGNATURES | Not enough multi-sig authorizations |
| u108 | ERR-ALREADY-SIGNED | Member has already signed |
| u109 | ERR-INVALID-PROPOSAL-TYPE | Invalid proposal type specified |
| u110 | ERR-PROPOSAL-NOT-APPROVED | Proposal has not been approved |
| u111 | ERR-ALREADY-EXECUTED | Proposal has already been executed |
| u112 | ERR-NOT-COMMITTEE-MEMBER | Caller is not a committee member |
| u113 | ERR-INVALID-AMOUNT | Invalid or missing amount parameter |
| u114 | ERR-INVALID-DURATION | Invalid voting duration specified |

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- Node.js v16 or higher (for testing)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd BoardVote
```

2. Install dependencies:
```bash
cd BoardVote_contract
npm install
```

3. Verify installation:
```bash
clarinet check
```

## Usage Examples

### Initialize the Contract

After deployment, the contract owner must initialize the contract:

```clarity
(contract-call? .BoardVote initialize)
```

### Managing Board Members

Add a new board member (owner only):
```clarity
(contract-call? .BoardVote add-board-member 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

Remove a board member (owner only):
```clarity
(contract-call? .BoardVote remove-board-member 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Managing Committee Members

Add a committee member with type:
```clarity
(contract-call? .BoardVote add-committee-member
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
    "compensation")
```

### Creating Proposals

Create a compensation proposal:
```clarity
(contract-call? .BoardVote create-proposal
    u1                                              ;; PROPOSAL-TYPE-COMPENSATION
    "CEO Annual Compensation 2024"                  ;; title
    "Proposal to approve CEO base salary package"   ;; description
    (some 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)  ;; target executive
    (some u500000000000)                            ;; amount in microSTX
    (some u1008))                                   ;; voting duration in blocks
```

Create a director election proposal:
```clarity
(contract-call? .BoardVote create-proposal
    u2                                              ;; PROPOSAL-TYPE-DIRECTOR-ELECTION
    "Elect New Board Director"                      ;; title
    "Proposal to elect Jane Smith as board member"  ;; description
    (some 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG)  ;; nominee
    none                                            ;; no amount needed
    none)                                           ;; default duration
```

### Voting on Proposals

Cast a vote (board members only):
```clarity
;; Vote in favor
(contract-call? .BoardVote cast-vote u1 true)

;; Vote against
(contract-call? .BoardVote cast-vote u1 false)
```

### Finalizing and Executing Proposals

After the voting period ends, finalize the proposal:
```clarity
(contract-call? .BoardVote finalize-proposal u1)
```

Add multi-sig authorization (committee members):
```clarity
(contract-call? .BoardVote add-signature u1)
```

Execute the approved proposal (after sufficient signatures):
```clarity
(contract-call? .BoardVote execute-proposal u1)
```

### Read-Only Queries

```clarity
;; Get proposal details
(contract-call? .BoardVote get-proposal u1)

;; Check board membership
(contract-call? .BoardVote check-board-member 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Get vote details
(contract-call? .BoardVote get-vote u1 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Check execution eligibility
(contract-call? .BoardVote can-execute-proposal u1)

;; Get compensation record
(contract-call? .BoardVote get-compensation 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Get governance parameters
(contract-call? .BoardVote get-approval-threshold)
(contract-call? .BoardVote get-required-signatures)
```

## Contract Functions Documentation

### Administrative Functions

| Function | Access | Description |
|----------|--------|-------------|
| `initialize` | Owner | Initialize contract, sets deployer as first board and committee member |
| `add-board-member` | Owner | Add a principal to the board |
| `remove-board-member` | Owner | Remove a principal from the board |
| `add-committee-member` | Owner | Add a principal to a committee with type designation |
| `remove-committee-member` | Owner | Remove a principal from committees |
| `set-required-signatures` | Owner | Update minimum signatures required (min: 3) |
| `set-approval-threshold` | Owner | Update voting approval threshold |
| `transfer-ownership` | Owner | Transfer contract ownership to new principal |

### Proposal Functions

| Function | Access | Description |
|----------|--------|-------------|
| `create-proposal` | Committee | Create a new proposal with type, details, and optional duration |
| `cast-vote` | Board | Vote for or against an active proposal |
| `finalize-proposal` | Public | Finalize voting after expiration, sets approved/rejected status |
| `add-signature` | Committee | Add multi-sig authorization to approved proposal |
| `execute-proposal` | Public | Execute approved proposal with sufficient signatures |

### Read-Only Functions

| Function | Returns | Description |
|----------|---------|-------------|
| `get-proposal` | Proposal tuple or none | Full proposal details by ID |
| `check-board-member` | bool | Check if address is board member |
| `check-committee-member` | bool | Check if address is committee member |
| `get-committee-member-info` | Committee info or none | Committee member details including type |
| `get-vote` | Vote tuple or none | Get specific vote by proposal and voter |
| `get-signature-count` | uint | Number of signatures on a proposal |
| `has-signed` | bool | Check if address has signed a proposal |
| `get-compensation` | Compensation tuple or none | Get executive compensation record |
| `get-proposal-count` | uint | Total number of proposals created |
| `get-board-member-count` | uint | Current board member count |
| `get-committee-member-count` | uint | Current committee member count |
| `get-approval-threshold` | uint | Current approval threshold |
| `get-required-signatures` | uint | Current signature requirement |
| `get-contract-owner` | principal | Current contract owner |
| `can-execute-proposal` | bool | Check if proposal meets execution criteria |

## Deployment Guide

### Local Development

1. Start a local Clarinet console:
```bash
cd BoardVote_contract
clarinet console
```

2. Deploy and test interactively in the REPL.

### Testnet Deployment

1. Configure your deployment settings in `settings/Devnet.toml` or `settings/Testnet.toml`.

2. Deploy to testnet:
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet.

2. Configure `settings/Mainnet.toml` with appropriate values.

3. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

### Post-Deployment Steps

1. Call `initialize` to set up the contract owner as the first board and committee member.

2. Add additional board members using `add-board-member`.

3. Add committee members with appropriate types using `add-committee-member`.

4. Configure governance parameters if different from defaults:
   - `set-required-signatures` (minimum 3)
   - `set-approval-threshold` (default 50%)

## Testing

Run the test suite:
```bash
cd BoardVote_contract
npm test
```

Or using Clarinet directly:
```bash
clarinet test
```

## Security Notes

### Access Control
- Only the contract owner can add/remove board members and committee members
- Only committee members can create proposals
- Only board members can vote on proposals
- Only committee members can add multi-sig authorizations
- Ownership transfer is single-step (consider multi-sig for production)

### Multi-Signature Requirements
- Minimum of 3 signatures required for execution cannot be reduced below this threshold
- Signatures are non-revocable once added
- Each committee member can only sign once per proposal

### Voting Safeguards
- One vote per board member per proposal
- Votes cannot be changed after casting
- Voting is time-bounded with block-height expiration
- Proposals must be finalized before execution

### General Recommendations
- Audit the contract before mainnet deployment
- Start with a conservative approval threshold
- Maintain sufficient committee members to meet signature requirements
- Monitor proposal lifecycle for timely finalization
- Consider implementing proposal cancellation for emergency situations
- Back up private keys for all board and committee member accounts

### Known Limitations
- No delegation mechanism for voting
- No proposal amendment after creation
- Policy change execution is recorded on-chain but implementation is off-chain
- No automatic proposal expiration status update (requires explicit finalization)

## Project Structure

```
BoardVote/
├── README.md
├── .gitignore
└── BoardVote_contract/
    ├── Clarinet.toml
    ├── package.json
    ├── tsconfig.json
    ├── vitest.config.js
    ├── contracts/
    │   └── BoardVote.clar
    ├── settings/
    └── tests/
```

## License

This project is provided as-is for educational and development purposes. Review and customize according to your governance requirements before production use.
