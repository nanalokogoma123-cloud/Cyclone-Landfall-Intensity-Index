;; title: tc-track-oracle
;; version:
;; summary:
;; description:
;; tc-track-oracle.clar
;; Tropical Cyclone Track Data Oracle Contract
;; Ingests JTWC/IMD best-track, wind radii, and forward speed data

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-cyclone-id (err u101))
(define-constant err-invalid-wind-speed (err u102))
(define-constant err-invalid-pressure (err u103))
(define-constant err-invalid-coordinates (err u104))
(define-constant err-cyclone-not-found (err u105))
(define-constant err-unauthorized-oracle (err u106))
(define-constant err-duplicate-observation (err u107))
(define-constant err-invalid-radius (err u108))

;; Data Variables
(define-data-var oracle-authority principal contract-owner)
(define-data-var total-cyclones uint u0)
(define-data-var oracle-enabled bool true)

;; Data Maps

;; Store cyclone basic information
(define-map cyclones
  { cyclone-id: (string-ascii 20) }
  {
    name: (string-ascii 50),
    basin: (string-ascii 20),
    season: uint,
    classification: (string-ascii 30),
    active: bool,
    first-observed: uint,
    last-updated: uint
  }
)

;; Store observation data points (timestamp-based)
(define-map cyclone-observations
  { cyclone-id: (string-ascii 20), timestamp: uint }
  {
    latitude: int,  ;; Stored as degrees * 10 (e.g., 125 = 12.5 degrees)
    longitude: int, ;; Stored as degrees * 10
    max-wind-speed: uint, ;; knots
    min-pressure: uint,   ;; millibars
    rmw: uint,           ;; Radius of Maximum Winds (nautical miles)
    forward-speed: uint, ;; knots
    forward-direction: uint ;; degrees (0-360)
  }
)

;; Store wind radii for different intensity thresholds
(define-map wind-radii
  { cyclone-id: (string-ascii 20), timestamp: uint, threshold: uint }
  {
    ne-quadrant: uint, ;; nautical miles
    se-quadrant: uint,
    sw-quadrant: uint,
    nw-quadrant: uint
  }
)

;; Track authorized data sources
(define-map authorized-sources
  { source: principal }
  { authorized: bool, source-name: (string-ascii 30) }
)

;; Public Functions

;; Initialize a new cyclone record
(define-public (register-cyclone 
  (cyclone-id (string-ascii 20))
  (name (string-ascii 50))
  (basin (string-ascii 20))
  (season uint)
  (classification (string-ascii 30))
)
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-authority)) err-unauthorized-oracle)
    (asserts! (var-get oracle-enabled) err-unauthorized-oracle)
    (asserts! (is-none (map-get? cyclones { cyclone-id: cyclone-id })) err-duplicate-observation)
    
    (map-set cyclones
      { cyclone-id: cyclone-id }
      {
        name: name,
        basin: basin,
        season: season,
        classification: classification,
        active: true,
        first-observed: stacks-block-height,
        last-updated: stacks-block-height
      }
    )
    (var-set total-cyclones (+ (var-get total-cyclones) u1))
    (ok true)
  )
)

;; Submit observation data for a cyclone
(define-public (submit-observation
  (cyclone-id (string-ascii 20))
  (timestamp uint)
  (latitude int)
  (longitude int)
  (max-wind-speed uint)
  (min-pressure uint)
  (rmw uint)
  (forward-speed uint)
  (forward-direction uint)
)
  (begin
    (asserts! (is-authorized-source tx-sender) err-unauthorized-oracle)
    (asserts! (var-get oracle-enabled) err-unauthorized-oracle)
    (asserts! (is-some (map-get? cyclones { cyclone-id: cyclone-id })) err-invalid-cyclone-id)
    (asserts! (validate-coordinates latitude longitude) err-invalid-coordinates)
    (asserts! (validate-wind-speed max-wind-speed) err-invalid-wind-speed)
    (asserts! (validate-pressure min-pressure) err-invalid-pressure)
    (asserts! (is-none (map-get? cyclone-observations { cyclone-id: cyclone-id, timestamp: timestamp })) err-duplicate-observation)
    
    (map-set cyclone-observations
      { cyclone-id: cyclone-id, timestamp: timestamp }
      {
        latitude: latitude,
        longitude: longitude,
        max-wind-speed: max-wind-speed,
        min-pressure: min-pressure,
        rmw: rmw,
        forward-speed: forward-speed,
        forward-direction: forward-direction
      }
    )
    
    ;; Update last-updated timestamp for cyclone
    (match (map-get? cyclones { cyclone-id: cyclone-id })
      cyclone-data (map-set cyclones
        { cyclone-id: cyclone-id }
        (merge cyclone-data { last-updated: stacks-block-height })
      )
      false
    )
    (ok true)
  )
)

;; Submit wind radii data
(define-public (submit-wind-radii
  (cyclone-id (string-ascii 20))
  (timestamp uint)
  (threshold uint)
  (ne-quadrant uint)
  (se-quadrant uint)
  (sw-quadrant uint)
  (nw-quadrant uint)
)
  (begin
    (asserts! (is-authorized-source tx-sender) err-unauthorized-oracle)
    (asserts! (var-get oracle-enabled) err-unauthorized-oracle)
    (asserts! (is-some (map-get? cyclones { cyclone-id: cyclone-id })) err-invalid-cyclone-id)
    (asserts! (or (is-eq threshold u34) (is-eq threshold u50) (is-eq threshold u64) (is-eq threshold u100)) err-invalid-wind-speed)
    
    (map-set wind-radii
      { cyclone-id: cyclone-id, timestamp: timestamp, threshold: threshold }
      {
        ne-quadrant: ne-quadrant,
        se-quadrant: se-quadrant,
        sw-quadrant: sw-quadrant,
        nw-quadrant: nw-quadrant
      }
    )
    (ok true)
  )
)

;; Deactivate a cyclone (dissipated or transitioned)
(define-public (deactivate-cyclone (cyclone-id (string-ascii 20)))
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-authority)) err-unauthorized-oracle)
    (match (map-get? cyclones { cyclone-id: cyclone-id })
      cyclone-data (begin
        (map-set cyclones
          { cyclone-id: cyclone-id }
          (merge cyclone-data { active: false, last-updated: stacks-block-height })
        )
        (ok true)
      )
      err-cyclone-not-found
    )
  )
)

;; Admin: Authorize a new data source
(define-public (authorize-source (source principal) (source-name (string-ascii 30)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-sources
      { source: source }
      { authorized: true, source-name: source-name }
    )
    (ok true)
  )
)

;; Admin: Revoke data source authorization
(define-public (revoke-source (source principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? authorized-sources { source: source })
      source-data (begin
        (map-set authorized-sources
          { source: source }
          (merge source-data { authorized: false })
        )
        (ok true)
      )
      err-unauthorized-oracle
    )
  )
)

;; Admin: Toggle oracle functionality
(define-public (set-oracle-enabled (enabled bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set oracle-enabled enabled)
    (ok true)
  )
)

;; Read-only Functions

;; Get cyclone information
(define-read-only (get-cyclone-info (cyclone-id (string-ascii 20)))
  (map-get? cyclones { cyclone-id: cyclone-id })
)

;; Get observation data
(define-read-only (get-observation (cyclone-id (string-ascii 20)) (timestamp uint))
  (map-get? cyclone-observations { cyclone-id: cyclone-id, timestamp: timestamp })
)

;; Get wind radii data
(define-read-only (get-wind-radii (cyclone-id (string-ascii 20)) (timestamp uint) (threshold uint))
  (map-get? wind-radii { cyclone-id: cyclone-id, timestamp: timestamp, threshold: threshold })
)

;; Get total number of cyclones tracked
(define-read-only (get-total-cyclones)
  (ok (var-get total-cyclones))
)

;; Check if source is authorized
(define-read-only (is-source-authorized (source principal))
  (match (map-get? authorized-sources { source: source })
    source-data (get authorized source-data)
    false
  )
)

;; Get oracle status
(define-read-only (get-oracle-enabled)
  (ok (var-get oracle-enabled))
)

;; Private Functions

;; Validate coordinates (latitude: -900 to 900, longitude: -1800 to 1800)
(define-private (validate-coordinates (lat int) (lon int))
  (and
    (and (>= lat -900) (<= lat 900))
    (and (>= lon -1800) (<= lon 1800))
  )
)

;; Validate wind speed (0 to 200 knots)
(define-private (validate-wind-speed (speed uint))
  (and (>= speed u0) (<= speed u200))
)

;; Validate pressure (850 to 1050 millibars)
(define-private (validate-pressure (pressure uint))
  (and (>= pressure u850) (<= pressure u1050))
)

;; Check if sender is authorized source
(define-private (is-authorized-source (source principal))
  (or
    (is-eq source (var-get oracle-authority))
    (is-source-authorized source)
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

