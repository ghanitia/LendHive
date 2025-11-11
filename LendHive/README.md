# LendHive - Decentralized P2P Lending Protocol

![Stacks](https://img.shields.io/badge/Stacks-Blockchain-5546FF)
![Clarity](https://img.shields.io/badge/Language-Clarity-blue)
![License](https://img.shields.io/badge/License-MIT-green)

LendHive is a decentralized peer-to-peer lending protocol built on the Stacks blockchain using Clarity smart contracts. It enables trustless borrowing and lending with collateral-backed loans, automated repayments, and default protection.

## Features

### Core Functionality

- **Collateralized Lending**: Borrowers must provide at least 150% collateral to protect lenders
- **Flexible Loan Terms**: Customizable loan amounts, interest rates, and durations
- **Automated Repayment**: Smart contract handles repayment distribution including platform fees
- **Default Protection**: Lenders can claim collateral if loans aren't repaid on time
- **Transparent Statistics**: Track total loans, volume, and individual user metrics
- **Platform Fees**: Configurable fee structure (default 2.5%)

### Key Benefits

- **Trustless**: No intermediaries required
- **Non-custodial**: Users maintain control of their assets
- **Transparent**: All transactions on-chain and verifiable
- **Secure**: Built with Clarity's security-first design principles
- **Fair**: Overcollateralization protects lenders from default risk

## How It Works

### For Borrowers

1. **Create Loan Request**: Specify loan amount, collateral, interest rate, and duration
2. **Lock Collateral**: Collateral is held in escrow by the smart contract
3. **Receive Funds**: Once a lender funds your loan, receive STX immediately
4. **Repay Loan**: Repay principal + interest before the due date
5. **Reclaim Collateral**: Upon successful repayment, collateral is returned

### For Lenders

1. **Browse Loans**: View available loan requests with terms
2. **Fund Loan**: Transfer STX to fund a loan you find attractive
3. **Earn Interest**: Receive principal + interest when borrower repays
4. **Default Protection**: Claim collateral if borrower fails to repay on time

### Loan Lifecycle

```
PENDING → FUNDED → REPAID ✓
              ↓
          DEFAULTED ✗
```

## Contract Architecture

### Data Structures

#### Loan Map
```clarity
{
    borrower: principal,
    lender: (optional principal),
    amount: uint,
    collateral: uint,
    interest-rate: uint,
    duration: uint,
    status: uint,
    created-at: uint,
    funded-at: (optional uint),
    repaid-at: (optional uint),
    due-block: (optional uint)
}
```

#### Loan Statuses
- `STATUS_PENDING (0)`: Loan created, awaiting funding
- `STATUS_FUNDED (1)`: Loan funded, awaiting repayment
- `STATUS_REPAID (2)`: Loan successfully repaid
- `STATUS_DEFAULTED (3)`: Loan defaulted, collateral claimed

### Interest Rate Format

Interest rates are expressed in basis points:
- 100 basis points = 1%
- 500 basis points = 5%
- 1000 basis points = 10%

### Collateral Requirements

Minimum collateral: **150% of loan amount**

Example:
- Loan amount: 1000 STX
- Minimum collateral: 1500 STX

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0+)
- [Node.js](https://nodejs.org/) (v16+)
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/yourusername/lendhive.git
cd lendhive
```

2. Initialize Clarinet project:
```bash
clarinet new lendhive
cd lendhive
```

3. Copy the contract:
```bash
cp path/to/lendhive.clar contracts/lendhive.clar
```

4. Update `Clarinet.toml`:
```toml
[contracts.lendhive]
path = "contracts/lendhive.clar"
```

5. Check the contract:
```bash
clarinet check
```

## Usage

### Creating a Loan Request

```clarity
(contract-call? .lendhive create-loan-request 
    u1000000  ;; 1 STX loan amount (in microSTX)
    u1500000  ;; 1.5 STX collateral (in microSTX)
    u500      ;; 5% interest rate
    u1000     ;; Duration in blocks (~7 days)
)
```

### Funding a Loan

```clarity
(contract-call? .lendhive fund-loan u1)  ;; Fund loan ID 1
```

### Repaying a Loan

```clarity
(contract-call? .lendhive repay-loan u1)  ;; Repay loan ID 1
```

### Claiming Defaulted Loan

```clarity
(contract-call? .lendhive claim-defaulted-loan u1)
```

### Canceling Unfunded Loan

```clarity
(contract-call? .lendhive cancel-loan-request u1)
```

## Functions Reference

### Public Functions

#### `create-loan-request`
Creates a new loan request with collateral.

**Parameters:**
- `amount` (uint): Loan amount in microSTX
- `collateral` (uint): Collateral amount (min 150% of loan)
- `interest-rate` (uint): Interest rate in basis points
- `duration` (uint): Loan duration in blocks

**Returns:** `(response uint uint)` - Loan ID on success

**Requirements:**
- Amount must be greater than 0
- Collateral must be ≥ 150% of loan amount
- Duration must be greater than 0
- Caller must have sufficient STX for collateral

---

#### `fund-loan`
Funds a pending loan request.

**Parameters:**
- `loan-id` (uint): ID of the loan to fund

**Returns:** `(response bool uint)`

**Requirements:**
- Loan must exist and be in PENDING status
- Loan must not already have a lender
- Caller must have sufficient STX

---

#### `repay-loan`
Repays a funded loan with interest.

**Parameters:**
- `loan-id` (uint): ID of the loan to repay

**Returns:** `(response bool uint)`

**Requirements:**
- Must be called by the borrower
- Loan must be in FUNDED status
- Caller must have sufficient STX for repayment + platform fee

---

#### `claim-defaulted-loan`
Allows lender to claim collateral after loan default.

**Parameters:**
- `loan-id` (uint): ID of the defaulted loan

**Returns:** `(response bool uint)`

**Requirements:**
- Must be called by the lender
- Loan must be in FUNDED status
- Current block height must exceed due block

---

#### `cancel-loan-request`
Cancels an unfunded loan request and returns collateral.

**Parameters:**
- `loan-id` (uint): ID of the loan to cancel

**Returns:** `(response bool uint)`

**Requirements:**
- Must be called by the borrower
- Loan must be in PENDING status
- Loan must not have a lender

---

#### `update-platform-fee`
Updates the platform fee percentage (owner only).

**Parameters:**
- `new-fee` (uint): New fee in basis points (max 1000 = 10%)

**Returns:** `(response bool uint)`

**Requirements:**
- Must be called by contract owner
- Fee must be ≤ 10%

### Read-Only Functions

#### `get-loan`
Retrieves loan details by ID.

**Parameters:**
- `loan-id` (uint)

**Returns:** `(optional loan-data)`

---

#### `get-loan-nonce`
Returns the current loan counter.

**Returns:** `(response uint uint)`

---

#### `get-platform-fee`
Returns the current platform fee percentage.

**Returns:** `(response uint uint)`

---

#### `get-user-loan-count`
Returns total number of loans for a user.

**Parameters:**
- `user` (principal)

**Returns:** `uint`

---

#### `get-user-total-borrowed`
Returns total amount borrowed by a user.

**Parameters:**
- `user` (principal)

**Returns:** `uint`

---

#### `get-user-total-lent`
Returns total amount lent by a user.

**Parameters:**
- `user` (principal)

**Returns:** `uint`

---

#### `get-total-loans`
Returns total number of loans created on the platform.

**Returns:** `(response uint uint)`

---

#### `get-total-volume`
Returns total lending volume on the platform.

**Returns:** `(response uint uint)`

---

#### `calculate-repayment-amount`
Calculates total repayment including interest.

**Parameters:**
- `loan-id` (uint)

**Returns:** `(response uint uint)`

**Formula:** `principal + (principal × interest-rate / 10000)`

---

#### `is-loan-overdue`
Checks if a loan has passed its due date.

**Parameters:**
- `loan-id` (uint)

**Returns:** `(response bool uint)`

## Security Considerations

### Collateral Protection

The contract enforces minimum 150% collateralization to protect lenders from price volatility. This over-collateralization ensures that even if the collateral value drops, lenders remain protected.

### Default Handling

Lenders can only claim collateral after the loan's due block has passed. This prevents premature liquidation while ensuring timely default resolution.

### Authorization Checks

All sensitive operations include authorization checks:
- Only borrowers can cancel their unfunded loans
- Only borrowers can repay their loans
- Only lenders can claim defaulted loan collateral
- Only contract owner can update platform fees

### Reentrancy Protection

Clarity's design prevents reentrancy attacks. State changes occur before external calls, following checks-effects-interactions pattern.

### Integer Overflow

All calculations use Clarity's built-in overflow protection. The contract will fail rather than produce incorrect results.

## Testing

### Unit Tests

Create a test file `tests/lendhive_test.ts`:

```typescript
import { Clarinet, Tx, Chain, Account, types } from 'https://deno.land/x/clarinet@v1.0.0/index.ts';
import { assertEquals } from 'https://deno.land/std@0.90.0/testing/asserts.ts';

Clarinet.test({
    name: "Can create loan request with valid collateral",
    async fn(chain: Chain, accounts: Map<string, Account>) {
        const deployer = accounts.get('deployer')!;
        
        let block = chain.mineBlock([
            Tx.contractCall('lendhive', 'create-loan-request', [
                types.uint(1000000),
                types.uint(1500000),
                types.uint(500),
                types.uint(1000)
            ], deployer.address)
        ]);
        
        assertEquals(block.receipts[0].result.expectOk(), 'u0');
    }
});

Clarinet.test({
    name: "Cannot create loan with insufficient collateral",
    async fn(chain: Chain, accounts: Map<string, Account>) {
        const deployer = accounts.get('deployer')!;
        
        let block = chain.mineBlock([
            Tx.contractCall('lendhive', 'create-loan-request', [
                types.uint(1000000),
                types.uint(1000000), // Only 100% collateral
                types.uint(500),
                types.uint(1000)
            ], deployer.address)
        ]);
        
        block.receipts[0].result.expectErr(types.uint(103));
    }
});
```

Run tests:
```bash
clarinet test
```

## Deployment

### Testnet Deployment

1. Configure your testnet account:
```bash
stx deploy --testnet
```

2. Deploy the contract:
```bash
clarinet deploy --testnet
```

### Mainnet Deployment

1. Audit the contract thoroughly
2. Test extensively on testnet
3. Configure mainnet deployment:
```bash
clarinet deploy --mainnet
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | ERR_UNAUTHORIZED | Caller not authorized |
| 101 | ERR_LOAN_NOT_FOUND | Loan ID doesn't exist |
| 102 | ERR_LOAN_ALREADY_EXISTS | Loan already exists |
| 103 | ERR_INSUFFICIENT_COLLATERAL | Collateral below 150% |
| 104 | ERR_LOAN_NOT_ACTIVE | Loan not in active state |
| 105 | ERR_LOAN_ALREADY_FUNDED | Loan already has lender |
| 106 | ERR_REPAYMENT_FAILED | Repayment calculation failed |
| 107 | ERR_INVALID_AMOUNT | Invalid amount provided |
| 108 | ERR_LOAN_NOT_FUNDED | Loan hasn't been funded |
| 109 | ERR_ALREADY_REPAID | Loan already repaid |
| 110 | ERR_NOT_BORROWER | Caller not the borrower |
| 111 | ERR_NOT_LENDER | Caller not the lender |
| 112 | ERR_LOAN_DEFAULTED | Loan in default state |
| 113 | ERR_COLLATERAL_CLAIM_FAILED | Failed to claim collateral |

## Example Scenarios

### Scenario 1: Successful Loan

1. Alice needs 10 STX
2. Alice creates loan: 10 STX loan, 15 STX collateral, 5% interest, 7 days
3. Bob funds the loan with 10 STX
4. Alice receives 10 STX
5. Within 7 days, Alice repays 10.5 STX (10 + 5% interest)
6. Bob receives 10.2375 STX (10.5 - 2.5% platform fee)
7. Platform receives 0.2625 STX fee
8. Alice receives 15 STX collateral back

### Scenario 2: Defaulted Loan

1. Carol needs 5 STX
2. Carol creates loan: 5 STX, 7.5 STX collateral, 10% interest, 3 days
3. Dave funds the loan with 5 STX
4. Carol receives 5 STX
5. 3 days pass, Carol doesn't repay
6. Dave claims the 7.5 STX collateral
7. Dave profits 2.5 STX from the default

## Best Practices

### For Borrowers

- Only borrow what you can repay
- Factor in interest and platform fees
- Set realistic repayment timelines
- Monitor your loan's due date
- Maintain sufficient STX for repayment

### For Lenders

- Assess borrower history using `get-user-total-borrowed`
- Diversify across multiple loans
- Consider the collateral ratio
- Monitor loan due dates
- Claim defaulted loans promptly

### For Developers

- Always check function return values
- Handle all error cases
- Test edge cases thoroughly
- Use proper amount calculations (microSTX)
- Implement proper UI error messages

## Roadmap

### Phase 1 (Current)
- ✅ Core lending functionality
- ✅ Collateralized loans
- ✅ Default protection
- ✅ Platform fees

### Phase 2 (Upcoming)
- 🔄 Multi-currency support
- 🔄 Partial repayments
- 🔄 Loan extensions
- 🔄 Credit scoring system

### Phase 3 (Future)
- 📋 Loan marketplace
- 📋 Automated matching
- 📋 Insurance pools
- 📋 Governance token

## Contributing

We welcome contributions! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

### Code Style

- Follow Clarity best practices
- Use descriptive variable names
- Comment complex logic
- Include error handling

## Community

- **Discord**: [Join our community](#)
- **Twitter**: [@LendHive](#)
- **Documentation**: [docs.lendhive.io](#)
- **Blog**: [blog.lendhive.io](#)