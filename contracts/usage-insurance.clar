;; Crypto-Based Car Insurance with Usage-Based Pricing
;; A blockchain platform for vehicle insurance with pricing based on mileage and driving safety

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-inactive-policy (err u104))
(define-constant err-insufficient-balance (err u105))
(define-constant err-invalid-amount (err u106))
(define-constant err-policy-active (err u107))
(define-constant err-claim-not-pending (err u108))
(define-constant err-invalid-status (err u109))
(define-constant err-transfer-failed (err u110))

;; Data Variables
(define-data-var policy-counter uint u0)
(define-data-var usage-counter uint u0)
(define-data-var claim-counter uint u0)
(define-data-var base-rate-per-mile uint u100) ;; Base cost per mile in micro-STX

;; Data Maps
(define-map policies
  { policy-id: uint }
  {
    owner: principal,
    vehicle-id: (string-ascii 50),
    vehicle-type: (string-ascii 30),
    is-active: bool,
    balance: uint,
    total-miles: uint,
    incident-count: uint,
    safety-multiplier: uint, ;; Stored as percentage (50 = 0.5x, 100 = 1.0x, 200 = 2.0x)
    created-at: uint,
    activated-at: uint
  }
)

(define-map owner-policy-lookup
  { owner: principal }
  { policy-id: uint }
)

(define-map usage-records
  { usage-id: uint }
  {
    policy-id: uint,
    miles-driven: uint,
    cost-charged: uint,
    timestamp: uint,
    location-start: (string-ascii 50),
    location-end: (string-ascii 50)
  }
)

(define-map claims
  { claim-id: uint }
  {
    policy-id: uint,
    claimant: principal,
    amount-requested: uint,
    amount-approved: uint,
    description: (string-ascii 200),
    status: (string-ascii 20), ;; pending, approved, rejected, paid
    submitted-at: uint,
    processed-at: uint
  }
)

;; Private Functions

(define-private (calculate-safety-multiplier (incidents uint))
  (if (<= incidents u0)
    u50  ;; 0.5x for perfect record
    (if (<= incidents u2)
      u75  ;; 0.75x for good record
      (if (<= incidents u4)
        u100  ;; 1.0x for average
        (if (<= incidents u6)
          u150  ;; 1.5x for poor record
          u200  ;; 2.0x for high risk
        )
      )
    )
  )
)

(define-private (calculate-trip-cost-internal (miles uint) (multiplier uint) (base-rate uint))
  (/ (* (* miles base-rate) multiplier) u100)
)

;; Public Functions

(define-public (create-policy (vehicle-id (string-ascii 50)) (vehicle-type (string-ascii 30)) (initial-balance uint))
  (let
    (
      (policy-id (+ (var-get policy-counter) u1))
      (sender tx-sender)
    )
    (asserts! (> initial-balance u0) err-invalid-amount)
    (asserts! (is-none (map-get? owner-policy-lookup { owner: sender })) err-already-exists)
    
    (try! (stx-transfer? initial-balance sender (as-contract tx-sender)))
    
    (map-set policies
      { policy-id: policy-id }
      {
        owner: sender,
        vehicle-id: vehicle-id,
        vehicle-type: vehicle-type,
        is-active: false,
        balance: initial-balance,
        total-miles: u0,
        incident-count: u0,
        safety-multiplier: u100,
        created-at: burn-block-height,
        activated-at: u0
      }
    )
    
    (map-set owner-policy-lookup { owner: sender } { policy-id: policy-id })
    (var-set policy-counter policy-id)
    (ok policy-id)
  )
)

(define-public (activate-policy (policy-id uint))
  (let
    (
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get is-active policy) false) err-policy-active)
    
    (map-set policies
      { policy-id: policy-id }
      (merge policy { is-active: true, activated-at: burn-block-height })
    )
    (ok true)
  )
)

(define-public (record-trip (policy-id uint) (miles uint) (location-start (string-ascii 50)) (location-end (string-ascii 50)))
  (let
    (
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
      (sender tx-sender)
      (base-rate (var-get base-rate-per-mile))
      (multiplier (get safety-multiplier policy))
      (trip-cost (calculate-trip-cost-internal miles multiplier base-rate))
      (usage-id (+ (var-get usage-counter) u1))
    )
    (asserts! (is-eq (get owner policy) sender) err-unauthorized)
    (asserts! (get is-active policy) err-inactive-policy)
    (asserts! (>= (get balance policy) trip-cost) err-insufficient-balance)
    (asserts! (> miles u0) err-invalid-amount)
    
    ;; Record usage
    (map-set usage-records
      { usage-id: usage-id }
      {
        policy-id: policy-id,
        miles-driven: miles,
        cost-charged: trip-cost,
        timestamp: burn-block-height,
        location-start: location-start,
        location-end: location-end
      }
    )
    
    ;; Update policy
    (map-set policies
      { policy-id: policy-id }
      (merge policy {
        balance: (- (get balance policy) trip-cost),
        total-miles: (+ (get total-miles policy) miles)
      })
    )
    
    (var-set usage-counter usage-id)
    (ok usage-id)
  )
)

(define-public (report-incident (policy-id uint) (incident-description (string-ascii 200)))
  (let
    (
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
      (sender tx-sender)
      (new-incident-count (+ (get incident-count policy) u1))
      (new-multiplier (calculate-safety-multiplier new-incident-count))
    )
    (asserts! (is-eq (get owner policy) sender) err-unauthorized)
    (asserts! (get is-active policy) err-inactive-policy)
    
    (map-set policies
      { policy-id: policy-id }
      (merge policy {
        incident-count: new-incident-count,
        safety-multiplier: new-multiplier
      })
    )
    (ok new-multiplier)
  )
)

(define-public (submit-claim (policy-id uint) (amount uint) (description (string-ascii 200)))
  (let
    (
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
      (sender tx-sender)
      (claim-id (+ (var-get claim-counter) u1))
    )
    (asserts! (is-eq (get owner policy) sender) err-unauthorized)
    (asserts! (get is-active policy) err-inactive-policy)
    (asserts! (> amount u0) err-invalid-amount)
    
    (map-set claims
      { claim-id: claim-id }
      {
        policy-id: policy-id,
        claimant: sender,
        amount-requested: amount,
        amount-approved: u0,
        description: description,
        status: "pending",
        submitted-at: burn-block-height,
        processed-at: u0
      }
    )
    
    (var-set claim-counter claim-id)
    (ok claim-id)
  )
)

(define-public (approve-claim (claim-id uint) (approved-amount uint))
  (let
    (
      (claim (unwrap! (map-get? claims { claim-id: claim-id }) err-not-found))
      (policy (unwrap! (map-get? policies { policy-id: (get policy-id claim) }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status claim) "pending") err-claim-not-pending)
    (asserts! (> approved-amount u0) err-invalid-amount)
    (asserts! (<= approved-amount (get amount-requested claim)) err-invalid-amount)
    
    ;; Transfer funds to claimant
    (try! (as-contract (stx-transfer? approved-amount tx-sender (get claimant claim))))
    
    (map-set claims
      { claim-id: claim-id }
      (merge claim {
        amount-approved: approved-amount,
        status: "approved",
        processed-at: burn-block-height
      })
    )
    (ok true)
  )
)

(define-public (reject-claim (claim-id uint) (reason (string-ascii 200)))
  (let
    (
      (claim (unwrap! (map-get? claims { claim-id: claim-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status claim) "pending") err-claim-not-pending)
    
    (map-set claims
      { claim-id: claim-id }
      (merge claim {
        status: "rejected",
        processed-at: burn-block-height
      })
    )
    (ok true)
  )
)

(define-public (add-balance (policy-id uint) (amount uint))
  (let
    (
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
      (sender tx-sender)
    )
    (asserts! (is-eq (get owner policy) sender) err-unauthorized)
    (asserts! (> amount u0) err-invalid-amount)
    
    (try! (stx-transfer? amount sender (as-contract tx-sender)))
    
    (map-set policies
      { policy-id: policy-id }
      (merge policy {
        balance: (+ (get balance policy) amount)
      })
    )
    (ok true)
  )
)

(define-public (deactivate-policy (policy-id uint))
  (let
    (
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
      (sender tx-sender)
      (refund-amount (get balance policy))
    )
    (asserts! (is-eq (get owner policy) sender) err-unauthorized)
    (asserts! (get is-active policy) err-inactive-policy)
    
    ;; Transfer remaining balance back to owner
    (if (> refund-amount u0)
      (try! (as-contract (stx-transfer? refund-amount tx-sender sender)))
      true
    )
    
    (map-set policies
      { policy-id: policy-id }
      (merge policy {
        is-active: false,
        balance: u0
      })
    )
    (ok refund-amount)
  )
)

(define-public (update-base-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-rate u0) err-invalid-amount)
    (var-set base-rate-per-mile new-rate)
    (ok true)
  )
)

(define-public (set-safety-score (policy-id uint) (new-multiplier uint))
  (let
    (
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (and (>= new-multiplier u50) (<= new-multiplier u200)) err-invalid-amount)
    
    (map-set policies
      { policy-id: policy-id }
      (merge policy { safety-multiplier: new-multiplier })
    )
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-policy (policy-id uint))
  (map-get? policies { policy-id: policy-id })
)

(define-read-only (get-policy-by-owner (owner principal))
  (match (map-get? owner-policy-lookup { owner: owner })
    lookup (map-get? policies { policy-id: (get policy-id lookup) })
    none
  )
)

(define-read-only (get-usage-record (usage-id uint))
  (map-get? usage-records { usage-id: usage-id })
)

(define-read-only (get-claim-info (claim-id uint))
  (map-get? claims { claim-id: claim-id })
)

(define-read-only (get-policy-balance (policy-id uint))
  (match (map-get? policies { policy-id: policy-id })
    policy (ok (get balance policy))
    err-not-found
  )
)

(define-read-only (get-usage-total (policy-id uint))
  (match (map-get? policies { policy-id: policy-id })
    policy (ok (get total-miles policy))
    err-not-found
  )
)

(define-read-only (calculate-trip-cost (policy-id uint) (miles uint))
  (match (map-get? policies { policy-id: policy-id })
    policy (ok (calculate-trip-cost-internal 
                 miles 
                 (get safety-multiplier policy) 
                 (var-get base-rate-per-mile)))
    err-not-found
  )
)

(define-read-only (get-base-rate)
  (ok (var-get base-rate-per-mile))
)

(define-read-only (get-policy-count)
  (ok (var-get policy-counter))
)

(define-read-only (get-usage-count)
  (ok (var-get usage-counter))
)

(define-read-only (get-claim-count)
  (ok (var-get claim-counter))
)

(define-read-only (get-contract-balance)
  (ok (stx-get-balance (as-contract tx-sender)))
)

(define-read-only (is-policy-active (policy-id uint))
  (match (map-get? policies { policy-id: policy-id })
    policy (ok (get is-active policy))
    err-not-found
  )
)

(define-read-only (get-incident-count (policy-id uint))
  (match (map-get? policies { policy-id: policy-id })
    policy (ok (get incident-count policy))
    err-not-found
  )
)

(define-read-only (get-safety-multiplier (policy-id uint))
  (match (map-get? policies { policy-id: policy-id })
    policy (ok (get safety-multiplier policy))
    err-not-found
  )
)

;; title: usage-insurance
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

