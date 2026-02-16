# RealYieldVault

On-chain protocol for tokenized exposure to inflation-indexed securities and real yield instruments on the Stacks blockchain.

## Overview

RealYieldVault is a Clarity smart contract that enables users to deposit STX tokens and receive yield-bearing vault tokens in return. The protocol tracks inflation-indexed returns and distributes real yield to token holders, providing exposure to inflation-protected investment instruments while maintaining full transparency and decentralization.

## Features

- **Tokenized Deposits**: Deposit STX and receive SIP-010 compliant vault tokens representing your share
- **Inflation-Indexed Returns**: Automatic inflation adjustment tracking to preserve real purchasing power
- **Real Yield Distribution**: Earn actual returns from yield-bearing instruments, not just inflationary rewards
- **Flexible Withdrawals**: Withdraw principal and accrued yield at any time
- **Yield Claiming**: Claim earned yield without withdrawing principal deposits
- **Multi-Instrument Support**: Protocol can track multiple yield-generating instruments
- **Transparent Accounting**: On-chain tracking of all deposits, yields, and inflation adjustments
- **Emergency Controls**: Owner-controlled pause mechanism for security

## Technical Specifications

### Blockchain & Language
- **Blockchain**: Stacks
- **Language**: Clarity
- **Clarity Version**: 3.0
- **Token Standard**: SIP-010 (Fungible Token)

### Contract Architecture

#### Token Economics
- **Vault Token**: SIP-010 fungible token representing vault shares
- **Share Calculation**: Dynamic pricing based on total vault value and supply
- **Fixed-Point Arithmetic**: 6 decimal precision (1,000,000 = 1.0)

#### Yield Mechanism
- **Base Yield Rate**: Default 5% annual (configurable)
- **Inflation Adjustment**: Default 2% annual (configurable)
- **Yield Calculation**: Per-block accrual based on user balance and time elapsed
- **Block Assumptions**: ~52,560 blocks per year (10-minute Bitcoin block time)

#### Key Parameters
- **Scale Factor**: 1,000,000 (6 decimals)
- **Initial Inflation Index**: 1.000000
- **Maximum Inflation Rate**: 10%
- **Maximum Base Yield Rate**: 20%

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or higher
- [Node.js](https://nodejs.org/) v18 or higher (for testing)
- [Stacks CLI](https://github.com/hirosystems/stacks.js) (for deployment)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/yourusername/RealYieldVault.git
cd RealYieldVault
```

2. Install dependencies:
```bash
cd RealYieldVault_contract
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## Usage Examples

### Depositing STX

Deposit STX tokens to receive vault shares:

```clarity
(contract-call? .RealYieldVault deposit u1000000) ;; Deposit 1 STX
```

Returns the number of vault shares minted.

### Withdrawing Funds

Withdraw by burning vault shares:

```clarity
(contract-call? .RealYieldVault withdraw u500000) ;; Withdraw using 0.5 shares
```

Returns total STX withdrawn (principal + accrued yield).

### Claiming Yield

Claim accrued yield without withdrawing principal:

```clarity
(contract-call? .RealYieldVault claim-yield)
```

Returns the amount of yield claimed in STX.

### Checking Balances

View your vault balance:

```clarity
(contract-call? .RealYieldVault get-user-balance tx-sender)
```

View your share balance:

```clarity
(contract-call? .RealYieldVault get-user-shares tx-sender)
```

View your total value (principal + yield):

```clarity
(contract-call? .RealYieldVault get-user-total-value tx-sender)
```

### Vault Status

Check the overall vault status:

```clarity
(contract-call? .RealYieldVault get-vault-status)
```

Returns:
- Paused status
- Total deposits
- Total yield earned
- Current inflation index
- Base yield rate
- Inflation adjustment rate

## Contract Functions Documentation

### Public Functions

#### `deposit (amount uint)`
Deposits STX into the vault and mints vault tokens.

**Parameters:**
- `amount`: Amount of STX to deposit (in microSTX)

**Returns:** Number of vault shares minted

**Errors:**
- `err-vault-paused (u104)`: Vault is paused
- `err-invalid-amount (u103)`: Amount must be greater than 0

#### `withdraw (shares uint)`
Burns vault tokens and withdraws STX (principal + yield).

**Parameters:**
- `shares`: Number of vault shares to burn

**Returns:** Total STX withdrawn

**Errors:**
- `err-vault-paused (u104)`: Vault is paused
- `err-insufficient-balance (u102)`: Insufficient shares
- `err-insufficient-liquidity (u105)`: Contract lacks sufficient STX

#### `claim-yield ()`
Claims accrued yield without withdrawing principal.

**Returns:** Amount of yield claimed

**Errors:**
- `err-invalid-amount (u103)`: No yield to claim
- `err-insufficient-liquidity (u105)`: Contract lacks sufficient STX

#### `add-yield-instrument (name (string-ascii 50)) (initial-value uint) (yield-rate uint)`
Adds a new yield-generating instrument to the protocol. **Owner only.**

**Parameters:**
- `name`: Instrument name
- `initial-value`: Initial value in STX
- `yield-rate`: Annual yield rate (scaled by 1,000,000)

**Returns:** Instrument ID

**Errors:**
- `err-owner-only (u100)`: Only owner can call
- `err-invalid-amount (u103)`: Yield rate must be greater than 0

#### `set-inflation-adjustment-rate (new-rate uint)`
Updates the inflation adjustment rate. **Owner only.**

**Parameters:**
- `new-rate`: New inflation rate (max 100,000 = 10%)

**Errors:**
- `err-owner-only (u100)`: Only owner can call
- `err-inflation-rate-invalid (u106)`: Rate exceeds maximum

#### `set-base-yield-rate (new-rate uint)`
Updates the base yield rate. **Owner only.**

**Parameters:**
- `new-rate`: New yield rate (max 200,000 = 20%)

**Errors:**
- `err-owner-only (u100)`: Only owner can call
- `err-inflation-rate-invalid (u106)`: Rate exceeds maximum

#### `set-vault-paused (paused bool)`
Pauses or unpauses the vault. **Owner only.**

**Parameters:**
- `paused`: True to pause, false to unpause

**Errors:**
- `err-owner-only (u100)`: Only owner can call

### Read-Only Functions

#### `get-user-balance (user principal)`
Returns the user's deposited balance.

#### `get-user-shares (user principal)`
Returns the user's vault share balance.

#### `get-inflation-index ()`
Returns the current inflation index.

#### `get-total-deposits ()`
Returns total STX deposited in the vault.

#### `get-total-yield-earned ()`
Returns cumulative yield distributed.

#### `get-vault-status ()`
Returns comprehensive vault state information.

#### `get-yield-instrument (instrument-id uint)`
Returns details of a specific yield instrument.

#### `get-share-price ()`
Returns the current price per share.

#### `get-user-total-value (user principal)`
Returns the user's total value including accrued yield.

### Error Codes

| Code | Name | Description |
|------|------|-------------|
| u100 | err-owner-only | Function restricted to contract owner |
| u101 | err-not-authorized | Caller not authorized |
| u102 | err-insufficient-balance | Insufficient balance for operation |
| u103 | err-invalid-amount | Invalid amount provided |
| u104 | err-vault-paused | Vault is paused |
| u105 | err-insufficient-liquidity | Contract lacks sufficient liquidity |
| u106 | err-inflation-rate-invalid | Invalid inflation rate |
| u107 | err-yield-calculation-failed | Yield calculation error |

## Deployment Guide

### Network Configuration

The project includes configuration for three networks:

- **Devnet**: Local development and testing
- **Testnet**: Stacks testnet deployment
- **Mainnet**: Production deployment

### Deployment Steps

#### 1. Devnet Deployment

```bash
cd RealYieldVault_contract
clarinet integrate
```

#### 2. Testnet Deployment

Update `settings/Testnet.toml` with your deployment account, then:

```bash
clarinet deploy --testnet
```

#### 3. Mainnet Deployment

**CRITICAL**: Thoroughly test on testnet before mainnet deployment.

Update `settings/Mainnet.toml` with your deployment account, then:

```bash
clarinet deploy --mainnet
```

### Post-Deployment Setup

After deployment, the contract owner should:

1. Verify contract deployment:
```bash
stacks-cli contract-call <contract-address> get-vault-status
```

2. Configure initial parameters if needed:
```bash
# Set base yield rate (example: 5%)
stacks-cli contract-call <contract-address> set-base-yield-rate u50000

# Set inflation adjustment (example: 2%)
stacks-cli contract-call <contract-address> set-inflation-adjustment-rate u20000
```

3. Add yield instruments:
```bash
stacks-cli contract-call <contract-address> add-yield-instrument \
  "Treasury-Bond-5Y" u1000000000 u45000
```

## Security Considerations

### Auditing Status

This contract has NOT been audited. Use at your own risk.

### Known Considerations

1. **Owner Privileges**: The contract owner has significant control:
   - Can pause/unpause the vault
   - Can modify yield and inflation rates
   - Can add new yield instruments

2. **Rate Limits**: Maximum rates are enforced:
   - Inflation adjustment: 10% maximum
   - Base yield rate: 20% maximum

3. **Liquidity Management**: The contract must maintain sufficient STX balance for withdrawals. Monitor contract balance regularly.

4. **Fixed-Point Arithmetic**: Uses 6-decimal precision. Very small amounts may experience rounding effects.

5. **Block Time Assumptions**: Yield calculations assume 10-minute Bitcoin block times (~52,560 blocks/year). Actual block times may vary.

6. **No Emergency Withdrawal**: When paused, users cannot withdraw funds. Owner should use pause functionality responsibly.

### Best Practices

- **Regular Monitoring**: Monitor contract balance and user activity
- **Rate Adjustments**: Make gradual changes to rates, avoid sudden shifts
- **Liquidity Buffer**: Maintain surplus STX in contract for withdrawal requests
- **Testing**: Thoroughly test all operations on devnet and testnet first
- **Transparency**: Communicate parameter changes to users in advance

### Recommended Security Measures

1. **Multi-sig Owner**: Consider using a multi-signature wallet as contract owner
2. **Timelock**: Implement timelock mechanisms for parameter changes
3. **Circuit Breakers**: Use pause functionality in case of detected issues
4. **External Audit**: Obtain professional security audit before mainnet deployment
5. **Bug Bounty**: Consider establishing a bug bounty program

## Development

### Project Structure

```
RealYieldVault/
├── README.md
└── RealYieldVault_contract/
    ├── Clarinet.toml           # Project configuration
    ├── contracts/
    │   └── RealYieldVault.clar # Main contract
    ├── settings/
    │   ├── Devnet.toml         # Devnet config
    │   ├── Testnet.toml        # Testnet config
    │   └── Mainnet.toml        # Mainnet config
    ├── tests/                  # Contract tests
    └── package.json            # Node dependencies
```

### Running Tests

```bash
cd RealYieldVault_contract
clarinet test
```

### Local Development

Start a local devnet:

```bash
clarinet integrate
```

This starts a local Stacks blockchain with the contract deployed.

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Make your changes with clear commit messages
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## License

This project is licensed under the MIT License. See LICENSE file for details.

## Disclaimer

This software is provided "as is" without warranty of any kind. Use at your own risk. The developers are not responsible for any losses incurred through the use of this contract. Always perform your own security audit before deploying to mainnet or depositing significant funds.

## Support

For questions, issues, or contributions:

- Open an issue on GitHub
- Review existing documentation
- Join community discussions

## Roadmap

Potential future enhancements:

- Multi-asset support (beyond STX)
- Governance token for protocol parameters
- Integration with external yield sources
- Advanced inflation hedging strategies
- Insurance mechanisms for depositors
- Automated rebalancing features

---

Built with Clarity on Stacks blockchain.
