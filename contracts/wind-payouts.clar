;; Wind Payouts Contract
;; Executes parametric insurance policies by comparing wind oracle data against crop sensitivity thresholds and triggering payouts

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-policy-not-found (err u301))
(define-constant err-insufficient-funds (err u302))
(define-constant err-policy-inactive (err u303))
(define-constant err-already-claimed (err u304))
(define-constant err-threshold-not-met (err u305))
(define-constant err-invalid-policy (err u306))
(define-constant err-unauthorized (err u307))

;; Policy Status Constants
(define-constant status-active u1)
(define-constant status-claimed u2)
(define-constant status-expired u3)
(define-constant status-cancelled u4)

;; Data Variables
(define-data-var next-policy-id uint u1)
(define-data-var total-policies uint u0)
(define-data-var total-payouts uint u0)
(define-data-var total-premiums-collected uint u0)
(define-data-var contract-balance uint u0)

;; Data Maps

;; Insurance Policies
(define-map policies
  { policy-id: uint }
  {
    crop-id: uint,
    beneficiary: principal,
    coverage-amount: uint,
    premium-paid: uint,
    wind-threshold: uint,       ;; Wind speed trigger in m/s * 10
    grid-cell: uint,
    start-block: uint,
    end-block: uint,
    status: uint,
    created-at: uint
  }
)

;; Payout Claims
(define-map payout-claims
  { policy-id: uint }
  {
    claim-amount: uint,
    trigger-wind-speed: uint,
    claim-timestamp: uint,
    claim-block: uint,
    claimed-by: principal
  }
)

;; Policy Index by Crop
(define-map crop-policy-index
  { crop-id: uint }
  { policy-id: uint }
)

;; Wind Event Triggers (tracks which policies were triggered by which events)
(define-map wind-event-triggers
  { policy-id: uint, event-timestamp: uint }
  { triggered: bool, wind-speed: uint }
)

;; Premium Pool Tracking
(define-map premium-pools
  { grid-cell: uint }
  {
    total-premiums: uint,
    total-coverage: uint,
    active-policies: uint
  }
)

;; Read-only Functions

(define-read-only (get-policy (policy-id uint))
  (map-get? policies { policy-id: policy-id })
)

(define-read-only (get-payout-claim (policy-id uint))
  (map-get? payout-claims { policy-id: policy-id })
)

(define-read-only (get-policy-by-crop (crop-id uint))
  (match (map-get? crop-policy-index { crop-id: crop-id })
    policy-index (get-policy (get policy-id policy-index))
    none
  )
)

(define-read-only (get-premium-pool (grid-cell uint))
  (default-to
    { total-premiums: u0, total-coverage: u0, active-policies: u0 }
    (map-get? premium-pools { grid-cell: grid-cell })
  )
)

(define-read-only (get-contract-stats)
  {
    total-policies: (var-get total-policies),
    total-payouts: (var-get total-payouts),
    total-premiums: (var-get total-premiums-collected),
    contract-balance: (var-get contract-balance)
  }
)

(define-read-only (calculate-premium (coverage-amount uint) (risk-score uint))
  ;; Simple premium calculation: coverage * (risk-score / 100) * 0.1
  (ok (/ (* coverage-amount risk-score) u1000))
)

;; Public Functions

;; Create a new insurance policy
(define-public (create-policy
  (crop-id uint)
  (coverage-amount uint)
  (wind-threshold uint)
  (grid-cell uint)
  (duration-blocks uint)
  (premium uint))
  (let
    (
      (policy-id (var-get next-policy-id))
      (current-pool (get-premium-pool grid-cell))
    )
    (asserts! (> coverage-amount u0) err-invalid-policy)
    (asserts! (> wind-threshold u0) err-invalid-policy)
    (asserts! (> duration-blocks u0) err-invalid-policy)
    (asserts! (>= premium u0) err-invalid-policy)
    
    ;; Create policy
    (map-set policies
      { policy-id: policy-id }
      {
        crop-id: crop-id,
        beneficiary: tx-sender,
        coverage-amount: coverage-amount,
        premium-paid: premium,
        wind-threshold: wind-threshold,
        grid-cell: grid-cell,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height duration-blocks),
        status: status-active,
        created-at: stacks-block-height
      }
    )
    
    ;; Index policy by crop
    (map-set crop-policy-index
      { crop-id: crop-id }
      { policy-id: policy-id }
    )
    
    ;; Update premium pool
    (map-set premium-pools
      { grid-cell: grid-cell }
      {
        total-premiums: (+ (get total-premiums current-pool) premium),
        total-coverage: (+ (get total-coverage current-pool) coverage-amount),
        active-policies: (+ (get active-policies current-pool) u1)
      }
    )
    
    (var-set next-policy-id (+ policy-id u1))
    (var-set total-policies (+ (var-get total-policies) u1))
    (var-set total-premiums-collected (+ (var-get total-premiums-collected) premium))
    (var-set contract-balance (+ (var-get contract-balance) premium))
    
    (ok policy-id)
  )
)

;; Evaluate and trigger payout based on wind conditions
(define-public (evaluate-payout
  (policy-id uint)
  (measured-wind-speed uint)
  (event-timestamp uint))
  (let
    (
      (policy (unwrap! (get-policy policy-id) err-policy-not-found))
      (current-balance (var-get contract-balance))
    )
    ;; Verify policy is active
    (asserts! (is-eq (get status policy) status-active) err-policy-inactive)
    
    ;; Verify policy is within coverage period
    (asserts! (and 
      (>= stacks-block-height (get start-block policy))
      (<= stacks-block-height (get end-block policy))
    ) err-policy-inactive)
    
    ;; Verify wind threshold exceeded
    (asserts! (>= measured-wind-speed (get wind-threshold policy)) err-threshold-not-met)
    
    ;; Verify sufficient funds
    (asserts! (>= current-balance (get coverage-amount policy)) err-insufficient-funds)
    
    ;; Record payout claim
    (map-set payout-claims
      { policy-id: policy-id }
      {
        claim-amount: (get coverage-amount policy),
        trigger-wind-speed: measured-wind-speed,
        claim-timestamp: event-timestamp,
        claim-block: stacks-block-height,
        claimed-by: (get beneficiary policy)
      }
    )
    
    ;; Update policy status
    (map-set policies
      { policy-id: policy-id }
      (merge policy { status: status-claimed })
    )
    
    ;; Record wind event trigger
    (map-set wind-event-triggers
      { policy-id: policy-id, event-timestamp: event-timestamp }
      { triggered: true, wind-speed: measured-wind-speed }
    )
    
    ;; Update statistics
    (var-set total-payouts (+ (var-get total-payouts) (get coverage-amount policy)))
    (var-set contract-balance (- current-balance (get coverage-amount policy)))
    
    (ok (get coverage-amount policy))
  )
)

;; Cancel a policy before it expires
(define-public (cancel-policy (policy-id uint))
  (let
    (
      (policy (unwrap! (get-policy policy-id) err-policy-not-found))
    )
    (asserts! (is-eq tx-sender (get beneficiary policy)) err-unauthorized)
    (asserts! (is-eq (get status policy) status-active) err-policy-inactive)
    
    (map-set policies
      { policy-id: policy-id }
      (merge policy { status: status-cancelled })
    )
    (ok true)
  )
)

;; Expire a policy that has passed its end block
(define-public (expire-policy (policy-id uint))
  (let
    (
      (policy (unwrap! (get-policy policy-id) err-policy-not-found))
    )
    (asserts! (> stacks-block-height (get end-block policy)) err-policy-inactive)
    (asserts! (is-eq (get status policy) status-active) err-policy-inactive)
    
    (map-set policies
      { policy-id: policy-id }
      (merge policy { status: status-expired })
    )
    (ok true)
  )
)

;; Fund the contract (for testing and pool management)
(define-public (fund-contract (amount uint))
  (begin
    (var-set contract-balance (+ (var-get contract-balance) amount))
    (ok true)
  )
)

;; title: wind-payouts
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

