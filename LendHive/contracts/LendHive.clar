;; LendHive - Decentralized Peer-to-Peer Lending Protocol
;; A complete lending platform for the Stacks blockchain

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_LOAN_NOT_FOUND (err u101))
(define-constant ERR_LOAN_ALREADY_EXISTS (err u102))
(define-constant ERR_INSUFFICIENT_COLLATERAL (err u103))
(define-constant ERR_LOAN_NOT_ACTIVE (err u104))
(define-constant ERR_LOAN_ALREADY_FUNDED (err u105))
(define-constant ERR_REPAYMENT_FAILED (err u106))
(define-constant ERR_INVALID_AMOUNT (err u107))
(define-constant ERR_LOAN_NOT_FUNDED (err u108))
(define-constant ERR_ALREADY_REPAID (err u109))
(define-constant ERR_NOT_BORROWER (err u110))
(define-constant ERR_NOT_LENDER (err u111))
(define-constant ERR_LOAN_DEFAULTED (err u112))
(define-constant ERR_COLLATERAL_CLAIM_FAILED (err u113))

;; Loan statuses
(define-constant STATUS_PENDING u0)
(define-constant STATUS_FUNDED u1)
(define-constant STATUS_REPAID u2)
(define-constant STATUS_DEFAULTED u3)

;; Data Variables
(define-data-var loan-nonce uint u0)
(define-data-var platform-fee-percentage uint u250) ;; 2.5% (250 basis points)
(define-data-var total-loans-created uint u0)
(define-data-var total-volume uint u0)

;; Data Maps
(define-map loans
    uint
    {
        borrower: principal,
        lender: (optional principal),
        amount: uint,
        collateral: uint,
        interest-rate: uint, ;; in basis points (e.g., 500 = 5%)
        duration: uint, ;; in blocks
        status: uint,
        created-at: uint,
        funded-at: (optional uint),
        repaid-at: (optional uint),
        due-block: (optional uint)
    }
)

(define-map user-loan-count principal uint)
(define-map user-total-borrowed principal uint)
(define-map user-total-lent principal uint)

;; Read-only functions
(define-read-only (get-loan (loan-id uint))
    (map-get? loans loan-id)
)

(define-read-only (get-loan-nonce)
    (ok (var-get loan-nonce))
)

(define-read-only (get-platform-fee)
    (ok (var-get platform-fee-percentage))
)

(define-read-only (get-user-loan-count (user principal))
    (default-to u0 (map-get? user-loan-count user))
)

(define-read-only (get-user-total-borrowed (user principal))
    (default-to u0 (map-get? user-total-borrowed user))
)

(define-read-only (get-user-total-lent (user principal))
    (default-to u0 (map-get? user-total-lent user))
)

(define-read-only (get-total-loans)
    (ok (var-get total-loans-created))
)

(define-read-only (get-total-volume)
    (ok (var-get total-volume))
)

(define-read-only (calculate-repayment-amount (loan-id uint))
    (match (map-get? loans loan-id)
        loan-data
        (let
            (
                (principal-amount (get amount loan-data))
                (interest-rate (get interest-rate loan-data))
                (interest-amount (/ (* principal-amount interest-rate) u10000))
                (total-repayment (+ principal-amount interest-amount))
            )
            (ok total-repayment)
        )
        ERR_LOAN_NOT_FOUND
    )
)

(define-read-only (is-loan-overdue (loan-id uint))
    (match (map-get? loans loan-id)
        loan-data
        (match (get due-block loan-data)
            due-block-height
            (ok (> stacks-block-height due-block-height))
            (ok false)
        )
        ERR_LOAN_NOT_FOUND
    )
)

;; Private functions
(define-private (increment-loan-nonce)
    (let ((current-nonce (var-get loan-nonce)))
        (var-set loan-nonce (+ current-nonce u1))
        current-nonce
    )
)

(define-private (update-user-stats (user principal) (amount uint) (is-borrower bool))
    (begin
        (map-set user-loan-count user (+ (get-user-loan-count user) u1))
        (if is-borrower
            (map-set user-total-borrowed user (+ (get-user-total-borrowed user) amount))
            (map-set user-total-lent user (+ (get-user-total-lent user) amount))
        )
        true
    )
)

;; Public functions
(define-public (create-loan-request (amount uint) (collateral uint) (interest-rate uint) (duration uint))
    (let
        (
            (loan-id (increment-loan-nonce))
        )
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (>= collateral (/ (* amount u150) u100)) ERR_INSUFFICIENT_COLLATERAL)
        (asserts! (> duration u0) ERR_INVALID_AMOUNT)
        
        (try! (stx-transfer? collateral tx-sender (as-contract tx-sender)))
        
        (map-set loans loan-id {
            borrower: tx-sender,
            lender: none,
            amount: amount,
            collateral: collateral,
            interest-rate: interest-rate,
            duration: duration,
            status: STATUS_PENDING,
            created-at: stacks-block-height,
            funded-at: none,
            repaid-at: none,
            due-block: none
        })
        
        (update-user-stats tx-sender amount true)
        (var-set total-loans-created (+ (var-get total-loans-created) u1))
        
        (ok loan-id)
    )
)

(define-public (fund-loan (loan-id uint))
    (let
        (
            (loan (unwrap! (map-get? loans loan-id) ERR_LOAN_NOT_FOUND))
            (amount (get amount loan))
            (borrower (get borrower loan))
            (duration (get duration loan))
            (due-block (+ stacks-block-height duration))
        )
        (asserts! (is-eq (get status loan) STATUS_PENDING) ERR_LOAN_ALREADY_FUNDED)
        (asserts! (is-none (get lender loan)) ERR_LOAN_ALREADY_FUNDED)
        
        (try! (stx-transfer? amount tx-sender borrower))
        
        (map-set loans loan-id (merge loan {
            lender: (some tx-sender),
            status: STATUS_FUNDED,
            funded-at: (some stacks-block-height),
            due-block: (some due-block)
        }))
        
        (update-user-stats tx-sender amount false)
        (var-set total-volume (+ (var-get total-volume) amount))
        
        (ok true)
    )
)

(define-public (repay-loan (loan-id uint))
    (let
        (
            (loan (unwrap! (map-get? loans loan-id) ERR_LOAN_NOT_FOUND))
            (borrower (get borrower loan))
            (lender (unwrap! (get lender loan) ERR_LOAN_NOT_FUNDED))
            (collateral (get collateral loan))
            (repayment-amount (unwrap! (calculate-repayment-amount loan-id) ERR_REPAYMENT_FAILED))
            (platform-fee (/ (* repayment-amount (var-get platform-fee-percentage)) u10000))
            (lender-payment (- repayment-amount platform-fee))
        )
        (asserts! (is-eq tx-sender borrower) ERR_NOT_BORROWER)
        (asserts! (is-eq (get status loan) STATUS_FUNDED) ERR_LOAN_NOT_ACTIVE)
        
        (try! (stx-transfer? lender-payment tx-sender lender))
        (try! (stx-transfer? platform-fee tx-sender CONTRACT_OWNER))
        (try! (as-contract (stx-transfer? collateral tx-sender borrower)))
        
        (map-set loans loan-id (merge loan {
            status: STATUS_REPAID,
            repaid-at: (some stacks-block-height)
        }))
        
        (ok true)
    )
)

(define-public (claim-defaulted-loan (loan-id uint))
    (let
        (
            (loan (unwrap! (map-get? loans loan-id) ERR_LOAN_NOT_FOUND))
            (lender (unwrap! (get lender loan) ERR_LOAN_NOT_FUNDED))
            (collateral (get collateral loan))
            (due-block (unwrap! (get due-block loan) ERR_LOAN_NOT_FUNDED))
        )
        (asserts! (is-eq tx-sender lender) ERR_NOT_LENDER)
        (asserts! (is-eq (get status loan) STATUS_FUNDED) ERR_LOAN_NOT_ACTIVE)
        (asserts! (> stacks-block-height due-block) ERR_LOAN_NOT_ACTIVE)
        
        (try! (as-contract (stx-transfer? collateral tx-sender lender)))
        
        (map-set loans loan-id (merge loan {
            status: STATUS_DEFAULTED
        }))
        
        (ok true)
    )
)

(define-public (cancel-loan-request (loan-id uint))
    (let
        (
            (loan (unwrap! (map-get? loans loan-id) ERR_LOAN_NOT_FOUND))
            (borrower (get borrower loan))
            (collateral (get collateral loan))
        )
        (asserts! (is-eq tx-sender borrower) ERR_NOT_BORROWER)
        (asserts! (is-eq (get status loan) STATUS_PENDING) ERR_LOAN_NOT_ACTIVE)
        (asserts! (is-none (get lender loan)) ERR_LOAN_ALREADY_FUNDED)
        
        (try! (as-contract (stx-transfer? collateral tx-sender borrower)))
        
        (map-delete loans loan-id)
        
        (ok true)
    )
)

(define-public (update-platform-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= new-fee u1000) ERR_INVALID_AMOUNT) ;; Max 10%
        (var-set platform-fee-percentage new-fee)
        (ok true)
    )
)