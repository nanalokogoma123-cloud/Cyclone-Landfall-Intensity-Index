;; title: windfield-reconstruction
;; version:
;; summary:
;; description:
;; windfield-reconstruction.clar
;; Wind Field Computation Engine
;; Computes local max 1-min sustained wind by grid using parametric wind models

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-invalid-grid-id (err u201))
(define-constant err-invalid-wind-value (err u202))
(define-constant err-invalid-distance (err u203))
(define-constant err-computation-failed (err u204))
(define-constant err-grid-not-found (err u205))
(define-constant err-unauthorized (err u206))
(define-constant err-invalid-coordinates (err u207))
(define-constant err-invalid-rmw (err u208))

;; Mathematical constants (scaled by 1000 for precision)
(define-constant pi-scaled u3142) ;; pi * 1000
(define-constant e-scaled u2718)  ;; e * 1000

;; Data Variables
(define-data-var computation-authority principal contract-owner)
(define-data-var total-grids uint u0)
(define-data-var grid-resolution uint u10) ;; 0.1 degrees
(define-data-var computation-enabled bool true)
(define-data-var default-b-parameter uint u1500) ;; Holland B parameter * 1000

;; Data Maps

;; Store grid cell definitions
(define-map grid-cells
  { grid-id: (string-ascii 30) }
  {
    center-latitude: int,  ;; degrees * 10
    center-longitude: int, ;; degrees * 10
    size: uint,           ;; grid cell size in 0.1 degrees
    active: bool
  }
)

;; Store computed maximum wind speeds for each grid cell
(define-map grid-wind-maxima
  { grid-id: (string-ascii 30), cyclone-id: (string-ascii 20) }
  {
    max-wind-speed: uint,      ;; knots
    max-wind-timestamp: uint,  ;; when maximum occurred
    computation-timestamp: uint, ;; when computed
    distance-to-center: uint,  ;; nautical miles from cyclone center
    wind-direction: uint       ;; degrees (0-360)
  }
)

;; Store cyclone wind field parameters for reconstruction
(define-map cyclone-parameters
  { cyclone-id: (string-ascii 20), timestamp: uint }
  {
    center-latitude: int,
    center-longitude: int,
    max-wind-speed: uint,
    rmw: uint,
    b-parameter: uint,         ;; Holland B parameter * 1000
    forward-speed: uint,
    forward-direction: uint
  }
)

;; Store insured location wind assessments
(define-map insured-locations
  { location-id: (string-ascii 30) }
  {
    latitude: int,
    longitude: int,
    threshold: uint,           ;; Coverage trigger wind speed
    owner: principal,
    active: bool
  }
)

;; Track wind assessments for insured locations
(define-map location-assessments
  { location-id: (string-ascii 30), cyclone-id: (string-ascii 20) }
  {
    computed-wind-speed: uint,
    threshold-exceeded: bool,
    computation-timestamp: uint,
    distance-from-center: uint
  }
)

;; Public Functions

;; Register a new grid cell
(define-public (register-grid-cell
  (grid-id (string-ascii 30))
  (center-latitude int)
  (center-longitude int)
  (size uint)
)
  (begin
    (asserts! (is-eq tx-sender (var-get computation-authority)) err-unauthorized)
    (asserts! (validate-coordinates center-latitude center-longitude) err-invalid-coordinates)
    (asserts! (is-none (map-get? grid-cells { grid-id: grid-id })) err-invalid-grid-id)
    
    (map-set grid-cells
      { grid-id: grid-id }
      {
        center-latitude: center-latitude,
        center-longitude: center-longitude,
        size: size,
        active: true
      }
    )
    (var-set total-grids (+ (var-get total-grids) u1))
    (ok true)
  )
)

;; Store cyclone parameters for wind field reconstruction
(define-public (store-cyclone-parameters
  (cyclone-id (string-ascii 20))
  (timestamp uint)
  (center-latitude int)
  (center-longitude int)
  (max-wind-speed uint)
  (rmw uint)
  (b-parameter uint)
  (forward-speed uint)
  (forward-direction uint)
)
  (begin
    (asserts! (is-eq tx-sender (var-get computation-authority)) err-unauthorized)
    (asserts! (var-get computation-enabled) err-unauthorized)
    (asserts! (validate-coordinates center-latitude center-longitude) err-invalid-coordinates)
    (asserts! (validate-wind-speed max-wind-speed) err-invalid-wind-value)
    (asserts! (> rmw u0) err-invalid-rmw)
    
    (map-set cyclone-parameters
      { cyclone-id: cyclone-id, timestamp: timestamp }
      {
        center-latitude: center-latitude,
        center-longitude: center-longitude,
        max-wind-speed: max-wind-speed,
        rmw: rmw,
        b-parameter: b-parameter,
        forward-speed: forward-speed,
        forward-direction: forward-direction
      }
    )
    (ok true)
  )
)

;; Compute and store wind speed for a grid cell
(define-public (compute-grid-wind
  (grid-id (string-ascii 30))
  (cyclone-id (string-ascii 20))
  (timestamp uint)
  (computed-wind-speed uint)
  (distance-to-center uint)
  (wind-direction uint)
)
  (begin
    (asserts! (is-eq tx-sender (var-get computation-authority)) err-unauthorized)
    (asserts! (is-some (map-get? grid-cells { grid-id: grid-id })) err-grid-not-found)
    (asserts! (validate-wind-speed computed-wind-speed) err-invalid-wind-value)
    
    ;; Update or create maximum wind record
    (match (map-get? grid-wind-maxima { grid-id: grid-id, cyclone-id: cyclone-id })
      existing-max (if (> computed-wind-speed (get max-wind-speed existing-max))
        (map-set grid-wind-maxima
          { grid-id: grid-id, cyclone-id: cyclone-id }
          {
            max-wind-speed: computed-wind-speed,
            max-wind-timestamp: timestamp,
            computation-timestamp: stacks-block-height,
            distance-to-center: distance-to-center,
            wind-direction: wind-direction
          }
        )
        true
      )
      (map-set grid-wind-maxima
        { grid-id: grid-id, cyclone-id: cyclone-id }
        {
          max-wind-speed: computed-wind-speed,
          max-wind-timestamp: timestamp,
          computation-timestamp: stacks-block-height,
          distance-to-center: distance-to-center,
          wind-direction: wind-direction
        }
      )
    )
    (ok true)
  )
)

;; Register an insured location
(define-public (register-insured-location
  (location-id (string-ascii 30))
  (latitude int)
  (longitude int)
  (threshold uint)
  (owner principal)
)
  (begin
    (asserts! (is-eq tx-sender (var-get computation-authority)) err-unauthorized)
    (asserts! (validate-coordinates latitude longitude) err-invalid-coordinates)
    (asserts! (validate-wind-speed threshold) err-invalid-wind-value)
    
    (map-set insured-locations
      { location-id: location-id }
      {
        latitude: latitude,
        longitude: longitude,
        threshold: threshold,
        owner: owner,
        active: true
      }
    )
    (ok true)
  )
)

;; Assess wind impact at insured location
(define-public (assess-location-wind
  (location-id (string-ascii 30))
  (cyclone-id (string-ascii 20))
  (computed-wind-speed uint)
  (distance-from-center uint)
)
  (begin
    (asserts! (is-eq tx-sender (var-get computation-authority)) err-unauthorized)
    (match (map-get? insured-locations { location-id: location-id })
      location-data (begin
        (map-set location-assessments
          { location-id: location-id, cyclone-id: cyclone-id }
          {
            computed-wind-speed: computed-wind-speed,
            threshold-exceeded: (>= computed-wind-speed (get threshold location-data)),
            computation-timestamp: stacks-block-height,
            distance-from-center: distance-from-center
          }
        )
        (ok true)
      )
      err-grid-not-found
    )
  )
)

;; Deactivate a grid cell
(define-public (deactivate-grid (grid-id (string-ascii 30)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? grid-cells { grid-id: grid-id })
      grid-data (begin
        (map-set grid-cells
          { grid-id: grid-id }
          (merge grid-data { active: false })
        )
        (ok true)
      )
      err-grid-not-found
    )
  )
)

;; Admin: Set computation authority
(define-public (set-computation-authority (new-authority principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set computation-authority new-authority)
    (ok true)
  )
)

;; Admin: Set grid resolution
(define-public (set-grid-resolution (resolution uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set grid-resolution resolution)
    (ok true)
  )
)

;; Admin: Toggle computation functionality
(define-public (set-computation-enabled (enabled bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set computation-enabled enabled)
    (ok true)
  )
)

;; Read-only Functions

;; Get grid cell information
(define-read-only (get-grid-cell (grid-id (string-ascii 30)))
  (map-get? grid-cells { grid-id: grid-id })
)

;; Get maximum wind for grid cell
(define-read-only (get-grid-wind-maximum (grid-id (string-ascii 30)) (cyclone-id (string-ascii 20)))
  (map-get? grid-wind-maxima { grid-id: grid-id, cyclone-id: cyclone-id })
)

;; Get cyclone parameters
(define-read-only (get-cyclone-parameters (cyclone-id (string-ascii 20)) (timestamp uint))
  (map-get? cyclone-parameters { cyclone-id: cyclone-id, timestamp: timestamp })
)

;; Get insured location info
(define-read-only (get-insured-location (location-id (string-ascii 30)))
  (map-get? insured-locations { location-id: location-id })
)

;; Get location assessment
(define-read-only (get-location-assessment (location-id (string-ascii 30)) (cyclone-id (string-ascii 20)))
  (map-get? location-assessments { location-id: location-id, cyclone-id: cyclone-id })
)

;; Get total grids
(define-read-only (get-total-grids)
  (ok (var-get total-grids))
)

;; Get current grid resolution
(define-read-only (get-grid-resolution)
  (ok (var-get grid-resolution))
)

;; Check if computation is enabled
(define-read-only (get-computation-enabled)
  (ok (var-get computation-enabled))
)

;; Private Functions

;; Validate coordinates (latitude: -900 to 900, longitude: -1800 to 1800)
(define-private (validate-coordinates (lat int) (lon int))
  (and
    (and (>= lat -900) (<= lat 900))
    (and (>= lon -1800) (<= lon 1800))
  )
)

;; Validate wind speed (0 to 250 knots)
(define-private (validate-wind-speed (speed uint))
  (and (>= speed u0) (<= speed u250))
)

;; Calculate distance between two points (simplified)
;; Returns distance in nautical miles * 10 for precision
(define-private (calculate-distance (lat1 int) (lon1 int) (lat2 int) (lon2 int))
  (let
    (
      (dlat (if (> lat1 lat2) (- lat1 lat2) (- lat2 lat1)))
      (dlon (if (> lon1 lon2) (- lon1 lon2) (- lon2 lon1)))
      (dlat-uint (to-uint dlat))
      (dlon-uint (to-uint dlon))
    )
    ;; Simplified Euclidean distance (scaled)
    ;; Real implementation would use Haversine formula
    (ok (+ (* dlat-uint u60) (* dlon-uint u50)))
  )
)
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

