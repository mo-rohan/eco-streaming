# Eco-Streaming Smart Contract

A Clarity smart contract for the Stacks blockchain that enables real-time streaming payments based on continuous carbon offset generation. This contract facilitates automated, block-by-block payments to carbon offset generators, creating a transparent and efficient mechanism for incentivizing environmental impact.

## Overview

Eco-streaming creates a direct financial connection between entities funding carbon offset initiatives and the generators producing verified carbon offsets. Payment streams flow automatically based on blockchain block progression, with authorized verifiers confirming actual carbon offset generation.

## Features

- **Real-time Streaming Payments**: Continuous payment flows calculated per block rather than one-time transactions
- **Carbon Offset Verification**: Authorized verifiers can record and validate carbon offset generation
- **Flexible Stream Management**: Create, pause, resume, and fund payment streams
- **Multi-party Architecture**: Supports payers, recipients (offset generators), and independent verifiers
- **Transparent Tracking**: Complete on-chain records of deposits, claims, and verified carbon offsets
- **Automatic Claim Calculation**: Smart calculation of claimable amounts based on time elapsed and available balance
- **User Stream Indexing**: Easy lookup of all streams associated with a user address

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity 3
- **Contract Version**: 1.0.0
- **Token**: STX (native Stacks token)

### Data Structures

**Streams**
- Stream ID (unique identifier)
- Payer and recipient addresses
- Rate per block (payment rate)
- Start block and last claim block
- Total deposited and claimed amounts
- Carbon offsets in kilograms
- Active status

**Verifiers**
- Principal address
- Authorization status

**Offset Records**
- Stream ID and block height
- Offset amount in kilograms
- Verifier identity
- Timestamp

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v2.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Stacks Wallet](https://www.hiro.so/wallet)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd eco-streaming
```

2. Navigate to the contract directory:
```bash
cd eco-streaming_contract
```

3. Install dependencies:
```bash
npm install
```

4. Check contract syntax:
```bash
clarinet check
```

5. Run tests:
```bash
clarinet test
```

## Usage Examples

### Creating a Payment Stream

```clarity
;; Create a stream paying 100 micro-STX per block with an initial deposit of 100,000 micro-STX
(contract-call? .eco-streaming create-stream
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; recipient
    u100                                          ;; rate-per-block
    u100000)                                      ;; initial-deposit
```

### Adding Funds to a Stream

```clarity
;; Add 50,000 micro-STX to stream #1
(contract-call? .eco-streaming deposit-to-stream
    u1       ;; stream-id
    u50000)  ;; amount
```

### Claiming Payments

```clarity
;; Recipient claims accumulated payments from stream #1
(contract-call? .eco-streaming claim-stream u1)
```

### Recording Carbon Offsets

```clarity
;; Authorized verifier records 500 kg of carbon offsets for stream #1
(contract-call? .eco-streaming record-carbon-offset
    u1     ;; stream-id
    u500)  ;; offsets-kg
```

### Managing Stream Status

```clarity
;; Pause a stream
(contract-call? .eco-streaming pause-stream u1)

;; Resume a stream
(contract-call? .eco-streaming resume-stream u1)
```

### Querying Stream Information

```clarity
;; Get stream details
(contract-call? .eco-streaming get-stream u1)

;; Check claimable amount
(contract-call? .eco-streaming get-claimable-amount u1)

;; Get total stream count
(contract-call? .eco-streaming get-stream-count)

;; Get user's stream by index
(contract-call? .eco-streaming get-user-stream
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
    u0)
```

## Contract Functions Documentation

### Public Functions

#### set-verifier
```clarity
(define-public (set-verifier (verifier principal) (authorized bool)))
```
**Access**: Contract owner only
**Description**: Authorizes or revokes verifier status for an address
**Parameters**:
- `verifier`: Principal address to modify
- `authorized`: Boolean indicating authorization status

**Returns**: `(ok true)` on success

---

#### create-stream
```clarity
(define-public (create-stream (recipient principal) (rate-per-block uint) (initial-deposit uint)))
```
**Access**: Any user
**Description**: Creates a new streaming payment to a recipient
**Parameters**:
- `recipient`: Address receiving the stream
- `rate-per-block`: Payment rate in micro-STX per block
- `initial-deposit`: Initial funding amount in micro-STX

**Returns**: `(ok stream-id)` on success

**Validation**:
- Rate must be greater than 0
- Initial deposit must be greater than 0

---

#### deposit-to-stream
```clarity
(define-public (deposit-to-stream (stream-id uint) (amount uint)))
```
**Access**: Stream payer only
**Description**: Adds additional funds to an existing stream
**Parameters**:
- `stream-id`: ID of the stream to fund
- `amount`: Amount in micro-STX to deposit

**Returns**: `(ok true)` on success

**Validation**:
- Caller must be the stream payer
- Amount must be greater than 0
- Stream must be active

---

#### claim-stream
```clarity
(define-public (claim-stream (stream-id uint)))
```
**Access**: Stream recipient only
**Description**: Claims accumulated payments from a stream
**Parameters**:
- `stream-id`: ID of the stream to claim from

**Returns**: `(ok true)` on success

**Validation**:
- Caller must be the stream recipient
- Stream must be active
- Claimable amount must be greater than 0

**Calculation**: Claims the lesser of:
- Blocks elapsed × rate per block
- Available balance (deposited - claimed)

---

#### record-carbon-offset
```clarity
(define-public (record-carbon-offset (stream-id uint) (offsets-kg uint)))
```
**Access**: Authorized verifiers only
**Description**: Records verified carbon offset generation for a stream
**Parameters**:
- `stream-id`: ID of the stream
- `offsets-kg`: Amount of carbon offsets in kilograms

**Returns**: `(ok true)` on success

**Validation**:
- Caller must be an authorized verifier
- Stream must be active
- Offset amount must be greater than 0

---

#### pause-stream
```clarity
(define-public (pause-stream (stream-id uint)))
```
**Access**: Stream payer only
**Description**: Pauses an active stream
**Parameters**:
- `stream-id`: ID of the stream to pause

**Returns**: `(ok true)` on success

---

#### resume-stream
```clarity
(define-public (resume-stream (stream-id uint)))
```
**Access**: Stream payer only
**Description**: Resumes a paused stream
**Parameters**:
- `stream-id`: ID of the stream to resume

**Returns**: `(ok true)` on success

**Note**: Resets last-claim-block to current block height to prevent retroactive claims

---

### Read-Only Functions

#### get-stream
```clarity
(define-read-only (get-stream (stream-id uint)))
```
Returns complete stream details or none if not found

---

#### get-claimable-amount
```clarity
(define-read-only (get-claimable-amount (stream-id uint)))
```
Calculates and returns the current claimable amount for a stream

---

#### is-verifier
```clarity
(define-read-only (is-verifier (verifier principal)))
```
Checks if an address is an authorized verifier

---

#### get-offset-record
```clarity
(define-read-only (get-offset-record (stream-id uint) (block-height-param uint)))
```
Retrieves carbon offset record for a specific stream at a specific block height

---

#### get-stream-count
```clarity
(define-read-only (get-stream-count))
```
Returns the total number of streams created

---

#### get-user-stream
```clarity
(define-read-only (get-user-stream (user principal) (index uint)))
```
Returns stream ID for a user at a given index

---

#### get-user-stream-count
```clarity
(define-read-only (get-user-stream-count (user principal)))
```
Returns total number of streams associated with a user

---

### Error Codes

- `u100`: Owner only operation
- `u101`: Stream not found
- `u102`: Unauthorized access
- `u103`: Invalid amount
- `u104`: Insufficient balance
- `u105`: Stream not active
- `u106`: Stream already exists
- `u107`: Invalid rate
- `u108`: Already verified

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Verify deployment:
```bash
clarinet console --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Review and audit the contract thoroughly

3. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

4. Initialize the contract:
   - Set authorized verifiers using `set-verifier`
   - Document the contract address for users

### Post-Deployment Checklist

- [ ] Verify contract deployment on explorer
- [ ] Authorize initial verifiers
- [ ] Test stream creation with small amounts
- [ ] Document contract principal for integration
- [ ] Set up monitoring for stream activities
- [ ] Prepare user documentation and guides

## Security Notes

### Access Control

- **Owner Functions**: Only contract deployer can authorize verifiers
- **Payer Functions**: Only stream creator can deposit funds, pause, or resume streams
- **Recipient Functions**: Only designated recipient can claim payments
- **Verifier Functions**: Only authorized verifiers can record carbon offsets

### Best Practices

1. **Initial Deposits**: Start with reasonable deposits that won't deplete too quickly
2. **Rate Setting**: Calculate rates carefully based on expected offset generation
3. **Regular Monitoring**: Recipients should claim regularly to avoid depleted streams
4. **Verifier Trust**: Only authorize reputable, independent carbon offset verifiers
5. **Pause Mechanism**: Use pause functionality if offset generation stops or issues arise

### Known Limitations

- Streams cannot be deleted, only paused
- No automatic refund mechanism for unclaimed funds
- Verifiers cannot revoke or edit previous offset records
- Rate changes require creating a new stream
- No built-in dispute resolution mechanism

### Audit Recommendations

Before mainnet deployment:
- Conduct formal security audit
- Perform extensive testnet testing
- Verify all mathematical calculations
- Test edge cases (zero balances, max uint values)
- Review access control thoroughly
- Test pause/resume cycle multiple times

## Development

### Running Tests

```bash
clarinet test
```

### Local Console

```bash
clarinet console
```

### Code Coverage

```bash
clarinet test --coverage
```

## Contributing

Contributions are welcome. Please:
1. Fork the repository
2. Create a feature branch
3. Add tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

## License

This project is provided as-is for educational and commercial purposes. Review and audit thoroughly before production use.

## Support

For issues, questions, or contributions, please open an issue in the repository or contact the development team.

---

Built with Clarity for the Stacks blockchain.
