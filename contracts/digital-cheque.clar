;; Digital Cheque System
;; A blockchain-based cheque replacement system with escrow-backed payments
;; Eliminates bounced payments by locking funds until deposit or expiration

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-deposited (err u103))
(define-constant err-already-cancelled (err u104))
(define-constant err-expired (err u105))
(define-constant err-not-expired (err u106))
(define-constant err-invalid-amount (err u107))
(define-constant err-invalid-expiration (err u108))
(define-constant err-transfer-failed (err u109))
(define-constant err-insufficient-balance (err u110))
(define-constant err-invalid-recipient (err u111))

(define-constant min-cheque-amount u1000000) ;; 1 STX minimum

;; Data Variables
(define-data-var cheque-nonce uint u0)
(define-data-var total-cheques-issued uint u0)
(define-data-var total-amount-escrowed uint u0)
(define-data-var total-amount-deposited uint u0)

;; Data Maps
(define-map cheques
  { cheque-id: uint }
  {
    issuer: principal,
    recipient: principal,
    amount: uint,
    memo: (string-ascii 256),
    issued-at-block: uint,
    expiration-block: uint,
    deposited: bool,
    deposited-at-block: (optional uint),
    cancelled: bool,
    cancelled-at-block: (optional uint)
  }
)

(define-map user-issued-cheques
  { user: principal }
  { 
    total-issued: uint,
    total-amount: uint,
    active-count: uint
  }
)

(define-map user-received-cheques
  { user: principal }
  { 
    total-received: uint,
    total-amount: uint
  }
)

(define-map user-escrow-balance
  { user: principal }
  { balance: uint }
)

;; Private Functions

(define-private (update-issuer-stats (issuer principal) (amount uint) (is-new bool))
  (let
    (
      (current-stats (default-to 
        { total-issued: u0, total-amount: u0, active-count: u0 }
        (map-get? user-issued-cheques { user: issuer })))
    )
    (map-set user-issued-cheques
      { user: issuer }
      {
        total-issued: (if is-new (+ (get total-issued current-stats) u1) (get total-issued current-stats)),
        total-amount: (+ (get total-amount current-stats) amount),
        active-count: (if is-new (+ (get active-count current-stats) u1) (get active-count current-stats))
      }
    )
  )
)

(define-private (decrease-active-cheques (issuer principal))
  (let
    (
      (current-stats (default-to 
        { total-issued: u0, total-amount: u0, active-count: u0 }
        (map-get? user-issued-cheques { user: issuer })))
    )
    (map-set user-issued-cheques
      { user: issuer }
      {
        total-issued: (get total-issued current-stats),
        total-amount: (get total-amount current-stats),
        active-count: (if (> (get active-count current-stats) u0) 
                         (- (get active-count current-stats) u1) 
                         u0)
      }
    )
  )
)

(define-private (update-recipient-stats (recipient principal) (amount uint))
  (let
    (
      (current-stats (default-to 
        { total-received: u0, total-amount: u0 }
        (map-get? user-received-cheques { user: recipient })))
    )
    (map-set user-received-cheques
      { user: recipient }
      {
        total-received: (+ (get total-received current-stats) u1),
        total-amount: (+ (get total-amount current-stats) amount)
      }
    )
  )
)

(define-private (update-escrow-balance (user principal) (amount uint) (is-add bool))
  (let
    (
      (current-balance (default-to 
        { balance: u0 }
        (map-get? user-escrow-balance { user: user })))
    )
    (map-set user-escrow-balance
      { user: user }
      {
        balance: (if is-add 
                    (+ (get balance current-balance) amount)
                    (if (>= (get balance current-balance) amount)
                        (- (get balance current-balance) amount)
                        u0))
      }
    )
  )
)

;; Public Functions

(define-public (issue-cheque (recipient principal) (amount uint) (expiration-block uint) (memo (string-ascii 256)))
  (let
    (
      (cheque-id (var-get cheque-nonce))
      (issuer tx-sender)
    )
    ;; Validations
    (asserts! (not (is-eq issuer recipient)) err-invalid-recipient)
    (asserts! (>= amount min-cheque-amount) err-invalid-amount)
    (asserts! (> expiration-block stacks-block-height) err-invalid-expiration)
    
    ;; Transfer funds to contract (escrow)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Create cheque record
    (map-set cheques
      { cheque-id: cheque-id }
      {
        issuer: issuer,
        recipient: recipient,
        amount: amount,
        memo: memo,
        issued-at-block: stacks-block-height,
        expiration-block: expiration-block,
        deposited: false,
        deposited-at-block: none,
        cancelled: false,
        cancelled-at-block: none
      }
    )
    
    ;; Update statistics
    (update-issuer-stats issuer amount true)
    (update-escrow-balance issuer amount true)
    
    ;; Update global counters
    (var-set cheque-nonce (+ cheque-id u1))
    (var-set total-cheques-issued (+ (var-get total-cheques-issued) u1))
    (var-set total-amount-escrowed (+ (var-get total-amount-escrowed) amount))
    
    (ok cheque-id)
  )
)

(define-public (deposit-cheque (cheque-id uint))
  (let
    (
      (cheque (unwrap! (map-get? cheques { cheque-id: cheque-id }) err-not-found))
      (recipient tx-sender)
    )
    ;; Validations
    (asserts! (is-eq recipient (get recipient cheque)) err-unauthorized)
    (asserts! (not (get deposited cheque)) err-already-deposited)
    (asserts! (not (get cancelled cheque)) err-already-cancelled)
    (asserts! (<= stacks-block-height (get expiration-block cheque)) err-expired)
    
    ;; Transfer funds from escrow to recipient
    (try! (as-contract (stx-transfer? (get amount cheque) tx-sender recipient)))
    
    ;; Update cheque record
    (map-set cheques
      { cheque-id: cheque-id }
      (merge cheque {
        deposited: true,
        deposited-at-block: (some stacks-block-height)
      })
    )
    
    ;; Update statistics
    (update-recipient-stats recipient (get amount cheque))
    (decrease-active-cheques (get issuer cheque))
    (update-escrow-balance (get issuer cheque) (get amount cheque) false)
    
    ;; Update global counters
    (var-set total-amount-deposited (+ (var-get total-amount-deposited) (get amount cheque)))
    (var-set total-amount-escrowed (- (var-get total-amount-escrowed) (get amount cheque)))
    
    (ok true)
  )
)

(define-public (cancel-cheque (cheque-id uint))
  (let
    (
      (cheque (unwrap! (map-get? cheques { cheque-id: cheque-id }) err-not-found))
      (issuer tx-sender)
    )
    ;; Validations
    (asserts! (is-eq issuer (get issuer cheque)) err-unauthorized)
    (asserts! (not (get deposited cheque)) err-already-deposited)
    (asserts! (not (get cancelled cheque)) err-already-cancelled)
    
    ;; Refund escrowed funds to issuer
    (try! (as-contract (stx-transfer? (get amount cheque) tx-sender issuer)))
    
    ;; Update cheque record
    (map-set cheques
      { cheque-id: cheque-id }
      (merge cheque {
        cancelled: true,
        cancelled-at-block: (some stacks-block-height)
      })
    )
    
    ;; Update statistics
    (decrease-active-cheques issuer)
    (update-escrow-balance issuer (get amount cheque) false)
    
    ;; Update global counters
    (var-set total-amount-escrowed (- (var-get total-amount-escrowed) (get amount cheque)))
    
    (ok true)
  )
)

(define-public (claim-expired-cheque (cheque-id uint))
  (let
    (
      (cheque (unwrap! (map-get? cheques { cheque-id: cheque-id }) err-not-found))
      (issuer tx-sender)
    )
    ;; Validations
    (asserts! (is-eq issuer (get issuer cheque)) err-unauthorized)
    (asserts! (not (get deposited cheque)) err-already-deposited)
    (asserts! (not (get cancelled cheque)) err-already-cancelled)
    (asserts! (> stacks-block-height (get expiration-block cheque)) err-not-expired)
    
    ;; Refund escrowed funds to issuer
    (try! (as-contract (stx-transfer? (get amount cheque) tx-sender issuer)))
    
    ;; Update cheque record
    (map-set cheques
      { cheque-id: cheque-id }
      (merge cheque {
        cancelled: true,
        cancelled-at-block: (some stacks-block-height)
      })
    )
    
    ;; Update statistics
    (decrease-active-cheques issuer)
    (update-escrow-balance issuer (get amount cheque) false)
    
    ;; Update global counters
    (var-set total-amount-escrowed (- (var-get total-amount-escrowed) (get amount cheque)))
    
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-cheque-details (cheque-id uint))
  (ok (unwrap! (map-get? cheques { cheque-id: cheque-id }) err-not-found))
)

(define-read-only (get-user-issued-stats (user principal))
  (ok (default-to 
    { total-issued: u0, total-amount: u0, active-count: u0 }
    (map-get? user-issued-cheques { user: user })))
)

(define-read-only (get-user-received-stats (user principal))
  (ok (default-to 
    { total-received: u0, total-amount: u0 }
    (map-get? user-received-cheques { user: user })))
)

(define-read-only (get-user-escrow-balance (user principal))
  (ok (get balance (default-to 
    { balance: u0 }
    (map-get? user-escrow-balance { user: user }))))
)

(define-read-only (get-cheque-count)
  (ok (var-get total-cheques-issued))
)

(define-read-only (get-next-cheque-id)
  (ok (var-get cheque-nonce))
)

(define-read-only (get-total-escrowed)
  (ok (var-get total-amount-escrowed))
)

(define-read-only (get-total-deposited)
  (ok (var-get total-amount-deposited))
)

(define-read-only (is-cheque-valid (cheque-id uint))
  (match (map-get? cheques { cheque-id: cheque-id })
    cheque (ok (and 
      (not (get deposited cheque))
      (not (get cancelled cheque))
      (<= stacks-block-height (get expiration-block cheque))))
    (ok false)
  )
)

(define-read-only (is-cheque-expired (cheque-id uint))
  (match (map-get? cheques { cheque-id: cheque-id })
    cheque (ok (> stacks-block-height (get expiration-block cheque)))
    err-not-found
  )
)

(define-read-only (get-cheque-status (cheque-id uint))
  (match (map-get? cheques { cheque-id: cheque-id })
    cheque (ok {
      is-deposited: (get deposited cheque),
      is-cancelled: (get cancelled cheque),
      is-expired: (> stacks-block-height (get expiration-block cheque)),
      is-valid: (and 
        (not (get deposited cheque))
        (not (get cancelled cheque))
        (<= stacks-block-height (get expiration-block cheque)))
    })
    err-not-found
  )
)

(define-read-only (get-contract-stats)
  (ok {
    total-cheques: (var-get total-cheques-issued),
    total-escrowed: (var-get total-amount-escrowed),
    total-deposited: (var-get total-amount-deposited),
    next-cheque-id: (var-get cheque-nonce)
  })
)

(define-read-only (can-deposit-cheque (cheque-id uint) (caller principal))
  (match (map-get? cheques { cheque-id: cheque-id })
    cheque (ok (and
      (is-eq caller (get recipient cheque))
      (not (get deposited cheque))
      (not (get cancelled cheque))
      (<= stacks-block-height (get expiration-block cheque))))
    (ok false)
  )
)

(define-read-only (can-cancel-cheque (cheque-id uint) (caller principal))
  (match (map-get? cheques { cheque-id: cheque-id })
    cheque (ok (and
      (is-eq caller (get issuer cheque))
      (not (get deposited cheque))
      (not (get cancelled cheque))))
    (ok false)
  )
)

(define-read-only (get-min-cheque-amount)
  (ok min-cheque-amount)
)

;; title: digital-cheque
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

