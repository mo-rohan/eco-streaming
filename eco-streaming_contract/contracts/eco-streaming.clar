;; title: eco-streaming
;; version: 1.0.0
;; summary: Real-time streaming payments based on continuous carbon offset generation
;; description: This contract enables streaming payments to carbon offset generators
;; based on their verified offset production over time.

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-insufficient-balance (err u104))
(define-constant err-stream-not-active (err u105))
(define-constant err-stream-already-exists (err u106))
(define-constant err-invalid-rate (err u107))
(define-constant err-already-verified (err u108))

;; data vars
;;
(define-data-var stream-counter uint u0)

;; data maps
;;

;; Stream data: tracks payment streams between payers and offset generators
(define-map streams
    { stream-id: uint }
    {
        payer: principal,
        recipient: principal,
        rate-per-block: uint,
        start-block: uint,
        last-claim-block: uint,
        total-deposited: uint,
        total-claimed: uint,
        carbon-offsets-kg: uint,
        is-active: bool
    }
)

;; Verifier status: authorized verifiers who can confirm carbon offset generation
(define-map verifiers
    { verifier: principal }
    { is-authorized: bool }
)

;; Carbon offset records: tracks verified carbon offsets per stream
(define-map offset-records
    { stream-id: uint, block-height: uint }
    {
        offsets-kg: uint,
        verified-by: principal,
        timestamp: uint
    }
)

;; User stream index: maps users to their stream IDs for easy lookup
(define-map user-streams
    { user: principal, index: uint }
    { stream-id: uint }
)

(define-map user-stream-count
    { user: principal }
    { count: uint }
)

;; public functions
;;

;; Add or remove authorized verifiers (owner only)
(define-public (set-verifier (verifier principal) (authorized bool))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set verifiers { verifier: verifier } { is-authorized: authorized }))
    )
)

;; Create a new streaming payment
(define-public (create-stream (recipient principal) (rate-per-block uint) (initial-deposit uint))
    (let
        (
            (stream-id (+ (var-get stream-counter) u1))
            (user-count (default-to u0 (get count (map-get? user-stream-count { user: tx-sender }))))
        )
        (asserts! (> rate-per-block u0) err-invalid-rate)
        (asserts! (> initial-deposit u0) err-invalid-amount)

        ;; Transfer initial deposit from payer to contract
        (try! (stx-transfer? initial-deposit tx-sender (as-contract tx-sender)))

        ;; Create stream record
        (map-set streams
            { stream-id: stream-id }
            {
                payer: tx-sender,
                recipient: recipient,
                rate-per-block: rate-per-block,
                start-block: stacks-block-height,
                last-claim-block: stacks-block-height,
                total-deposited: initial-deposit,
                total-claimed: u0,
                carbon-offsets-kg: u0,
                is-active: true
            }
        )

        ;; Update user stream mappings
        (map-set user-streams
            { user: tx-sender, index: user-count }
            { stream-id: stream-id }
        )
        (map-set user-stream-count
            { user: tx-sender }
            { count: (+ user-count u1) }
        )

        ;; Increment stream counter
        (var-set stream-counter stream-id)
        (ok stream-id)
    )
)

;; Add more funds to an existing stream
(define-public (deposit-to-stream (stream-id uint) (amount uint))
    (let
        (
            (stream (unwrap! (map-get? streams { stream-id: stream-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get payer stream)) err-unauthorized)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (get is-active stream) err-stream-not-active)

        ;; Transfer funds to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Update stream
        (ok (map-set streams
            { stream-id: stream-id }
            (merge stream { total-deposited: (+ (get total-deposited stream) amount) })
        ))
    )
)

;; Claim accumulated streaming payments
(define-public (claim-stream (stream-id uint))
    (let
        (
            (stream (unwrap! (map-get? streams { stream-id: stream-id }) err-not-found))
            (blocks-elapsed (- stacks-block-height (get last-claim-block stream)))
            (amount-due (* blocks-elapsed (get rate-per-block stream)))
            (available-balance (- (get total-deposited stream) (get total-claimed stream)))
            (actual-claim (if (> amount-due available-balance) available-balance amount-due))
        )
        (asserts! (is-eq tx-sender (get recipient stream)) err-unauthorized)
        (asserts! (get is-active stream) err-stream-not-active)
        (asserts! (> actual-claim u0) err-insufficient-balance)

        ;; Transfer funds to recipient
        (try! (as-contract (stx-transfer? actual-claim tx-sender (get recipient stream))))

        ;; Update stream
        (ok (map-set streams
            { stream-id: stream-id }
            (merge stream {
                last-claim-block: stacks-block-height,
                total-claimed: (+ (get total-claimed stream) actual-claim)
            })
        ))
    )
)

;; Record verified carbon offsets (verifier only)
(define-public (record-carbon-offset (stream-id uint) (offsets-kg uint))
    (let
        (
            (stream (unwrap! (map-get? streams { stream-id: stream-id }) err-not-found))
            (verifier-data (unwrap! (map-get? verifiers { verifier: tx-sender }) err-unauthorized))
        )
        (asserts! (get is-authorized verifier-data) err-unauthorized)
        (asserts! (get is-active stream) err-stream-not-active)
        (asserts! (> offsets-kg u0) err-invalid-amount)

        ;; Record the offset
        (map-set offset-records
            { stream-id: stream-id, block-height: stacks-block-height }
            {
                offsets-kg: offsets-kg,
                verified-by: tx-sender,
                timestamp: stacks-block-height
            }
        )

        ;; Update stream's total offsets
        (ok (map-set streams
            { stream-id: stream-id }
            (merge stream { carbon-offsets-kg: (+ (get carbon-offsets-kg stream) offsets-kg) })
        ))
    )
)

;; Cancel/pause a stream (payer only)
(define-public (pause-stream (stream-id uint))
    (let
        (
            (stream (unwrap! (map-get? streams { stream-id: stream-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get payer stream)) err-unauthorized)
        (asserts! (get is-active stream) err-stream-not-active)

        (ok (map-set streams
            { stream-id: stream-id }
            (merge stream { is-active: false })
        ))
    )
)

;; Reactivate a paused stream (payer only)
(define-public (resume-stream (stream-id uint))
    (let
        (
            (stream (unwrap! (map-get? streams { stream-id: stream-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get payer stream)) err-unauthorized)
        (asserts! (not (get is-active stream)) err-stream-already-exists)

        (ok (map-set streams
            { stream-id: stream-id }
            (merge stream {
                is-active: true,
                last-claim-block: stacks-block-height
            })
        ))
    )
)

;; read only functions
;;

;; Get stream details
(define-read-only (get-stream (stream-id uint))
    (ok (map-get? streams { stream-id: stream-id }))
)

;; Calculate claimable amount for a stream
(define-read-only (get-claimable-amount (stream-id uint))
    (match (map-get? streams { stream-id: stream-id })
        stream
            (let
                (
                    (blocks-elapsed (- stacks-block-height (get last-claim-block stream)))
                    (amount-due (* blocks-elapsed (get rate-per-block stream)))
                    (available-balance (- (get total-deposited stream) (get total-claimed stream)))
                )
                (ok (if (> amount-due available-balance) available-balance amount-due))
            )
        err-not-found
    )
)

;; Check if an address is an authorized verifier
(define-read-only (is-verifier (verifier principal))
    (default-to false (get is-authorized (map-get? verifiers { verifier: verifier })))
)

;; Get carbon offset record for a specific stream and block
(define-read-only (get-offset-record (stream-id uint) (block-height-param uint))
    (ok (map-get? offset-records { stream-id: stream-id, block-height: block-height-param }))
)

;; Get total number of streams
(define-read-only (get-stream-count)
    (ok (var-get stream-counter))
)

;; Get stream ID for a user by index
(define-read-only (get-user-stream (user principal) (index uint))
    (ok (map-get? user-streams { user: user, index: index }))
)

;; Get total stream count for a user
(define-read-only (get-user-stream-count (user principal))
    (ok (default-to u0 (get count (map-get? user-stream-count { user: user }))))
)

;; private functions
;;
