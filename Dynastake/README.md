# Dynastake Smart Contract

A sophisticated staking protocol built on the Stacks blockchain that rewards long-term commitment through a dynasty multiplier system.

## 🏛️ Overview

Dynastake is a smart contract that allows users to stake STX tokens and earn rewards over time. The unique "dynasty" feature provides enhanced rewards for users who demonstrate long-term commitment by staking for extended periods.

### Key Features

- **Flexible Staking**: Stake any amount above the minimum threshold
- **Dynasty Rewards**: 2x multiplier for stakers who hold for 150+ days
- **Real-time Rewards**: Earn rewards calculated per block
- **Partial Unstaking**: Withdraw portions of your stake while maintaining dynasty status
- **Emergency Exit**: Quick unstaking option for urgent situations
- **Owner Management**: Administrative functions for contract maintenance

## 📊 Contract Specifications

### Constants

| Parameter | Value | Description |
|-----------|-------|-------------|
| MIN_STAKE_AMOUNT | 1,000,000 µSTX | Minimum stake (1 STX) |
| BLOCKS_PER_DAY | 144 | Estimated blocks per day |
| DYNASTY_THRESHOLD | 21,600 blocks | 150 days to dynasty status |
| DYNASTY_MULTIPLIER | 200% | 2x rewards for dynasty members |
| BASE_REWARD_RATE | 5% | Annual base reward rate |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks permission |
| u101 | ERR-INVALID-AMOUNT | Invalid amount specified |
| u102 | ERR-NO-STAKE-FOUND | No active stake exists |
| u103 | ERR-INSUFFICIENT-BALANCE | Insufficient balance |
| u104 | ERR-COOLDOWN-PERIOD | Cooldown period active |
| u105 | ERR-CONTRACT-PAUSED | Contract is paused |

## 🎯 Dynasty System

The dynasty system is the core innovation of this contract:

### How Dynasty Status Works

1. **Initial Staking**: Users start as regular stakers
2. **Time Accumulation**: Each block increases staking duration
3. **Dynasty Qualification**: After 150 days (21,600 blocks) of continuous staking
4. **Reward Multiplier**: Dynasty members earn 2x rewards on all future earnings
5. **Status Maintenance**: Dynasty status remains as long as some stake is maintained

### Dynasty Benefits

- **Double Rewards**: 2x multiplier on all reward calculations
- **Status Prestige**: Recognized as a long-term protocol supporter
- **Compound Growth**: Enhanced rewards compound over time

## 📋 Function Reference

### Read-Only Functions

#### `get-stake-info(staker: principal)`
Returns complete stake information for a user.

**Returns:**
```clarity
{
  amount: uint,           ; Staked amount in µSTX
  start-block: uint,      ; Block when staking began
  last-reward-block: uint, ; Last block rewards were claimed
  total-rewards: uint     ; Lifetime rewards earned
}
```

#### `get-dynasty-status(staker: principal)`
Returns dynasty status information.

**Returns:**
```clarity
{
  is-dynasty: bool,          ; Current dynasty status
  dynasty-start-block: uint, ; Block when dynasty status achieved
  consecutive-days: uint     ; Days of continuous staking
}
```

#### `calculate-pending-rewards(staker: principal)`
Calculates unclaimed rewards for a staker.

**Returns:** `(response uint uint)` - Pending reward amount

#### `get-total-staked()`
Returns total amount staked across all users.

#### `get-reward-pool()`
Returns current reward pool balance.

#### `is-contract-paused()`
Returns contract pause status.

### Public Functions

#### `stake(amount: uint)`
Stakes STX tokens to earn rewards.

**Parameters:**
- `amount`: Amount to stake in µSTX (minimum 1,000,000)

**Requirements:**
- Amount ≥ MIN_STAKE_AMOUNT
- Sufficient STX balance
- Contract not paused

**Effects:**
- Transfers STX to contract
- Creates or updates stake record
- Updates total staked amount
- Initializes dynasty tracking

#### `claim-rewards()`
Claims all pending rewards for the caller.

**Requirements:**
- Active stake exists
- Pending rewards > 0
- Sufficient reward pool balance
- Contract not paused

**Effects:**
- Transfers rewards to staker
- Updates last reward block
- Updates total rewards earned
- Updates dynasty status

#### `unstake(amount: uint)`
Withdraws staked tokens (partial or full).

**Parameters:**
- `amount`: Amount to unstake in µSTX

**Requirements:**
- Active stake exists
- Amount ≤ staked amount
- Contract not paused

**Effects:**
- Claims pending rewards first
- Transfers STX back to staker
- Updates or removes stake record
- Updates dynasty status
- Reduces total staked amount

#### `emergency-unstake()`
Immediately withdraws all staked tokens, forfeiting rewards.

**Requirements:**
- Active stake exists

**Effects:**
- Returns full staked amount
- Forfeits all pending rewards
- Removes stake and dynasty records
- Reduces total staked amount

### Owner Functions

#### `add-rewards(amount: uint)`
Adds STX to the reward pool (owner only).

**Parameters:**
- `amount`: Amount to add in µSTX

#### `set-contract-paused(paused: bool)`
Pauses or unpauses the contract (owner only).

#### `withdraw-excess(amount: uint)`
Withdraws excess funds from contract (owner only).

## 🚀 Deployment Guide

### Prerequisites

- Clarinet CLI installed
- Stacks wallet with sufficient STX
- Access to Stacks testnet/mainnet

### Steps

1. **Clone Repository**
   ```bash
   git clone <repository-url>
   cd dynastake
   ```

2. **Test Contract**
   ```bash
   clarinet test
   ```

3. **Deploy to Testnet**
   ```bash
   clarinet deploy --testnet
   ```

4. **Deploy to Mainnet**
   ```bash
   clarinet deploy --mainnet
   ```

### Post-Deployment

1. **Add Initial Rewards**
   ```clarity
   (contract-call? .dynastake add-rewards u1000000000) ;; 1000 STX
   ```

2. **Verify Deployment**
   ```clarity
   (contract-call? .dynastake get-total-staked)
   ```

## 💡 Usage Examples

### Basic Staking

```clarity
;; Stake 10 STX
(contract-call? .dynastake stake u10000000)

;; Check stake info
(contract-call? .dynastake get-stake-info 'SP1234...)

;; Calculate pending rewards
(contract-call? .dynastake calculate-pending-rewards 'SP1234...)
```

### Reward Management

```clarity
;; Claim rewards
(contract-call? .dynastake claim-rewards)

;; Check dynasty status
(contract-call? .dynastake get-dynasty-status 'SP1234...)
```

### Unstaking

```clarity
;; Partial unstake (5 STX)
(contract-call? .dynastake unstake u5000000)

;; Emergency unstake (forfeits rewards)
(contract-call? .dynastake emergency-unstake)
```

## ⚠️ Security Considerations

### Auditing

- Contract follows Clarity best practices
- No external dependencies
- Comprehensive error handling
- Integer overflow protection via Clarity

### Risk Factors

1. **Smart Contract Risk**: Code bugs could affect funds
2. **Dynasty Reset**: Unstaking resets dynasty progress
3. **Reward Pool**: Rewards depend on pool funding
4. **Owner Controls**: Owner has administrative privileges

### Recommendations

- Start with small amounts
- Understand dynasty mechanics
- Monitor reward pool balance
- Keep private keys secure

## 📈 Economics

### Reward Calculation

```
Base Reward = (Staked Amount × 5% × Blocks Staked) / (365 × 144 blocks)
Dynasty Reward = Base Reward × 2 (for dynasty members)
```

### Example Scenarios

**Scenario 1: Regular Staker**
- Stake: 100 STX
- Duration: 30 days
- Rewards: ~0.41 STX

**Scenario 2: Dynasty Member**
- Stake: 100 STX  
- Duration: 30 days (after achieving dynasty)
- Rewards: ~0.82 STX

## 🛠️ Development

### Testing

```bash
# Run all tests
clarinet test

# Run specific test
clarinet test tests/dynastake_test.ts
```

### Local Development

```bash
# Start local testnet
clarinet integrate

# Check contract syntax
clarinet check
```

## 📞 Support

### Community

- GitHub Issues: Report bugs and request features
- Discord: Join community discussions
- Documentation: Comprehensive guides and tutorials

### Contributing

1. Fork the repository
2. Create feature branch
3. Add tests for new functionality
4. Submit pull request