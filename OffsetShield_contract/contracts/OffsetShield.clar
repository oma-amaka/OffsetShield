;; title: OffsetShield
;; version: 1.0.0
;; summary: On-chain insurance coverage for carbon credit delivery and project performance risks
;; description: This contract provides insurance policies for carbon credit projects,
;; allowing project owners to purchase coverage and make claims in case of delivery
;; or performance failures. Insurers can provide liquidity and earn premiums.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-policy-expired (err u104))
(define-constant err-policy-not-active (err u105))
(define-constant err-claim-already-exists (err u106))
(define-constant err-invalid-amount (err u107))
(define-constant err-policy-already-exists (err u108))
(define-constant err-invalid-status (err u109))

;; Policy status types
(define-constant status-pending u0)
(define-constant status-active u1)
(define-constant status-claimed u2)
(define-constant status-expired u3)
(define-constant status-cancelled u4)

;; Claim status types
(define-constant claim-pending u0)
(define-constant claim-approved u1)
(define-constant claim-rejected u2)

;; Data Variables
(define-data-var next-policy-id uint u1)
(define-data-var next-claim-id uint u1)
(define-data-var total-pool-balance uint u0)
(define-data-var minimum-premium uint u1000000) ;; 1 STX in microSTX
(define-data-var maximum-coverage uint u1000000000000) ;; 1M STX in microSTX

;; Data Maps

;; Insurance policies map
(define-map policies
    { policy-id: uint }
    {
        project-owner: principal,
        project-name: (string-ascii 100),
        coverage-amount: uint,
        premium-paid: uint,
        start-block: uint,
        end-block: uint,
        status: uint,
        carbon-credits: uint
    }
)

;; Claims map
(define-map claims
    { claim-id: uint }
    {
        policy-id: uint,
        claimant: principal,
        claim-amount: uint,
        reason: (string-ascii 500),
        status: uint,
        filed-at-block: uint,
        resolved-at-block: (optional uint)
    }
)

;; Insurer pool contributions
(define-map pool-contributions
    { contributor: principal }
    { amount: uint }
)

;; Policy ownership lookup
(define-map policy-owner-lookup
    { owner: principal, policy-id: uint }
    { exists: bool }
)

;; Public Functions

;; Purchase an insurance policy for a carbon credit project
(define-public (purchase-policy
    (project-name (string-ascii 100))
    (coverage-amount uint)
    (duration-blocks uint)
    (carbon-credits uint))
    (let
        (
            (policy-id (var-get next-policy-id))
            (premium (calculate-premium coverage-amount duration-blocks))
        )
        ;; Validate inputs
        (asserts! (> coverage-amount u0) err-invalid-amount)
        (asserts! (>= coverage-amount (var-get minimum-premium)) err-invalid-amount)
        (asserts! (<= coverage-amount (var-get maximum-coverage)) err-invalid-amount)
        (asserts! (> duration-blocks u0) err-invalid-amount)
        (asserts! (> carbon-credits u0) err-invalid-amount)

        ;; Transfer premium to contract
        (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))

        ;; Add premium to pool
        (var-set total-pool-balance (+ (var-get total-pool-balance) premium))

        ;; Create policy
        (map-set policies
            { policy-id: policy-id }
            {
                project-owner: tx-sender,
                project-name: project-name,
                coverage-amount: coverage-amount,
                premium-paid: premium,
                start-block: stacks-block-height,
                end-block: (+ stacks-block-height duration-blocks),
                status: status-active,
                carbon-credits: carbon-credits
            }
        )

        ;; Set ownership lookup
        (map-set policy-owner-lookup
            { owner: tx-sender, policy-id: policy-id }
            { exists: true }
        )

        ;; Increment policy ID
        (var-set next-policy-id (+ policy-id u1))

        (ok policy-id)
    )
)

;; File a claim against an active policy
(define-public (file-claim
    (policy-id uint)
    (claim-amount uint)
    (reason (string-ascii 500)))
    (let
        (
            (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
            (claim-id (var-get next-claim-id))
        )
        ;; Validate claim
        (asserts! (is-eq (get project-owner policy) tx-sender) err-unauthorized)
        (asserts! (is-eq (get status policy) status-active) err-policy-not-active)
        (asserts! (< stacks-block-height (get end-block policy)) err-policy-expired)
        (asserts! (<= claim-amount (get coverage-amount policy)) err-invalid-amount)
        (asserts! (> claim-amount u0) err-invalid-amount)

        ;; Create claim
        (map-set claims
            { claim-id: claim-id }
            {
                policy-id: policy-id,
                claimant: tx-sender,
                claim-amount: claim-amount,
                reason: reason,
                status: claim-pending,
                filed-at-block: stacks-block-height,
                resolved-at-block: none
            }
        )

        ;; Update policy status
        (map-set policies
            { policy-id: policy-id }
            (merge policy { status: status-claimed })
        )

        ;; Increment claim ID
        (var-set next-claim-id (+ claim-id u1))

        (ok claim-id)
    )
)

;; Approve a claim (owner only)
(define-public (approve-claim (claim-id uint))
    (let
        (
            (claim (unwrap! (map-get? claims { claim-id: claim-id }) err-not-found))
            (policy (unwrap! (map-get? policies { policy-id: (get policy-id claim) }) err-not-found))
        )
        ;; Only contract owner can approve claims
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-eq (get status claim) claim-pending) err-invalid-status)

        ;; Ensure sufficient pool balance
        (asserts! (>= (var-get total-pool-balance) (get claim-amount claim)) err-insufficient-funds)

        ;; Transfer claim amount to claimant
        (try! (as-contract (stx-transfer? (get claim-amount claim) tx-sender (get claimant claim))))

        ;; Update pool balance
        (var-set total-pool-balance (- (var-get total-pool-balance) (get claim-amount claim)))

        ;; Update claim status
        (map-set claims
            { claim-id: claim-id }
            (merge claim {
                status: claim-approved,
                resolved-at-block: (some stacks-block-height)
            })
        )

        (ok true)
    )
)

;; Reject a claim (owner only)
(define-public (reject-claim (claim-id uint))
    (let
        (
            (claim (unwrap! (map-get? claims { claim-id: claim-id }) err-not-found))
            (policy (unwrap! (map-get? policies { policy-id: (get policy-id claim) }) err-not-found))
        )
        ;; Only contract owner can reject claims
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-eq (get status claim) claim-pending) err-invalid-status)

        ;; Update claim status
        (map-set claims
            { claim-id: claim-id }
            (merge claim {
                status: claim-rejected,
                resolved-at-block: (some stacks-block-height)
            })
        )

        ;; Restore policy to active status if claim is rejected
        (map-set policies
            { policy-id: (get policy-id claim) }
            (merge policy { status: status-active })
        )

        (ok true)
    )
)

;; Add funds to the insurance pool
(define-public (contribute-to-pool (amount uint))
    (let
        (
            (current-contribution (default-to { amount: u0 }
                (map-get? pool-contributions { contributor: tx-sender })))
        )
        (asserts! (> amount u0) err-invalid-amount)

        ;; Transfer funds to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Update contributor's balance
        (map-set pool-contributions
            { contributor: tx-sender }
            { amount: (+ (get amount current-contribution) amount) }
        )

        ;; Update total pool balance
        (var-set total-pool-balance (+ (var-get total-pool-balance) amount))

        (ok true)
    )
)

;; Withdraw contributions from the pool (owner only - for now)
(define-public (withdraw-from-pool (amount uint))
    (let
        (
            (contribution (unwrap! (map-get? pool-contributions { contributor: tx-sender }) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (>= (get amount contribution) amount) err-insufficient-funds)
        (asserts! (>= (var-get total-pool-balance) amount) err-insufficient-funds)

        ;; Transfer funds back to contributor
        (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))

        ;; Update contributor's balance
        (map-set pool-contributions
            { contributor: tx-sender }
            { amount: (- (get amount contribution) amount) }
        )

        ;; Update total pool balance
        (var-set total-pool-balance (- (var-get total-pool-balance) amount))

        (ok true)
    )
)

;; Cancel a policy (policy owner only, before it's claimed)
(define-public (cancel-policy (policy-id uint))
    (let
        (
            (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
        )
        (asserts! (is-eq (get project-owner policy) tx-sender) err-unauthorized)
        (asserts! (is-eq (get status policy) status-active) err-policy-not-active)

        ;; Update policy status
        (map-set policies
            { policy-id: policy-id }
            (merge policy { status: status-cancelled })
        )

        (ok true)
    )
)

;; Read-only functions

;; Get policy details
(define-read-only (get-policy (policy-id uint))
    (map-get? policies { policy-id: policy-id })
)

;; Get claim details
(define-read-only (get-claim (claim-id uint))
    (map-get? claims { claim-id: claim-id })
)

;; Get pool contribution for an address
(define-read-only (get-pool-contribution (contributor principal))
    (map-get? pool-contributions { contributor: contributor })
)

;; Get total pool balance
(define-read-only (get-pool-balance)
    (ok (var-get total-pool-balance))
)

;; Get next policy ID
(define-read-only (get-next-policy-id)
    (ok (var-get next-policy-id))
)

;; Get next claim ID
(define-read-only (get-next-claim-id)
    (ok (var-get next-claim-id))
)

;; Check if a policy is active
(define-read-only (is-policy-active (policy-id uint))
    (match (map-get? policies { policy-id: policy-id })
        policy (ok (and
            (is-eq (get status policy) status-active)
            (< stacks-block-height (get end-block policy))
        ))
        (ok false)
    )
)

;; Calculate premium based on coverage amount and duration
(define-read-only (calculate-premium (coverage-amount uint) (duration-blocks uint))
    ;; Simple premium calculation: 5% of coverage + 0.01 STX per block
    (+
        (/ (* coverage-amount u5) u100)
        (* duration-blocks u10000)
    )
)

;; Get contract owner
(define-read-only (get-contract-owner)
    (ok contract-owner)
)

;; Private functions

;; Check if policy exists and belongs to caller
(define-private (verify-policy-ownership (policy-id uint) (caller principal))
    (match (map-get? policies { policy-id: policy-id })
        policy (is-eq (get project-owner policy) caller)
        false
    )
)
