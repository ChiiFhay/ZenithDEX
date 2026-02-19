# ZenithDEX

A decentralized exchange protocol built on the Stacks blockchain, secured by Bitcoin finality. ZenithDEX implements a constant-product automated market maker (AMM) for trustless token swaps.

## Overview

ZenithDEX enables users to:
- Create liquidity vaults for any token pair
- Fund vaults and earn trading fees
- Execute token swaps with slippage protection
- Drain vaults and claim proportional shares

## Features

### Liquidity Vaults
- **Permissionless Creation**: Anyone can create a new vault for any token pair
- **Constant Product Formula**: Uses the x*y=k pricing model for predictable swap rates
- **0.3% Trading Fee**: Accrues to liquidity providers

### Liquidity Management
- **Fund Vault**: Supply token pairs to earn ZENITH tokens
- **Drain Vault**: Burn ZENITH tokens to withdraw proportional assets
- **Slippage Protection**: Minimum output parameters prevent unfavorable trades

### Swap Functions
- **Bidirectional Swaps**: Trade coin-left for coin-right or vice versa
- **Forecast System**: Forecast swap outputs before execution
- **MEV Protection**: Slippage limits guard against front-running

## Architecture

### State Variables
- `vault-counter`: Tracks total number of vaults created

### Data Maps
- `zenith-vaults`: Stores vault metadata and coin balances
- `zenith-stakes`: Tracks ZENITH token stakes per investor
- `vault-catalog`: Maps token pairs to vault IDs

### Key Functions

#### Read-Only
- `get-vault`: Retrieve vault data by ID
- `get-zenith-stake`: Check ZENITH token stake for an investor
- `find-vault`: Look up vault ID by token pair
- `derive-output`: Calculate swap output with fees applied
- `forecast-swap`: Forecast swap result before execution

#### Public
- `create-vault`: Initialise a new liquidity vault with seed amounts
- `fund-vault`: Deposit assets and mint ZENITH tokens
- `drain-vault`: Burn ZENITH tokens and withdraw assets
- `swap-left-for-right`: Execute coin-left to coin-right swap
- `swap-right-for-left`: Execute coin-right to coin-left swap

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u300 | err-unauthorized | Caller lacks required permissions |
| u301 | err-paused | Contract operations are paused |
| u302 | err-insufficient-liquidity | Vault lacks sufficient balances |
| u303 | err-invalid-value | Invalid calculation result |
| u304 | err-slippage-exceeded | Output below minimum threshold |
| u305 | err-zero-amount | Zero amount provided |
| u306 | err-vault-exists | Vault already exists for token pair |
| u307 | err-vault-not-found | Vault does not exist |
| u308 | err-insufficient-balance | Insufficient ZENITH token balance |

## Usage Examples

### Creating a Vault
```clarity
(contract-call? .zenithdex create-vault
  'SP2..coin-left
  'SP2..coin-right
  u1000000
  u1000000)
```

### Funding a Vault
```clarity
(contract-call? .zenithdex fund-vault
  u0        ;; vault-id
  u500000   ;; amount-left
  u500000   ;; amount-right
  u1000)    ;; min-zenith
```

### Swapping Tokens
```clarity
(contract-call? .zenithdex swap-left-for-right
  u0        ;; vault-id
  u10000    ;; amount-in
  u9500)    ;; min-out
```

### Draining a Vault
```clarity
(contract-call? .zenithdex drain-vault
  u0       ;; vault-id
  u5000    ;; zenith-burned
  u4900    ;; min-left
  u4900)   ;; min-right
```

## Security Considerations

- Always use minimum output parameters to guard against slippage
- Verify vault data before executing large trades
- Large swaps may experience significant price impact
- Liquidity providers may be exposed to impermanent loss

## Technical Specifications

- **Language**: Clarity
- **Blockchain**: Stacks
- **Security**: Bitcoin-anchored
- **Fee**: 0.3% per swap to liquidity providers
- **Pricing Model**: Constant product (x*y=k)
- **LP Token**: ZENITH

## Development

### Prerequisites
- Clarinet CLI
- Stacks wallet
- Node.js (for testing)

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy
```