# TreasuryPath - Goal-Oriented Wealth Accumulation Protocol

A Clarity smart contract for the Stacks blockchain that enables structured financial growth through personalized treasury accounts with milestone-based savings goals.

## Overview

TreasuryPath provides a disciplined framework for wealth accumulation by allowing users to establish financial treasuries with specific objectives, track their progress systematically, and build assets incrementally. The protocol promotes consistent saving behavior while maintaining flexibility for fund access when circumstances require.

## Features

### Core Functionality

- **Personal Financial Treasuries**: Create customized treasury accounts with specific goal thresholds
- **Flexible Contributions**: Add funds of any amount according to your financial capacity
- **Real-time Progress Monitoring**: Track completion ratio and remaining shortfall amounts
- **Fund Extraction System**: Access accumulated funds with a minimal penalty fee (default 1%)
- **Complete Activity History**: Full ledger of all contributions, extractions, and rewards

### Advanced Features

- **Dynamic Goal Adjustment**: Modify savings objectives as financial priorities evolve
- **Treasury State Control**: Enable or disable contributions by toggling treasury status
- **Reward Mechanism**: Protocol admin can grant reward earnings to incentivize consistent behavior
- **Comprehensive Metrics**: Monitor total contributions, extractions, and reward earnings
- **Auto-reinvest Configuration**: Enable automatic reinvestment of rewards (configuration only)

## Contract Architecture

### Data Maps

1. **financial-treasuries**: Stores treasury configuration and current state for each account owner
2. **account-metrics**: Tracks cumulative contribution, extraction, and reward data
3. **activity-ledger**: Complete record of all treasury activities
4. **account-activity-count**: Counter for activity IDs per account owner

### Key Functions

#### Public Functions

- `initialize-treasury`: Create a new financial treasury with custom parameters
- `add-contribution`: Deposit funds into your treasury
- `extract-funds`: Withdraw funds (subject to extraction penalty)
- `modify-goal`: Update your savings goal threshold
- `toggle-treasury-state`: Activate or deactivate your treasury
- `grant-reward`: (Admin only) Award reward earnings to treasury holders

#### Read-Only Functions

- `get-treasury-details`: Retrieve complete treasury information
- `get-account-metrics`: View cumulative statistics
- `calculate-treasury-completion`: Get completion ratio and shortfall amount
- `get-activity-entry`: Look up specific activity details
- `get-extraction-penalty`: Check current penalty rate

## Usage Examples

### Initializing a Treasury

```clarity
(contract-call? .treasurypath initialize-treasury 
  "Retirement Fund" 
  u5000000000  ;; Goal: 5000 STX
  u100000000   ;; Suggested contribution: 100 STX
  u2016        ;; Contribution interval: ~14 days
  true         ;; Auto-reinvest enabled
)
```

### Adding a Contribution

```clarity
(contract-call? .treasurypath add-contribution u250000000) ;; Contribute 250 STX
```

### Checking Treasury Progress

```clarity
(contract-call? .treasurypath calculate-treasury-completion tx-sender)
;; Returns: { completion-ratio: u3000, shortfall-amount: u3500000000 }
;; (30% complete, 3500 STX remaining)
```

### Extracting Funds

```clarity
(contract-call? .treasurypath extract-funds u500000000) ;; Extract 500 STX
;; Returns net amount after 1% penalty: u495000000 (495 STX)
```

## Fee Structure

- **Extraction Penalty**: 1% (100 basis points) by default
- **Maximum Penalty**: Capped at 10% (1000 basis points)
- **Penalty Adjustment**: Only protocol admin can modify

The extraction penalty encourages long-term accumulation while still permitting fund access during financial needs.

## Security Features

- **Admin-only Functions**: Administrative operations restricted to protocol deployer
- **Input Validation**: All parameters validated for correctness and safety
- **Balance Verification**: Prevents over-extraction beyond accumulated funds
- **State Control**: Users can pause their treasuries independently at any time

## Error Codes

- `u100`: Admin-only function called by unauthorized party
- `u101`: Treasury not found for specified account owner
- `u102`: Treasury already exists for account owner
- `u103`: Insufficient funds for extraction request
- `u104`: Invalid input parameter provided
- `u105`: Treasury is currently disabled/inactive
- `u106`: Unauthorized access attempted

## Deployment

Deploy using Clarinet or directly on Stacks blockchain:

```bash
clarinet deploy --manifest-path ./Clarinet.toml
```

## Testing

Run the comprehensive test suite:

```bash
clarinet test
```