# SecuraX Smart Contract

A secure asset locking and time-release system built on the Stacks blockchain using Clarity smart contract language.

## Overview

SecuraX is a decentralized vault system that enables users to securely lock digital assets with time-based release mechanisms. The contract provides functionality for creating vaults, managing beneficiaries, and controlling access to locked assets through a robust permission system.

## Features

- **Vault Creation**: Users can create multiple named vaults with custom purposes
- **Asset Locking**: Lock assets with specific release times and cryptographic signatures
- **Beneficiary Management**: Add or remove beneficiaries who can access vault information
- **Vault Lock Controls**: Toggle vault lock status to prevent unauthorized modifications
- **Admin Controls**: System-wide enable/disable functionality for emergency situations
- **Cryptographic Security**: Asset signatures generated using SHA-256 hashing

## Contract Architecture

### Constants

- `vault-admin`: The contract deployer with administrative privileges
- Error codes ranging from `u100` to `u105` for different failure scenarios

### Data Structures

#### Vaults Map
Stores core vault information:
- `owner`: Principal address of vault creator
- `vault-name`: Descriptive name (max 64 characters)
- `purpose`: Vault purpose description (max 256 characters)
- `initialized-at`: Block height when vault was created
- `is-unlocked`: Boolean indicating if vault accepts modifications
- `beneficiary-count`: Number of approved beneficiaries

#### Vault Assets Map
Stores locked asset details:
- `asset-details`: Asset description (max 512 characters)
- `locked-height`: Block height when asset was locked
- `asset-signature`: SHA-256 hash for asset verification

#### Vault Beneficiaries Map
Tracks authorized beneficiaries:
- `added-at`: Block height when beneficiary was added
- `is-approved`: Approval status

#### Owner Vaults Map
Links owners to their vaults for quick lookup

## Public Functions

### `create-vault`
```clarity
(create-vault (vault-name (string-ascii 64)) (purpose (string-ascii 256)))
```
Creates a new vault and assigns it a unique ID. Returns the vault ID on success.

**Requirements:**
- System must be enabled
- Vault name must not be empty

**Returns:** `(ok vault-id)` or error

---

### `lock-asset`
```clarity
(lock-asset (vault-id uint) (asset-details (string-ascii 512)) (release-time uint))
```
Locks an asset in a specified vault with a release time.

**Requirements:**
- System must be enabled
- Vault must exist
- Caller must be vault owner
- Vault must be unlocked
- Release time must be greater than 0
- Asset details must not be empty

**Returns:** `(ok true)` or error

---

### `add-beneficiary`
```clarity
(add-beneficiary (vault-id uint))
```
Adds the transaction sender as a beneficiary to the specified vault.

**Requirements:**
- System must be enabled
- Vault must exist
- Caller must not already be a beneficiary

**Returns:** `(ok true)` or error

---

### `remove-beneficiary`
```clarity
(remove-beneficiary (vault-id uint))
```
Removes the transaction sender from vault beneficiaries.

**Requirements:**
- System must be enabled
- Vault must exist
- Caller must be an existing beneficiary

**Returns:** `(ok true)` or error

---

### `toggle-vault-lock`
```clarity
(toggle-vault-lock (vault-id uint))
```
Toggles the lock status of a vault (locked/unlocked).

**Requirements:**
- System must be enabled
- Vault must exist
- Caller must be vault owner

**Returns:** `(ok new-lock-status)` or error

---

### `toggle-system-status`
```clarity
(toggle-system-status)
```
Admin-only function to enable or disable the entire system.

**Requirements:**
- Caller must be vault admin

**Returns:** `(ok system-status)` or error

## Read-Only Functions

### `get-vault-info`
```clarity
(get-vault-info (vault-id uint))
```
Returns complete vault information or `none` if vault doesn't exist.

---

### `get-vault-asset`
```clarity
(get-vault-asset (vault-id uint) (release-time uint))
```
Retrieves asset details for a specific vault and release time.

---

### `is-beneficiary`
```clarity
(is-beneficiary (vault-id uint) (beneficiary principal))
```
Checks if a principal is an approved beneficiary of a vault.

---

### `get-beneficiary-info`
```clarity
(get-beneficiary-info (vault-id uint) (beneficiary principal))
```
Returns detailed beneficiary information including approval status and addition time.

---

### `get-next-vault-id`
```clarity
(get-next-vault-id)
```
Returns the next available vault ID.

---

### `get-system-status`
```clarity
(get-system-status)
```
Returns whether the system is currently enabled.

---

### `get-vault-admin`
```clarity
(get-vault-admin)
```
Returns the principal address of the vault administrator.

---

### `check-vault-owner`
```clarity
(check-vault-owner (vault-id uint) (caller principal))
```
Verifies if a given principal is the owner of a vault.

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-admin-only` | Operation requires admin privileges |
| u101 | `err-not-found` | Vault or beneficiary not found |
| u102 | `err-invalid-vault` | Invalid vault parameters |
| u103 | `err-unauthorized` | Caller lacks required permissions |
| u104 | `err-vault-exists` | Vault or beneficiary already exists |
| u105 | `err-invalid-release-time` | Invalid release time specified |

## Usage Examples

### Creating a Vault
```clarity
(contract-call? .token-vault create-vault "Family Trust" "Long-term asset storage")
;; Returns: (ok u1)
```

### Locking an Asset
```clarity
(contract-call? .token-vault lock-asset u1 "100 STX tokens" u144000)
;; Locks asset in vault 1, release time at block 144000
```

### Adding a Beneficiary
```clarity
(contract-call? .token-vault add-beneficiary u1)
;; Adds caller as beneficiary to vault 1
```

### Checking Vault Status
```clarity
(contract-call? .token-vault get-vault-info u1)
;; Returns vault details including lock status and beneficiary count
```

## Security Considerations

1. **Owner Control**: Only vault owners can lock assets and toggle vault locks
2. **Admin Privileges**: System-wide controls are restricted to the contract deployer
3. **Cryptographic Signatures**: Assets are signed using SHA-256 for verification
4. **Lock Mechanism**: Locked vaults prevent asset modifications until unlocked
5. **Block Height Tracking**: All actions are timestamped with block heights for auditability

## Deployment

1. Deploy the contract to the Stacks blockchain
2. The deployer becomes the `vault-admin`
3. System starts in enabled state (`system-enabled: true`)
4. First vault ID will be `u1`

## Testing Recommendations

- Test vault creation with various name and purpose combinations
- Verify permission checks for owner-only operations
- Test beneficiary addition and removal flows
- Validate asset locking with different release times
- Test admin emergency controls
- Verify error handling for all edge cases

## Future Enhancements

Potential improvements for future versions:
- STX token transfer integration
- Multi-signature support for vault operations
- Time-locked asset release automation
- Vault transfer functionality
- Enhanced beneficiary permissions and roles
- Event emission for off-chain tracking