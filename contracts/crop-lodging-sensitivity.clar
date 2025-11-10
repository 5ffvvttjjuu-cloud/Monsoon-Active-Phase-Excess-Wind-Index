;; Crop Lodging Sensitivity Contract
;; Manages crop vulnerability profiles based on growth stages (phenology) and creates weighted sensitivity curves

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-invalid-crop (err u201))
(define-constant err-crop-not-found (err u202))
(define-constant err-invalid-stage (err u203))
(define-constant err-crop-type-not-found (err u204))
(define-constant err-unauthorized (err u205))

;; Growth Stage Constants
(define-constant stage-germination u1)
(define-constant stage-vegetative u2)
(define-constant stage-elongation u3)
(define-constant stage-reproductive u4)
(define-constant stage-grain-filling u5)
(define-constant stage-ripening u6)
(define-constant stage-maturity u7)

;; Data Variables
(define-data-var next-crop-id uint u1)
(define-data-var next-crop-type-id uint u1)
(define-data-var total-registered-crops uint u0)

;; Data Maps

;; Crop Type Definitions
(define-map crop-types
  { crop-type-id: uint }
  {
    crop-name: (string-ascii 30),
    typical-growth-duration: uint,  ;; Days from planting to maturity
    base-vulnerability: uint,       ;; Base lodging vulnerability (0-100)
    height-factor: uint,            ;; Crop height influence (0-100)
    created-by: principal
  }
)

;; Stage Vulnerability Profiles for each crop type
(define-map stage-vulnerabilities
  { crop-type-id: uint, stage: uint }
  {
    stage-name: (string-ascii 30),
    wind-threshold: uint,           ;; Wind speed threshold in m/s * 10
    vulnerability-score: uint,      ;; Vulnerability score (0-100)
    duration-days: uint,            ;; Typical stage duration
    critical: bool                  ;; Is this a critical stage?
  }
)

;; Registered Crop Instances
(define-map registered-crops
  { crop-id: uint }
  {
    crop-type-id: uint,
    owner: principal,
    grid-cell: uint,
    planting-date: uint,
    expected-maturity: uint,
    current-stage: uint,
    active: bool,
    last-updated: uint
  }
)

;; Crop Location Index (for querying by grid cell)
(define-map grid-crop-index
  { grid-cell: uint, crop-id: uint }
  { exists: bool }
)

;; Read-only Functions

(define-read-only (get-crop-type (crop-type-id uint))
  (map-get? crop-types { crop-type-id: crop-type-id })
)

(define-read-only (get-stage-vulnerability (crop-type-id uint) (stage uint))
  (map-get? stage-vulnerabilities { crop-type-id: crop-type-id, stage: stage })
)

(define-read-only (get-crop (crop-id uint))
  (map-get? registered-crops { crop-id: crop-id })
)

(define-read-only (get-vulnerability-threshold (crop-id uint))
  (let
    (
      (crop (unwrap! (get-crop crop-id) err-crop-not-found))
      (stage-vuln (unwrap! 
        (get-stage-vulnerability (get crop-type-id crop) (get current-stage crop))
        err-invalid-stage))
    )
    (ok (get wind-threshold stage-vuln))
  )
)

(define-read-only (calculate-current-stage (crop-id uint) (current-timestamp uint))
  (let
    (
      (crop (unwrap! (get-crop crop-id) err-crop-not-found))
      (crop-type (unwrap! (get-crop-type (get crop-type-id crop)) err-crop-type-not-found))
      (days-since-planting (/ (- current-timestamp (get planting-date crop)) u86400))
      (growth-duration (get typical-growth-duration crop-type))
      (stage-progress (/ (* days-since-planting u7) growth-duration))
    )
    (ok (if (<= stage-progress u0) u1
        (if (<= stage-progress u1) u1
        (if (<= stage-progress u2) u2
        (if (<= stage-progress u3) u3
        (if (<= stage-progress u4) u4
        (if (<= stage-progress u5) u5
        (if (<= stage-progress u6) u6
        u7))))))))
  )
)

(define-read-only (get-crop-risk-score (crop-id uint))
  (let
    (
      (crop (unwrap! (get-crop crop-id) err-crop-not-found))
      (crop-type (unwrap! (get-crop-type (get crop-type-id crop)) err-crop-type-not-found))
      (stage-vuln (unwrap! 
        (get-stage-vulnerability (get crop-type-id crop) (get current-stage crop))
        err-invalid-stage))
      (base-vuln (get base-vulnerability crop-type))
      (stage-score (get vulnerability-score stage-vuln))
    )
    (ok (/ (+ base-vuln stage-score) u2))
  )
)

(define-read-only (get-total-registered-crops)
  (var-get total-registered-crops)
)

;; Public Functions

;; Register a new crop type
(define-public (register-crop-type
  (crop-name (string-ascii 30))
  (growth-duration uint)
  (base-vulnerability uint)
  (height-factor uint))
  (let
    (
      (crop-type-id (var-get next-crop-type-id))
    )
    (asserts! (> (len crop-name) u0) err-invalid-crop)
    (asserts! (and (> growth-duration u0) (<= growth-duration u365)) err-invalid-crop)
    (asserts! (<= base-vulnerability u100) err-invalid-crop)
    (asserts! (<= height-factor u100) err-invalid-crop)
    
    (map-set crop-types
      { crop-type-id: crop-type-id }
      {
        crop-name: crop-name,
        typical-growth-duration: growth-duration,
        base-vulnerability: base-vulnerability,
        height-factor: height-factor,
        created-by: tx-sender
      }
    )
    (var-set next-crop-type-id (+ crop-type-id u1))
    (ok crop-type-id)
  )
)

;; Define stage vulnerability for a crop type
(define-public (set-stage-vulnerability
  (crop-type-id uint)
  (stage uint)
  (stage-name (string-ascii 30))
  (wind-threshold uint)
  (vulnerability-score uint)
  (duration-days uint)
  (critical bool))
  (let
    (
      (crop-type (unwrap! (get-crop-type crop-type-id) err-crop-type-not-found))
    )
    (asserts! (is-eq tx-sender (get created-by crop-type)) err-unauthorized)
    (asserts! (and (>= stage u1) (<= stage u7)) err-invalid-stage)
    (asserts! (<= vulnerability-score u100) err-invalid-crop)
    (asserts! (> wind-threshold u0) err-invalid-crop)
    
    (map-set stage-vulnerabilities
      { crop-type-id: crop-type-id, stage: stage }
      {
        stage-name: stage-name,
        wind-threshold: wind-threshold,
        vulnerability-score: vulnerability-score,
        duration-days: duration-days,
        critical: critical
      }
    )
    (ok true)
  )
)

;; Register a crop instance
(define-public (register-crop
  (crop-type-id uint)
  (grid-cell uint)
  (planting-date uint))
  (let
    (
      (crop-id (var-get next-crop-id))
      (crop-type (unwrap! (get-crop-type crop-type-id) err-crop-type-not-found))
      (expected-maturity (+ planting-date (* (get typical-growth-duration crop-type) u86400)))
    )
    (map-set registered-crops
      { crop-id: crop-id }
      {
        crop-type-id: crop-type-id,
        owner: tx-sender,
        grid-cell: grid-cell,
        planting-date: planting-date,
        expected-maturity: expected-maturity,
        current-stage: stage-germination,
        active: true,
        last-updated: stacks-block-height
      }
    )
    
    (map-set grid-crop-index
      { grid-cell: grid-cell, crop-id: crop-id }
      { exists: true }
    )
    
    (var-set next-crop-id (+ crop-id u1))
    (var-set total-registered-crops (+ (var-get total-registered-crops) u1))
    (ok crop-id)
  )
)

;; Update crop growth stage
(define-public (update-crop-stage (crop-id uint) (new-stage uint))
  (let
    (
      (crop (unwrap! (get-crop crop-id) err-crop-not-found))
    )
    (asserts! (is-eq tx-sender (get owner crop)) err-unauthorized)
    (asserts! (and (>= new-stage u1) (<= new-stage u7)) err-invalid-stage)
    (asserts! (get active crop) err-invalid-crop)
    
    (map-set registered-crops
      { crop-id: crop-id }
      (merge crop { current-stage: new-stage, last-updated: stacks-block-height })
    )
    (ok true)
  )
)

;; Mark crop as harvested/inactive
(define-public (deactivate-crop (crop-id uint))
  (let
    (
      (crop (unwrap! (get-crop crop-id) err-crop-not-found))
    )
    (asserts! (is-eq tx-sender (get owner crop)) err-unauthorized)
    (map-set registered-crops
      { crop-id: crop-id }
      (merge crop { active: false, last-updated: stacks-block-height })
    )
    (ok true)
  )
)

;; title: crop-lodging-sensitivity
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

