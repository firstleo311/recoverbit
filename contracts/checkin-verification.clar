
;; Check-in Verification Contract
;; Manages daily recovery check-ins, streak tracking, and reward distribution
;; Works in conjunction with the Recovery Token contract

;; Contract deployer and administrative functions
(define-data-var contract-owner principal tx-sender)

;; Recovery Token contract reference (to be set after deployment)
(define-data-var recovery-token-contract principal 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM.recovery-token)

;; Check-in configuration
(define-constant blocks-per-day u144) ;; Approximate blocks per day on Stacks
(define-constant base-checkin-reward u10) ;; Base RBT tokens per check-in
(define-constant weekend-bonus u5) ;; Additional tokens for weekend check-ins
(define-constant min-checkin-interval blocks-per-day) ;; Minimum blocks between check-ins

;; Streak reward thresholds and amounts
(define-constant streak-7-bonus u5)
(define-constant streak-30-bonus u25)
(define-constant streak-90-bonus u100)
(define-constant streak-365-bonus u500)

;; User registration and recovery tracking
(define-map user-profiles principal {
    recovery-start-date: uint,
    total-checkins: uint,
    last-checkin-block: uint,
    current-streak: uint,
    longest-streak: uint,
    total-tokens-earned: uint,
    is-active: bool
})

;; Daily check-in records
(define-map daily-checkins {user: principal, day: uint} {
    block-height: uint,
    timestamp: uint,
    reward-amount: uint,
    streak-at-checkin: uint,
    verification-hash: (buff 32)
})

;; Streak milestone tracking
(define-map streak-milestones principal {
    streak-7-count: uint,
    streak-30-count: uint,
    streak-90-count: uint,
    streak-365-count: uint,
    last-milestone-block: uint
})

;; Recovery verification system
(define-map recovery-verification principal {
    verification-method: (string-ascii 20),
    last-verification: uint,
    verification-count: uint,
    trusted-verifier: (optional principal)
})

;; Global statistics
(define-data-var total-users uint u0)
(define-data-var total-checkins uint u0)
(define-data-var total-rewards-distributed uint u0)
(define-data-var active-streaks uint u0)

;; Error constants
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_USER_NOT_REGISTERED (err u201))
(define-constant ERR_ALREADY_CHECKED_IN (err u202))
(define-constant ERR_TOO_SOON_FOR_CHECKIN (err u203))
(define-constant ERR_INVALID_VERIFICATION (err u204))
(define-constant ERR_USER_INACTIVE (err u205))
(define-constant ERR_INVALID_RECOVERY_DATE (err u206))
(define-constant ERR_CONTRACT_CALL_FAILED (err u207))
(define-constant ERR_INVALID_INPUT (err u208))

;; Administrative function to set recovery token contract
(define-public (set-recovery-token-contract (contract-addr principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
        (var-set recovery-token-contract contract-addr)
        (ok true)
    )
)

;; User registration for recovery program
(define-public (register-user (recovery-start-date uint) (verification-method (string-ascii 20)))
    (let (
        (current-block block-height)
    )
        ;; Validate inputs
        (asserts! (<= recovery-start-date current-block) ERR_INVALID_RECOVERY_DATE)
        (asserts! (is-none (map-get? user-profiles tx-sender)) ERR_UNAUTHORIZED)
        
        ;; Register user profile
        (map-set user-profiles tx-sender {
            recovery-start-date: recovery-start-date,
            total-checkins: u0,
            last-checkin-block: u0,
            current-streak: u0,
            longest-streak: u0,
            total-tokens-earned: u0,
            is-active: true
        })
        
        ;; Initialize streak milestones
        (map-set streak-milestones tx-sender {
            streak-7-count: u0,
            streak-30-count: u0,
            streak-90-count: u0,
            streak-365-count: u0,
            last-milestone-block: current-block
        })
        
        ;; Set verification method
        (map-set recovery-verification tx-sender {
            verification-method: verification-method,
            last-verification: current-block,
            verification-count: u0,
            trusted-verifier: none
        })
        
        ;; Update global stats
        (var-set total-users (+ (var-get total-users) u1))
        
        (ok true)
    )
)

;; Calculate reward amount including streaks and bonuses
(define-private (calculate-reward (user principal) (current-streak uint) (is-weekend bool))
    (let (
        (base-reward (if is-weekend (+ base-checkin-reward weekend-bonus) base-checkin-reward))
        (streak-bonus 
            (if (>= current-streak u365)
                streak-365-bonus
                (if (>= current-streak u90)
                    streak-90-bonus
                    (if (>= current-streak u30)
                        streak-30-bonus
                        (if (>= current-streak u7)
                            streak-7-bonus
                            u0
                        )
                    )
                )
            )
        )
    )
        (+ base-reward streak-bonus)
    )
)

;; Check if it's a weekend (simplified - assumes block numbers follow pattern)
(define-private (is-weekend-day (block-num uint))
    (let ((day-of-week (mod (/ block-num blocks-per-day) u7)))
        (or (is-eq day-of-week u0) (is-eq day-of-week u6)) ;; Sunday or Saturday
    )
)

;; Generate verification hash for check-in
(define-private (generate-verification-hash (user principal) (block-height uint))
    (keccak256 (concat (concat (unwrap-panic (principal-destruct? user)) (unwrap-panic (to-consensus-buff? block-height))) (unwrap-panic (to-consensus-buff? stacks-block-height))))
)

;; Update streak milestones and award bonuses
(define-private (update-streak-milestones (user principal) (new-streak uint))
    (let (
        (milestones (default-to 
            {streak-7-count: u0, streak-30-count: u0, streak-90-count: u0, streak-365-count: u0, last-milestone-block: u0}
            (map-get? streak-milestones user)
        ))
    )
        (let (
            (new-milestones 
                {streak-7-count: 
                    (if (and (>= new-streak u7) (< (get current-streak (unwrap-panic (map-get? user-profiles user))) u7))
                        (+ (get streak-7-count milestones) u1)
                        (get streak-7-count milestones)
                    ),
                 streak-30-count: 
                    (if (and (>= new-streak u30) (< (get current-streak (unwrap-panic (map-get? user-profiles user))) u30))
                        (+ (get streak-30-count milestones) u1)
                        (get streak-30-count milestones)
                    ),
                 streak-90-count: 
                    (if (and (>= new-streak u90) (< (get current-streak (unwrap-panic (map-get? user-profiles user))) u90))
                        (+ (get streak-90-count milestones) u1)
                        (get streak-90-count milestones)
                    ),
                 streak-365-count: 
                    (if (and (>= new-streak u365) (< (get current-streak (unwrap-panic (map-get? user-profiles user))) u365))
                        (+ (get streak-365-count milestones) u1)
                        (get streak-365-count milestones)
                    ),
                 last-milestone-block: block-height
                }
            )
        )
            (map-set streak-milestones user new-milestones)
            true
        )
    )
)

;; Main check-in function
(define-public (daily-checkin (verification-data (buff 32)))
    (let (
        (user-data (unwrap! (map-get? user-profiles tx-sender) ERR_USER_NOT_REGISTERED))
        (current-block block-height)
        (current-day (/ current-block blocks-per-day))
        (last-checkin-day (/ (get last-checkin-block user-data) blocks-per-day))
        (blocks-since-last (- current-block (get last-checkin-block user-data)))
    )
        ;; Validate user and check-in conditions
        (asserts! (get is-active user-data) ERR_USER_INACTIVE)
        (asserts! (not (is-eq current-day last-checkin-day)) ERR_ALREADY_CHECKED_IN)
        (asserts! (or (is-eq (get last-checkin-block user-data) u0) (>= blocks-since-last min-checkin-interval)) ERR_TOO_SOON_FOR_CHECKIN)
        
        ;; Calculate new streak
        (let (
            (is-consecutive (or 
                (is-eq (get last-checkin-block user-data) u0) ;; First check-in
                (and (> blocks-since-last min-checkin-interval) (<= blocks-since-last (* min-checkin-interval u2))) ;; Within grace period
            ))
            (new-streak (if is-consecutive (+ (get current-streak user-data) u1) u1))
            (is-weekend (is-weekend-day current-block))
            (reward-amount (calculate-reward tx-sender new-streak is-weekend))
            (verification-hash (generate-verification-hash tx-sender current-block))
        )
            ;; Record daily check-in
            (map-set daily-checkins {user: tx-sender, day: current-day} {
                block-height: current-block,
                timestamp: stacks-block-height,
                reward-amount: reward-amount,
                streak-at-checkin: new-streak,
                verification-hash: verification-hash
            })
            
            ;; Update user profile
            (map-set user-profiles tx-sender {
                recovery-start-date: (get recovery-start-date user-data),
                total-checkins: (+ (get total-checkins user-data) u1),
                last-checkin-block: current-block,
                current-streak: new-streak,
                longest-streak: (if (> new-streak (get longest-streak user-data)) new-streak (get longest-streak user-data)),
                total-tokens-earned: (+ (get total-tokens-earned user-data) reward-amount),
                is-active: true
            })
            
            ;; Update streak milestones
            (update-streak-milestones tx-sender new-streak)
            
            ;; Update verification record
            (let ((verify-data (unwrap-panic (map-get? recovery-verification tx-sender))))
                (map-set recovery-verification tx-sender {
                    verification-method: (get verification-method verify-data),
                    last-verification: current-block,
                    verification-count: (+ (get verification-count verify-data) u1),
                    trusted-verifier: (get trusted-verifier verify-data)
                })
            )
            
            ;; Update global statistics
            (var-set total-checkins (+ (var-get total-checkins) u1))
            (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) reward-amount))
            
            ;; Mint reward tokens (call to recovery token contract)
            ;; Note: This would require the recovery-token contract to authorize this contract as a minter
            ;; For now, we'll return the reward amount that should be minted
            
            (ok {
                reward-amount: reward-amount,
                new-streak: new-streak,
                total-checkins: (get total-checkins user-data),
                verification-hash: verification-hash
            })
        )
    )
)

;; Deactivate user account
(define-public (deactivate-account)
    (let (
        (user-data (unwrap! (map-get? user-profiles tx-sender) ERR_USER_NOT_REGISTERED))
    )
        (map-set user-profiles tx-sender {
            recovery-start-date: (get recovery-start-date user-data),
            total-checkins: (get total-checkins user-data),
            last-checkin-block: (get last-checkin-block user-data),
            current-streak: (get current-streak user-data),
            longest-streak: (get longest-streak user-data),
            total-tokens-earned: (get total-tokens-earned user-data),
            is-active: false
        })
        
        (ok true)
    )
)

;; Reactivate user account
(define-public (reactivate-account)
    (let (
        (user-data (unwrap! (map-get? user-profiles tx-sender) ERR_USER_NOT_REGISTERED))
    )
        (map-set user-profiles tx-sender {
            recovery-start-date: (get recovery-start-date user-data),
            total-checkins: (get total-checkins user-data),
            last-checkin-block: (get last-checkin-block user-data),
            current-streak: u0, ;; Reset streak on reactivation
            longest-streak: (get longest-streak user-data),
            total-tokens-earned: (get total-tokens-earned user-data),
            is-active: true
        })
        
        (ok true)
    )
)

;; Read-only functions

;; Get user profile information
(define-read-only (get-user-profile (user principal))
    (map-get? user-profiles user)
)

;; Get daily check-in record
(define-read-only (get-daily-checkin (user principal) (day uint))
    (map-get? daily-checkins {user: user, day: day})
)

;; Get user streak milestones
(define-read-only (get-streak-milestones (user principal))
    (map-get? streak-milestones user)
)

;; Get user verification info
(define-read-only (get-verification-info (user principal))
    (map-get? recovery-verification user)
)

;; Get current streak for user
(define-read-only (get-current-streak (user principal))
    (match (map-get? user-profiles user)
        user-data (ok (get current-streak user-data))
        ERR_USER_NOT_REGISTERED
    )
)

;; Check if user can check in today
(define-read-only (can-checkin-today (user principal))
    (match (map-get? user-profiles user)
        user-data 
            (let (
                (current-day (/ block-height blocks-per-day))
                (last-checkin-day (/ (get last-checkin-block user-data) blocks-per-day))
            )
                (ok (and 
                    (get is-active user-data)
                    (not (is-eq current-day last-checkin-day))
                ))
            )
        ERR_USER_NOT_REGISTERED
    )
)

;; Get recovery days since start
(define-read-only (get-recovery-days (user principal))
    (match (map-get? user-profiles user)
        user-data 
            (let ((days-in-recovery (/ (- block-height (get recovery-start-date user-data)) blocks-per-day)))
                (ok days-in-recovery)
            )
        ERR_USER_NOT_REGISTERED
    )
)

;; Get global statistics
(define-read-only (get-global-stats)
    {
        total-users: (var-get total-users),
        total-checkins: (var-get total-checkins),
        total-rewards-distributed: (var-get total-rewards-distributed),
        active-streaks: (var-get active-streaks)
    }
)

;; Get contract configuration
(define-read-only (get-contract-config)
    {
        blocks-per-day: blocks-per-day,
        base-checkin-reward: base-checkin-reward,
        weekend-bonus: weekend-bonus,
        recovery-token-contract: (var-get recovery-token-contract)
    }
)

;; Get contract owner
(define-read-only (get-contract-owner)
    (var-get contract-owner)
)
