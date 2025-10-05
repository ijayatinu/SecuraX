;; SecuraX Smart Contract
;; A secure asset locking and time-release system for the Stacks blockchain

;; Constants
(define-constant vault-admin tx-sender)
(define-constant err-admin-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-vault (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-vault-exists (err u104))
(define-constant err-invalid-release-time (err u105))

;; Data Variables
(define-data-var next-vault-id uint u1)
(define-data-var system-enabled bool true)

;; Data Maps
(define-map vaults 
  { vault-id: uint }
  {
    owner: principal,
    vault-name: (string-ascii 64),
    purpose: (string-ascii 256),
    initialized-at: uint,
    is-unlocked: bool,
    beneficiary-count: uint
  }
)

(define-map vault-assets
  { vault-id: uint, release-time: uint }
  {
    asset-details: (string-ascii 512),
    locked-height: uint,
    asset-signature: (buff 32)
  }
)

(define-map vault-beneficiaries
  { vault-id: uint, beneficiary: principal }
  { added-at: uint, is-approved: bool }
)

(define-map owner-vaults
  { owner: principal, vault-id: uint }
  { initialized-at: uint }
)

;; Private Functions
(define-private (is-vault-admin)
  (is-eq tx-sender vault-admin)
)

(define-private (is-vault-owner (vault-id uint))
  (match (map-get? vaults { vault-id: vault-id })
    vault-info (is-eq tx-sender (get owner vault-info))
    false
  )
)

(define-private (vault-exists (vault-id uint))
  (is-some (map-get? vaults { vault-id: vault-id }))
)

(define-private (generate-asset-signature (asset-details (string-ascii 512)) (release-time uint))
  (sha256 (concat (unwrap-panic (to-consensus-buff? asset-details)) 
                  (unwrap-panic (to-consensus-buff? release-time))))
)

;; Public Functions

;; Create a new vault
(define-public (create-vault (vault-name (string-ascii 64)) (purpose (string-ascii 256)))
  (let (
    (vault-id (var-get next-vault-id))
    (current-height burn-block-height)
  )
    (asserts! (var-get system-enabled) err-unauthorized)
    (asserts! (> (len vault-name) u0) err-invalid-vault)
    
    (map-set vaults 
      { vault-id: vault-id }
      {
        owner: tx-sender,
        vault-name: vault-name,
        purpose: purpose,
        initialized-at: current-height,
        is-unlocked: true,
        beneficiary-count: u0
      }
    )
    
    (map-set owner-vaults
      { owner: tx-sender, vault-id: vault-id }
      { initialized-at: current-height }
    )
    
    (var-set next-vault-id (+ vault-id u1))
    (ok vault-id)
  )
)

;; Lock assets in vault
(define-public (lock-asset (vault-id uint) (asset-details (string-ascii 512)) (release-time uint))
  (let (
    (current-height burn-block-height)
    (asset-signature (generate-asset-signature asset-details release-time))
  )
    (asserts! (var-get system-enabled) err-unauthorized)
    (asserts! (vault-exists vault-id) err-not-found)
    (asserts! (is-vault-owner vault-id) err-unauthorized)
    (asserts! (> release-time u0) err-invalid-release-time)
    (asserts! (> (len asset-details) u0) err-invalid-vault)
    
    (asserts! (is-some (map-get? vaults { vault-id: vault-id })) err-not-found)
    (asserts! (get is-unlocked (unwrap-panic (map-get? vaults { vault-id: vault-id }))) err-unauthorized)
    
    (map-set vault-assets
      { vault-id: vault-id, release-time: release-time }
      {
        asset-details: asset-details,
        locked-height: burn-block-height,
        asset-signature: asset-signature
      }
    )
    
    (ok true)
  )
)

;; Add beneficiary to vault
(define-public (add-beneficiary (vault-id uint))
  (let (
    (current-height burn-block-height)
  )
    (asserts! (var-get system-enabled) err-unauthorized)
    (asserts! (vault-exists vault-id) err-not-found)
    (asserts! (is-none (map-get? vault-beneficiaries { vault-id: vault-id, beneficiary: tx-sender })) err-vault-exists)
    
    (map-set vault-beneficiaries
      { vault-id: vault-id, beneficiary: tx-sender }
      { added-at: current-height, is-approved: true }
    )
    
    (let (
      (vault-info (unwrap! (map-get? vaults { vault-id: vault-id }) err-not-found))
    )
      (map-set vaults
        { vault-id: vault-id }
        (merge vault-info { beneficiary-count: (+ (get beneficiary-count vault-info) u1) }))
    )
    
    (ok true)
  )
)

;; Remove beneficiary from vault
(define-public (remove-beneficiary (vault-id uint))
  (begin
    (asserts! (var-get system-enabled) err-unauthorized)
    (asserts! (vault-exists vault-id) err-not-found)
    (asserts! (is-some (map-get? vault-beneficiaries { vault-id: vault-id, beneficiary: tx-sender })) err-not-found)
    
    (map-delete vault-beneficiaries { vault-id: vault-id, beneficiary: tx-sender })
    
    (let (
      (vault-info (unwrap! (map-get? vaults { vault-id: vault-id }) err-not-found))
    )
      (map-set vaults
        { vault-id: vault-id }
        (merge vault-info { beneficiary-count: (- (get beneficiary-count vault-info) u1) }))
    )
    
    (ok true)
  )
)

;; Toggle vault lock status (only owner)
(define-public (toggle-vault-lock (vault-id uint))
  (let (
    (vault-info (unwrap! (map-get? vaults { vault-id: vault-id }) err-not-found))
    (new-lock-status (not (get is-unlocked vault-info)))
  )
    (asserts! (var-get system-enabled) err-unauthorized)
    (asserts! (vault-exists vault-id) err-not-found)
    (asserts! (is-vault-owner vault-id) err-unauthorized)
    
    (map-set vaults
      { vault-id: vault-id }
      (merge vault-info { is-unlocked: new-lock-status }))
    (ok new-lock-status)
  )
)

;; Admin function to toggle system status
(define-public (toggle-system-status)
  (begin
    (asserts! (is-vault-admin) err-admin-only)
    (var-set system-enabled (not (var-get system-enabled)))
    (ok (var-get system-enabled))
  )
)

;; Read-only Functions

;; Get vault information
(define-read-only (get-vault-info (vault-id uint))
  (map-get? vaults { vault-id: vault-id })
)

;; Get asset details at specific release time
(define-read-only (get-vault-asset (vault-id uint) (release-time uint))
  (map-get? vault-assets { vault-id: vault-id, release-time: release-time })
)

;; Check if user is beneficiary
(define-read-only (is-beneficiary (vault-id uint) (beneficiary principal))
  (match (map-get? vault-beneficiaries { vault-id: vault-id, beneficiary: beneficiary })
    ben-info (get is-approved ben-info)
    false
  )
)

;; Get beneficiary info
(define-read-only (get-beneficiary-info (vault-id uint) (beneficiary principal))
  (map-get? vault-beneficiaries { vault-id: vault-id, beneficiary: beneficiary })
)

;; Get current vault ID counter
(define-read-only (get-next-vault-id)
  (var-get next-vault-id)
)

;; Get system status
(define-read-only (get-system-status)
  (var-get system-enabled)
)

;; Get vault admin
(define-read-only (get-vault-admin)
  vault-admin
)

;; Check if caller is vault owner
(define-read-only (check-vault-owner (vault-id uint) (caller principal))
  (match (map-get? vaults { vault-id: vault-id })
    vault-info (is-eq caller (get owner vault-info))
    false
  )
)