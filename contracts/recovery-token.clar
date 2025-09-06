;; Recovery Token (RBT) - Rehab Support Token System
;; A fungible token system designed to incentivize rehabilitation and recovery
;; through verified check-ins and milestone achievements

;; Define the token according to SIP-010 standard
(define-fungible-token recovery-token)

;; Token metadata
(define-data-var token-name (string-ascii 32) "Recovery Token")
(define-data-var token-symbol (string-ascii 10) "RBT")
(define-data-var token-decimals uint u6)
(define-data-var token-uri (optional (string-utf8 256)) none)

;; Token supply management
(define-data-var total-supply uint u0)
(define-constant max-supply u100000000) ;; 100 million tokens max supply

;; Contract owner for administrative functions
(define-data-var contract-owner principal tx-sender)

;; Authorized minters (e.g., check-in verification contract)
(define-map authorized-minters principal bool)

;; User balances tracking (redundant with built-in but useful for queries)
(define-map user-balances principal uint)

;; Transaction history for audit purposes
(define-map transaction-history uint {
    from: principal,
    to: principal,
    amount: uint,
    block-height: uint,
    timestamp: uint
})
(define-data-var transaction-counter uint u0)

;; Recovery milestone tracking
(define-map user-milestones principal {
    days-30-claimed: bool,
    days-90-claimed: bool,
    days-365-claimed: bool,
    total-tokens-earned: uint,
    recovery-start-block: uint
})

;; Error constants
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INSUFFICIENT_BALANCE (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_MAX_SUPPLY_EXCEEDED (err u103))
(define-constant ERR_INVALID_RECIPIENT (err u104))
(define-constant ERR_SELF_TRANSFER (err u105))
(define-constant ERR_MILESTONE_ALREADY_CLAIMED (err u106))
(define-constant ERR_MILESTONE_NOT_REACHED (err u107))

;; Administrative function to add authorized minters
(define-public (add-authorized-minter (minter principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
        (map-set authorized-minters minter true)
        (ok true)
    )
)

;; Administrative function to remove authorized minters
(define-public (remove-authorized-minter (minter principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
        (map-delete authorized-minters minter)
        (ok true)
    )
)

;; Check if an address is an authorized minter
(define-read-only (is-authorized-minter (minter principal))
    (default-to false (map-get? authorized-minters minter))
)

;; Initialize user milestone tracking
(define-private (initialize-user-milestones (user principal))
    (if (is-none (map-get? user-milestones user))
        (map-set user-milestones user {
            days-30-claimed: false,
            days-90-claimed: false,
            days-365-claimed: false,
            total-tokens-earned: u0,
            recovery-start-block: burn-block-height
        })
        true
    )
)

;; Mint tokens - only for authorized minters
(define-public (mint-tokens (recipient principal) (amount uint))
    (let (
        (current-supply (var-get total-supply))
        (new-supply (+ current-supply amount))
        (current-balance (ft-get-balance recovery-token recipient))
    )
        ;; Validate inputs
        (asserts! (is-authorized-minter tx-sender) ERR_UNAUTHORIZED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (<= new-supply max-supply) ERR_MAX_SUPPLY_EXCEEDED)
        
        ;; Initialize user milestones if needed
        (initialize-user-milestones recipient)
        
        ;; Mint tokens
        (try! (ft-mint? recovery-token amount recipient))
        
        ;; Update total supply
        (var-set total-supply new-supply)
        
        ;; Update user balance tracking
        (map-set user-balances recipient (+ current-balance amount))
        
        ;; Record transaction
        (let ((tx-id (var-get transaction-counter)))
            (map-set transaction-history tx-id {
                from: tx-sender,
                to: recipient,
                amount: amount,
                block-height: burn-block-height,
                timestamp: stacks-block-height
            })
            (var-set transaction-counter (+ tx-id u1))
        )
        
        ;; Update user milestone tracking
        (let ((user-data (unwrap-panic (map-get? user-milestones recipient))))
            (map-set user-milestones recipient {
                days-30-claimed: (get days-30-claimed user-data),
                days-90-claimed: (get days-90-claimed user-data),
                days-365-claimed: (get days-365-claimed user-data),
                total-tokens-earned: (+ (get total-tokens-earned user-data) amount),
                recovery-start-block: (get recovery-start-block user-data)
            })
        )
        
        (ok amount)
    )
)

;; Transfer tokens between users
(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
    (let (
        (sender-balance (ft-get-balance recovery-token sender))
    )
        ;; Validate inputs
        (asserts! (is-eq tx-sender sender) ERR_UNAUTHORIZED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (not (is-eq sender recipient)) ERR_SELF_TRANSFER)
        (asserts! (>= sender-balance amount) ERR_INSUFFICIENT_BALANCE)
        
        ;; Initialize recipient milestones if needed
        (initialize-user-milestones recipient)
        
        ;; Execute transfer
        (try! (ft-transfer? recovery-token amount sender recipient))
        
        ;; Update balance tracking
        (map-set user-balances sender (- sender-balance amount))
        (map-set user-balances recipient 
            (+ (default-to u0 (map-get? user-balances recipient)) amount)
        )
        
        ;; Record transaction
        (let ((tx-id (var-get transaction-counter)))
            (map-set transaction-history tx-id {
                from: sender,
                to: recipient,
                amount: amount,
                block-height: burn-block-height,
                timestamp: stacks-block-height
            })
            (var-set transaction-counter (+ tx-id u1))
        )
        
        (ok true)
    )
)

;; Claim milestone rewards
(define-public (claim-milestone-reward (milestone-type (string-ascii 10)))
    (let (
        (user-data (unwrap! (map-get? user-milestones tx-sender) ERR_UNAUTHORIZED))
        (blocks-since-start (- burn-block-height (get recovery-start-block user-data)))
        (days-since-start (/ blocks-since-start u144)) ;; Assuming ~144 blocks per day
    )
        (if (is-eq milestone-type "30-days")
            (begin
                (asserts! (>= days-since-start u30) ERR_MILESTONE_NOT_REACHED)
                (asserts! (not (get days-30-claimed user-data)) ERR_MILESTONE_ALREADY_CLAIMED)
                
                ;; Mint milestone reward
                (try! (mint-tokens tx-sender u100)) ;; 100 RBT for 30 days
                
                ;; Mark milestone as claimed
                (map-set user-milestones tx-sender {
                    days-30-claimed: true,
                    days-90-claimed: (get days-90-claimed user-data),
                    days-365-claimed: (get days-365-claimed user-data),
                    total-tokens-earned: (get total-tokens-earned user-data),
                    recovery-start-block: (get recovery-start-block user-data)
                })
                
                (ok u100)
            )
            (if (is-eq milestone-type "90-days")
                (begin
                    (asserts! (>= days-since-start u90) ERR_MILESTONE_NOT_REACHED)
                    (asserts! (not (get days-90-claimed user-data)) ERR_MILESTONE_ALREADY_CLAIMED)
                    
                    ;; Mint milestone reward
                    (try! (mint-tokens tx-sender u500)) ;; 500 RBT for 90 days
                    
                    ;; Mark milestone as claimed
                    (map-set user-milestones tx-sender {
                        days-30-claimed: (get days-30-claimed user-data),
                        days-90-claimed: true,
                        days-365-claimed: (get days-365-claimed user-data),
                        total-tokens-earned: (get total-tokens-earned user-data),
                        recovery-start-block: (get recovery-start-block user-data)
                    })
                    
                    (ok u500)
                )
                (if (is-eq milestone-type "365-days")
                    (begin
                        (asserts! (>= days-since-start u365) ERR_MILESTONE_NOT_REACHED)
                        (asserts! (not (get days-365-claimed user-data)) ERR_MILESTONE_ALREADY_CLAIMED)
                        
                        ;; Mint milestone reward
                        (try! (mint-tokens tx-sender u2000)) ;; 2000 RBT for 1 year
                        
                        ;; Mark milestone as claimed
                        (map-set user-milestones tx-sender {
                            days-30-claimed: (get days-30-claimed user-data),
                            days-90-claimed: (get days-90-claimed user-data),
                            days-365-claimed: true,
                            total-tokens-earned: (get total-tokens-earned user-data),
                            recovery-start-block: (get recovery-start-block user-data)
                        })
                        
                        (ok u2000)
                    )
                    ERR_INVALID_AMOUNT ;; Invalid milestone type
                )
            )
        )
    )
)

;; SIP-010 Standard Functions

;; Get token name
(define-read-only (get-name)
    (ok (var-get token-name))
)

;; Get token symbol  
(define-read-only (get-symbol)
    (ok (var-get token-symbol))
)

;; Get token decimals
(define-read-only (get-decimals)
    (ok (var-get token-decimals))
)

;; Get total supply
(define-read-only (get-total-supply)
    (ok (ft-get-supply recovery-token))
)

;; Get token URI
(define-read-only (get-token-uri)
    (ok (var-get token-uri))
)

;; Get balance of specific user
(define-read-only (get-balance (account principal))
    (ok (ft-get-balance recovery-token account))
)

;; Additional utility functions

;; Get user milestone status
(define-read-only (get-user-milestones (user principal))
    (map-get? user-milestones user)
)

;; Get transaction history entry
(define-read-only (get-transaction (tx-id uint))
    (map-get? transaction-history tx-id)
)

;; Get current transaction counter
(define-read-only (get-transaction-counter)
    (var-get transaction-counter)
)

;; Get contract owner
(define-read-only (get-contract-owner)
    (var-get contract-owner)
)

;; Initialize contract with owner as authorized minter
(map-set authorized-minters (var-get contract-owner) true)


;; title: recovery-token
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

