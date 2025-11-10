;; Wind Oracle Contract
;; Records and manages meteorological wind data including 10-meter gusts, squall occurrences, and convective wind proxies

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-station (err u101))
(define-constant err-invalid-data (err u102))
(define-constant err-station-exists (err u103))
(define-constant err-station-not-found (err u104))
(define-constant err-unauthorized (err u105))

;; Data Variables
(define-data-var next-station-id uint u1)
(define-data-var next-measurement-id uint u1)
(define-data-var total-measurements uint u0)

;; Data Maps

;; Weather Station Registry
(define-map weather-stations
  { station-id: uint }
  {
    owner: principal,
    latitude: int,
    longitude: int,
    elevation: uint,
    station-name: (string-ascii 50),
    active: bool,
    registered-at: uint
  }
)

;; Wind Measurement Records
(define-map wind-measurements
  { measurement-id: uint }
  {
    station-id: uint,
    grid-cell: uint,
    timestamp: uint,
    wind-gust: uint,        ;; Wind gust in m/s * 10 (e.g., 150 = 15.0 m/s)
    squall: bool,
    convective-index: uint,  ;; Convective wind proxy index (0-100)
    recorded-by: principal
  }
)

;; Grid Cell Maximum Wind Tracking
(define-map grid-max-winds
  { grid-cell: uint, time-period: uint }
  {
    max-gust: uint,
    max-convective-index: uint,
    squall-count: uint,
    measurement-count: uint
  }
)

;; Station Authorization Map
(define-map station-authorizations
  { station-id: uint, operator: principal }
  { authorized: bool }
)

;; Read-only Functions

(define-read-only (get-station (station-id uint))
  (map-get? weather-stations { station-id: station-id })
)

(define-read-only (get-measurement (measurement-id uint))
  (map-get? wind-measurements { measurement-id: measurement-id })
)

(define-read-only (get-grid-max-winds (grid-cell uint) (time-period uint))
  (map-get? grid-max-winds { grid-cell: grid-cell, time-period: time-period })
)

(define-read-only (is-station-authorized (station-id uint) (operator principal))
  (default-to false
    (get authorized (map-get? station-authorizations 
      { station-id: station-id, operator: operator }))
  )
)

(define-read-only (get-total-measurements)
  (var-get total-measurements)
)

(define-read-only (get-next-station-id)
  (var-get next-station-id)
)

;; Public Functions

;; Register a new weather station
(define-public (register-station 
  (latitude int) 
  (longitude int) 
  (elevation uint) 
  (station-name (string-ascii 50)))
  (let
    (
      (station-id (var-get next-station-id))
    )
    (asserts! (> (len station-name) u0) err-invalid-data)
    (map-set weather-stations
      { station-id: station-id }
      {
        owner: tx-sender,
        latitude: latitude,
        longitude: longitude,
        elevation: elevation,
        station-name: station-name,
        active: true,
        registered-at: stacks-block-height
      }
    )
    (var-set next-station-id (+ station-id u1))
    (ok station-id)
  )
)

;; Submit wind measurement data
(define-public (submit-wind-data
  (station-id uint)
  (grid-cell uint)
  (timestamp uint)
  (wind-gust uint)
  (squall bool)
  (convective-index uint))
  (let
    (
      (measurement-id (var-get next-measurement-id))
      (station (unwrap! (get-station station-id) err-station-not-found))
      (time-period (/ timestamp u86400)) ;; Daily time period
      (current-grid-max (default-to 
        { max-gust: u0, max-convective-index: u0, squall-count: u0, measurement-count: u0 }
        (get-grid-max-winds grid-cell time-period)))
    )
    ;; Verify station is active and sender is authorized
    (asserts! (get active station) err-invalid-station)
    (asserts! (or 
      (is-eq tx-sender (get owner station))
      (is-station-authorized station-id tx-sender)
    ) err-unauthorized)
    
    ;; Validate data ranges
    (asserts! (and (>= wind-gust u0) (<= wind-gust u500)) err-invalid-data)
    (asserts! (<= convective-index u100) err-invalid-data)
    
    ;; Store measurement
    (map-set wind-measurements
      { measurement-id: measurement-id }
      {
        station-id: station-id,
        grid-cell: grid-cell,
        timestamp: timestamp,
        wind-gust: wind-gust,
        squall: squall,
        convective-index: convective-index,
        recorded-by: tx-sender
      }
    )
    
    ;; Update grid cell maximums
    (map-set grid-max-winds
      { grid-cell: grid-cell, time-period: time-period }
      {
        max-gust: (if (> wind-gust (get max-gust current-grid-max)) 
          wind-gust 
          (get max-gust current-grid-max)),
        max-convective-index: (if (> convective-index (get max-convective-index current-grid-max)) 
          convective-index 
          (get max-convective-index current-grid-max)),
        squall-count: (if squall 
          (+ (get squall-count current-grid-max) u1) 
          (get squall-count current-grid-max)),
        measurement-count: (+ (get measurement-count current-grid-max) u1)
      }
    )
    
    (var-set next-measurement-id (+ measurement-id u1))
    (var-set total-measurements (+ (var-get total-measurements) u1))
    (ok measurement-id)
  )
)

;; Authorize an operator for a station
(define-public (authorize-operator (station-id uint) (operator principal))
  (let
    (
      (station (unwrap! (get-station station-id) err-station-not-found))
    )
    (asserts! (is-eq tx-sender (get owner station)) err-owner-only)
    (map-set station-authorizations
      { station-id: station-id, operator: operator }
      { authorized: true }
    )
    (ok true)
  )
)

;; Revoke operator authorization
(define-public (revoke-operator (station-id uint) (operator principal))
  (let
    (
      (station (unwrap! (get-station station-id) err-station-not-found))
    )
    (asserts! (is-eq tx-sender (get owner station)) err-owner-only)
    (map-set station-authorizations
      { station-id: station-id, operator: operator }
      { authorized: false }
    )
    (ok true)
  )
)

;; Deactivate a station
(define-public (deactivate-station (station-id uint))
  (let
    (
      (station (unwrap! (get-station station-id) err-station-not-found))
    )
    (asserts! (is-eq tx-sender (get owner station)) err-owner-only)
    (map-set weather-stations
      { station-id: station-id }
      (merge station { active: false })
    )
    (ok true)
  )
)

;; Reactivate a station
(define-public (reactivate-station (station-id uint))
  (let
    (
      (station (unwrap! (get-station station-id) err-station-not-found))
    )
    (asserts! (is-eq tx-sender (get owner station)) err-owner-only)
    (map-set weather-stations
      { station-id: station-id }
      (merge station { active: true })
    )
    (ok true)
  )
)

;; title: wind-oracle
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

