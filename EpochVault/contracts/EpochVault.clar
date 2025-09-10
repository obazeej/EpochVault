;; EpochVault - Temporal Asset Sanctuary
;; A secure way to lock STX and fungible tokens in temporal stasis with guardian system

(define-data-var vault-overseer principal tx-sender)

;; Constants for validation
(define-constant MIN-STASIS-PERIOD u144) ;; Minimum 1 day stasis period (assuming 144 blocks per day)
(define-constant MAX-STASIS-PERIOD u52560) ;; Maximum 1 year stasis period
(define-constant MIN-EMERGENCE-WINDOW u144) ;; Minimum 1 day emergence window
(define-constant DEFAULT-EMERGENCE-WINDOW u4320) ;; Default 30 days emergence window

;; Guardian Status
(define-constant GUARDIAN-ACTIVE u1)
(define-constant GUARDIAN-STANDBY u2)
(define-constant GUARDIAN-INACTIVE u0)

;; Vault structure
(define-map epoch-vaults
    { keeper: principal }
    {
        holdings: uint,
        release-height: uint,
        stasis-duration: uint,
        guardian: (optional principal),
        guardian-status: uint,
        emergence-window: uint,
        last-heartbeat: uint,
        holding-type: (string-ascii 32)
    }
)

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-NO-VAULT (err u101))
(define-constant ERR-VAULT-EXISTS (err u102))
(define-constant ERR-STILL-LOCKED (err u103))
(define-constant ERR-EMERGENCE-EXPIRED (err u104))
(define-constant ERR-INSUFFICIENT-HOLDINGS (err u105))
(define-constant ERR-INVALID-STASIS-PERIOD (err u106))
(define-constant ERR-EXTENSION-TOO-BRIEF (err u107))
(define-constant ERR-INVALID-GUARDIAN (err u108))
(define-constant ERR-NO-GUARDIAN (err u109))
(define-constant ERR-GUARDIAN-NOT-ACTIVE (err u110))

;; Read-only functions
(define-read-only (get-vault-info (keeper principal))
    (map-get? epoch-vaults { keeper: keeper })
)

(define-read-only (is-unlocked (keeper principal))
    (let (
        (vault (unwrap! (get-vault-info keeper) false))
        (current-height stacks-block-height)
    )
    (>= current-height (get release-height vault)))
)

(define-read-only (get-remaining-stasis (keeper principal))
    (let (
        (vault (unwrap! (get-vault-info keeper) u0))
        (current-height stacks-block-height)
    )
    (if (>= current-height (get release-height vault))
        u0
        (- (get release-height vault) current-height)))
)

(define-read-only (can-execute-emergency-release (keeper principal) (guardian principal))
    (let (
        (vault (unwrap! (get-vault-info keeper) false))
        (current-height stacks-block-height)
        (emergence-deadline (+ (get release-height vault) (get emergence-window vault)))
        (silence-duration (- current-height (get last-heartbeat vault)))
    )
    (and
        (is-eq (some guardian) (get guardian vault))
        (is-eq (get guardian-status vault) GUARDIAN-ACTIVE)
        (or 
            (>= current-height emergence-deadline)
            (>= silence-duration (get emergence-window vault))
        )
    ))
)

;; Public functions
(define-public (create-vault (stasis-duration uint) (guardian (optional principal)) (emergence-window uint))
    (let (
        (release-height (+ stacks-block-height stasis-duration))
        (actual-emergence-window (if (< emergence-window MIN-EMERGENCE-WINDOW) 
                                DEFAULT-EMERGENCE-WINDOW 
                                emergence-window))
    )
    (asserts! (is-none (get-vault-info tx-sender)) ERR-VAULT-EXISTS)
    (asserts! (and (>= stasis-duration MIN-STASIS-PERIOD) (<= stasis-duration MAX-STASIS-PERIOD)) ERR-INVALID-STASIS-PERIOD)
    
    (map-set epoch-vaults
        { keeper: tx-sender }
        {
            holdings: u0,
            release-height: release-height,
            stasis-duration: stasis-duration,
            guardian: guardian,
            guardian-status: (if (is-some guardian) GUARDIAN-ACTIVE GUARDIAN-INACTIVE),
            emergence-window: actual-emergence-window,
            last-heartbeat: stacks-block-height,
            holding-type: "STX"
        }
    )
    (ok true))
)

(define-public (extend-stasis (additional-blocks uint))
    (let (
        (vault (unwrap! (get-vault-info tx-sender) ERR-NO-VAULT))
        (current-height stacks-block-height)
        (new-release-height (+ (get release-height vault) additional-blocks))
        (new-duration (+ (get stasis-duration vault) additional-blocks))
    )
    (asserts! (>= additional-blocks MIN-STASIS-PERIOD) ERR-EXTENSION-TOO-BRIEF)
    (asserts! (<= new-duration MAX-STASIS-PERIOD) ERR-INVALID-STASIS-PERIOD)
    
    (map-set epoch-vaults
        { keeper: tx-sender }
        (merge vault {
            release-height: new-release-height,
            stasis-duration: new-duration,
            last-heartbeat: stacks-block-height
        })
    )
    (ok true))
)

(define-public (assign-guardian (new-guardian (optional principal)))
    (let (
        (vault (unwrap! (get-vault-info tx-sender) ERR-NO-VAULT))
    )
    (map-set epoch-vaults
        { keeper: tx-sender }
        (merge vault {
            guardian: new-guardian,
            guardian-status: (if (is-some new-guardian) GUARDIAN-ACTIVE GUARDIAN-INACTIVE),
            last-heartbeat: stacks-block-height
        })
    )
    (ok true))
)

(define-public (store-holdings (amount uint))
    (let (
        (vault (unwrap! (get-vault-info tx-sender) ERR-NO-VAULT))
    )
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set epoch-vaults
        { keeper: tx-sender }
        (merge vault {
            holdings: (+ (get holdings vault) amount),
            last-heartbeat: stacks-block-height
        })
    )
    (ok true))
)

(define-public (withdraw-holdings (amount uint))
    (let (
        (vault (unwrap! (get-vault-info tx-sender) ERR-NO-VAULT))
        (current-height stacks-block-height)
    )
    (asserts! (>= current-height (get release-height vault)) ERR-STILL-LOCKED)
    (asserts! (<= amount (get holdings vault)) ERR-INSUFFICIENT-HOLDINGS)
    
    (try! (as-contract (stx-transfer? amount (as-contract tx-sender) tx-sender)))
    (map-set epoch-vaults
        { keeper: tx-sender }
        (merge vault {
            holdings: (- (get holdings vault) amount),
            last-heartbeat: stacks-block-height
        })
    )
    (ok true))
)

(define-public (emergency-release (keeper principal))
    (let (
        (vault (unwrap! (get-vault-info keeper) ERR-NO-VAULT))
        (current-height stacks-block-height)
        (emergence-deadline (+ (get release-height vault) (get emergence-window vault)))
        (silence-duration (- current-height (get last-heartbeat vault)))
    )
    ;; Verify guardian status and conditions
    (asserts! (is-some (get guardian vault)) ERR-NO-GUARDIAN)
    (asserts! (is-eq (some tx-sender) (get guardian vault)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get guardian-status vault) GUARDIAN-ACTIVE) ERR-GUARDIAN-NOT-ACTIVE)
    (asserts! (or 
        (>= current-height emergence-deadline)
        (>= silence-duration (get emergence-window vault))
    ) ERR-STILL-LOCKED)
    
    ;; Transfer holdings and close vault
    (try! (as-contract (stx-transfer? (get holdings vault) (as-contract tx-sender) tx-sender)))
    (map-delete epoch-vaults { keeper: keeper })
    (ok true))
)

(define-public (send-heartbeat)
    (let (
        (vault (unwrap! (get-vault-info tx-sender) ERR-NO-VAULT))
    )
    (map-set epoch-vaults
        { keeper: tx-sender }
        (merge vault { last-heartbeat: stacks-block-height })
    )
    (ok true))
)