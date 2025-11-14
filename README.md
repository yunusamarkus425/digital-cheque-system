
A blockchain-based cheque replacement system that eliminates bounced payments through digital escrow mechanisms. This smart contract provides secure, verifiable, and reversible payment instruments on the Stacks blockchain.

## Overview

The Digital Cheque System replaces traditional paper cheques with blockchain-based digital equivalents. Each cheque is backed by escrowed funds, ensuring that payments cannot bounce due to insufficient funds. The system provides complete transparency, automatic fund holds, and flexible cancellation policies.

## Key Features

### Escrow-Backed Cheques
- Funds are locked in escrow when a cheque is issued
- Guarantees payment availability until expiration
- Prevents overdrafts and bounced payments

### Flexible Payment Instruments
- Set custom expiration dates for cheques
- Add optional memos for payment descriptions
- Support for partial or full cancellations
- Batch cheque issuance capabilities

### Security & Transparency
- Only designated recipients can deposit cheques
- Complete audit trail of all transactions
- Immutable record of issued, deposited, and cancelled cheques
- Protection against double-spending

### User Controls
- Issuers can cancel cheques before deposit
- Automatic refund of escrowed funds on expiration
- Query cheque status and details at any time
- Track total issued and deposited amounts

## Core Functionality

### Issuing Cheques
Users can issue digital cheques by locking funds in escrow. Each cheque requires:
- Recipient address
- Amount (minimum 1 STX)
- Expiration block height
- Optional memo

### Depositing Cheques
Recipients can deposit cheques at any time before expiration. The system:
- Verifies recipient identity
- Checks expiration status
- Transfers funds from escrow
- Records deposit timestamp

### Cancelling Cheques
Issuers maintain control over undeposited cheques and can:
- Cancel any cheque before deposit
- Receive immediate refund of escrowed funds
- Prevent unauthorized deposits

### Claiming Expired Funds
After a cheque expires without deposit, issuers can:
- Reclaim escrowed funds
- Close out expired cheques
- Clean up contract state

## Technical Details

### Data Storage
- Cheques stored in efficient map structures
- Unique sequential cheque IDs
- Comprehensive cheque metadata tracking
- User-level statistics and balances

### Error Handling
- Comprehensive error codes for all failure scenarios
- Input validation on all public functions
- Protection against common attack vectors

### Constants
- Minimum cheque amount: 1 STX
- All amounts in microSTX (1 STX = 1,000,000 microSTX)

## Use Cases

- **Business Payments**: Schedule payments to vendors with guaranteed funds
- **Rental Agreements**: Landlords receive guaranteed monthly payments
- **Freelance Work**: Clients escrow funds before work begins
- **Recurring Payments**: Set up future-dated payments with certainty
- **Refundable Deposits**: Security deposits that auto-return if unused

## Project Structure

```
digital-cheque-system/
├── contracts/
│   └── digital-cheque.clar
├── tests/
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── docs/
├── Clarinet.toml
├── package.json
└── README.md
```

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js (for testing)

### Installation
```bash
cd digital-cheque-system
clarinet check
```

### Testing
```bash
clarinet test
```

## Contract Functions

### Public Functions
- `issue-cheque`: Create new digital cheque with escrowed funds
- `deposit-cheque`: Recipient claims cheque funds
- `cancel-cheque`: Issuer cancels undeposited cheque
- `claim-expired-cheque`: Issuer reclaims funds from expired cheque

### Read-Only Functions
- `get-cheque-details`: Retrieve complete cheque information
- `get-user-stats`: View user's issued and deposited totals
- `get-cheque-count`: Get total number of cheques issued
- `get-escrowed-balance`: Check user's total escrowed funds
- `is-cheque-valid`: Verify if cheque can be deposited

## Security Considerations

- All funds are held in contract escrow until deposit or cancellation
- Only the designated recipient can deposit a cheque
- Expired cheques automatically become invalid
- No re-entrancy vulnerabilities
- All state changes are atomic

## License

MIT License

## Support

For questions or issues, please refer to the Clarity documentation at https://docs.stacks.co/clarity
