# EpochVault - Temporal Asset Sanctuary

A secure Clarity smart contract for the Stacks blockchain that allows users to lock STX tokens in temporal stasis with an advanced guardian system for emergency recovery.

## Overview

EpochVault provides a time-locked storage solution for STX tokens, enabling users to create temporal vaults that secure their assets for predetermined periods. The contract includes a sophisticated guardian system that allows trusted parties to execute emergency releases under specific conditions, providing both security and flexibility.

## Key Features

### 🔐 Temporal Asset Locking
- Lock STX tokens for periods ranging from 1 day to 1 year
- Automatic release after the specified stasis period
- Ability to extend lock periods while vault is active

### 👥 Guardian System
- Assign trusted guardians to your vault
- Emergency release mechanism for unexpected situations
- Guardian heartbeat monitoring for silent periods

### ⚡ Emergency Recovery
- Guardians can release funds after the emergence window expires
- Protection against prolonged silence from vault keepers
- Secure multi-condition verification system

### 📊 Vault Monitoring
- Real-time vault status checking
- Remaining lock time calculations
- Guardian eligibility verification

## Technical Specifications

### Constants

| Constant | Value | Description |
|----------|--------|-------------|
| `MIN-STASIS-PERIOD` | 144 blocks | Minimum lock period (~1 day) |
| `MAX-STASIS-PERIOD` | 52,560 blocks | Maximum lock period (~1 year) |
| `MIN-EMERGENCE-WINDOW` | 144 blocks | Minimum emergency window (~1 day) |
| `DEFAULT-EMERGENCE-WINDOW` | 4,320 blocks | Default emergency window (~30 days) |

### Guardian Status Codes

- `GUARDIAN-ACTIVE` (1): Guardian is active and can execute emergency releases
- `GUARDIAN-STANDBY` (2): Guardian is on standby (currently unused)
- `GUARDIAN-INACTIVE` (0): No guardian assigned

## Contract Functions

### Public Functions

#### `create-vault`
```clarity
(create-vault (stasis-duration uint) (guardian (optional principal)) (emergence-window uint))
```
Creates a new temporal vault for the transaction sender.

**Parameters:**
- `stasis-duration`: Lock period in blocks (144-52,560)
- `guardian`: Optional guardian principal address
- `emergence-window`: Emergency release window in blocks

**Returns:** `(ok true)` on success

#### `store-holdings`
```clarity
(store-holdings (amount uint))
```
Deposits STX tokens into your existing vault.

**Parameters:**
- `amount`: Amount of STX to deposit (in microSTX)

**Returns:** `(ok true)` on success

#### `withdraw-holdings`
```clarity
(withdraw-holdings (amount uint))
```
Withdraws STX tokens from your vault after the lock period expires.

**Parameters:**
- `amount`: Amount of STX to withdraw (in microSTX)

**Returns:** `(ok true)` on success

#### `extend-stasis`
```clarity
(extend-stasis (additional-blocks uint))
```
Extends the lock period of your existing vault.

**Parameters:**
- `additional-blocks`: Number of blocks to add to the current lock period

**Returns:** `(ok true)` on success

#### `assign-guardian`
```clarity
(assign-guardian (new-guardian (optional principal)))
```
Assigns or updates the guardian for your vault.

**Parameters:**
- `new-guardian`: Optional principal address of the new guardian

**Returns:** `(ok true)` on success

#### `emergency-release`
```clarity
(emergency-release (keeper principal))
```
Allows an active guardian to release funds under emergency conditions.

**Parameters:**
- `keeper`: Principal address of the vault owner

**Returns:** `(ok true)` on success

#### `send-heartbeat`
```clarity
(send-heartbeat)
```
Updates the last activity timestamp for your vault.

**Returns:** `(ok true)` on success

### Read-Only Functions

#### `get-vault-info`
```clarity
(get-vault-info (keeper principal))
```
Retrieves complete vault information for a given keeper.

#### `is-unlocked`
```clarity
(is-unlocked (keeper principal))
```
Checks if a vault is currently unlocked for withdrawals.

#### `get-remaining-stasis`
```clarity
(get-remaining-stasis (keeper principal))
```
Returns the number of blocks remaining until vault unlock.

#### `can-execute-emergency-release`
```clarity
(can-execute-emergency-release (keeper principal) (guardian principal))
```
Verifies if a guardian can execute an emergency release for a specific vault.

## Usage Examples

### Creating a Basic Vault

```clarity
;; Create a vault locked for 30 days without a guardian
(contract-call? .epochvault create-vault u4320 none u4320)

;; Store 100 STX in the vault
(contract-call? .epochvault store-holdings u100000000)
```

### Creating a Vault with Guardian

```clarity
;; Create a vault with a trusted guardian
(contract-call? .epochvault create-vault 
  u4320  ;; 30 days lock period
  (some 'SP1GUARDIAN...)  ;; Guardian address
  u1440)  ;; 10 day emergency window

;; Store funds
(contract-call? .epochvault store-holdings u500000000)
```

### Withdrawing After Lock Period

```clarity
;; Check if vault is unlocked
(contract-call? .epochvault is-unlocked tx-sender)

;; Withdraw funds
(contract-call? .epochvault withdraw-holdings u500000000)
```

### Guardian Emergency Release

```clarity
;; Guardian checks eligibility
(contract-call? .epochvault can-execute-emergency-release 
  'SP1VAULTKEEPER... 
  tx-sender)

;; Execute emergency release
(contract-call? .epochvault emergency-release 'SP1VAULTKEEPER...)
```
