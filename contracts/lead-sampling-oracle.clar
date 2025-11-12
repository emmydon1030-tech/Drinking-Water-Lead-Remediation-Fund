;; title: lead-sampling-oracle
;; version: 1.0.0
;; summary: Tiered LCR sampling with lab attestations and GIS chain-of-custody
;; description: Manages water sampling data with multi-tiered protocols, laboratory verification, and geographic tracking

;; constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-SAMPLE-EXISTS (err u101))
(define-constant ERR-SAMPLE-NOT-FOUND (err u102))
(define-constant ERR-INVALID-TIER (err u103))
(define-constant ERR-INVALID-LAB (err u104))
(define-constant ERR-ALREADY-VERIFIED (err u105))
(define-constant ERR-INVALID-COORDINATES (err u106))
(define-constant ERR-INVALID-LEAD-LEVEL (err u107))

(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-LEAD-PPB u15) ;; EPA action level
(define-constant MIN-TIER u1)
(define-constant MAX-TIER u3)

;; data vars
(define-data-var sample-counter uint u0)
(define-data-var lab-counter uint u0)

;; data maps
(define-map samples
  { sample-id: uint }
  {
    collector: principal,
    location-hash: (buff 32),
    latitude: int,
    longitude: int,
    tier: uint,
    collection-timestamp: uint,
    lead-level-ppb: uint,
    verified: bool,
    lab-id: uint,
    verification-timestamp: uint
  }
)

(define-map certified-labs
  { lab-id: uint }
  {
    lab-principal: principal,
    lab-name: (string-ascii 100),
    certification-number: (string-ascii 50),
    active: bool,
    samples-processed: uint
  }
)

(define-map lab-principal-to-id
  { lab-principal: principal }
  { lab-id: uint }
)

(define-map tier-sample-counts
  { tier: uint }
  { count: uint }
)

(define-map collector-samples
  { collector: principal, sample-id: uint }
  { exists: bool }
)

;; private functions
(define-private (is-valid-tier (tier uint))
  (and (>= tier MIN-TIER) (<= tier MAX-TIER))
)

(define-private (is-valid-coordinates (lat int) (lon int))
  (and
    (and (>= lat -90000000) (<= lat 90000000))  ;; Latitude range * 1M for precision
    (and (>= lon -180000000) (<= lon 180000000)) ;; Longitude range * 1M
  )
)

(define-private (increment-tier-count (tier uint))
  (let
    (
      (current-count (default-to u0 (get count (map-get? tier-sample-counts { tier: tier }))))
    )
    (map-set tier-sample-counts { tier: tier } { count: (+ current-count u1) })
  )
)

;; public functions
(define-public (register-lab (lab-name (string-ascii 100)) (cert-number (string-ascii 50)))
  (let
    (
      (new-lab-id (+ (var-get lab-counter) u1))
    )
    (asserts! (is-none (map-get? lab-principal-to-id { lab-principal: tx-sender })) ERR-SAMPLE-EXISTS)
    (map-set certified-labs
      { lab-id: new-lab-id }
      {
        lab-principal: tx-sender,
        lab-name: lab-name,
        certification-number: cert-number,
        active: true,
        samples-processed: u0
      }
    )
    (map-set lab-principal-to-id { lab-principal: tx-sender } { lab-id: new-lab-id })
    (var-set lab-counter new-lab-id)
    (ok new-lab-id)
  )
)

(define-public (submit-sample
    (location-hash (buff 32))
    (latitude int)
    (longitude int)
    (tier uint)
    (lead-level-ppb uint))
  (let
    (
      (new-sample-id (+ (var-get sample-counter) u1))
    )
    (asserts! (is-valid-tier tier) ERR-INVALID-TIER)
    (asserts! (is-valid-coordinates latitude longitude) ERR-INVALID-COORDINATES)
    (map-set samples
      { sample-id: new-sample-id }
      {
        collector: tx-sender,
        location-hash: location-hash,
        latitude: latitude,
        longitude: longitude,
        tier: tier,
        collection-timestamp: stacks-block-height,
        lead-level-ppb: lead-level-ppb,
        verified: false,
        lab-id: u0,
        verification-timestamp: u0
      }
    )
    (map-set collector-samples { collector: tx-sender, sample-id: new-sample-id } { exists: true })
    (increment-tier-count tier)
    (var-set sample-counter new-sample-id)
    (ok new-sample-id)
  )
)

(define-public (verify-sample (sample-id uint) (verified-lead-level uint))
  (let
    (
      (sample (unwrap! (map-get? samples { sample-id: sample-id }) ERR-SAMPLE-NOT-FOUND))
      (lab-data (unwrap! (map-get? lab-principal-to-id { lab-principal: tx-sender }) ERR-INVALID-LAB))
      (lab-id (get lab-id lab-data))
      (lab-info (unwrap! (map-get? certified-labs { lab-id: lab-id }) ERR-INVALID-LAB))
    )
    (asserts! (get active lab-info) ERR-NOT-AUTHORIZED)
    (asserts! (not (get verified sample)) ERR-ALREADY-VERIFIED)
    (map-set samples
      { sample-id: sample-id }
      (merge sample {
        verified: true,
        lab-id: lab-id,
        lead-level-ppb: verified-lead-level,
        verification-timestamp: stacks-block-height
      })
    )
    (map-set certified-labs
      { lab-id: lab-id }
      (merge lab-info { samples-processed: (+ (get samples-processed lab-info) u1) })
    )
    (ok true)
  )
)

(define-public (deactivate-lab (lab-id uint))
  (let
    (
      (lab (unwrap! (map-get? certified-labs { lab-id: lab-id }) ERR-INVALID-LAB))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set certified-labs { lab-id: lab-id } (merge lab { active: false }))
    (ok true)
  )
)

;; read only functions
(define-read-only (get-sample (sample-id uint))
  (map-get? samples { sample-id: sample-id })
)

(define-read-only (get-lab-info (lab-id uint))
  (map-get? certified-labs { lab-id: lab-id })
)

(define-read-only (get-lab-by-principal (lab-principal principal))
  (match (map-get? lab-principal-to-id { lab-principal: lab-principal })
    lab-data (map-get? certified-labs { lab-id: (get lab-id lab-data) })
    none
  )
)

(define-read-only (get-tier-count (tier uint))
  (default-to u0 (get count (map-get? tier-sample-counts { tier: tier })))
)

(define-read-only (get-total-samples)
  (var-get sample-counter)
)

(define-read-only (is-sample-verified (sample-id uint))
  (match (map-get? samples { sample-id: sample-id })
    sample (ok (get verified sample))
    ERR-SAMPLE-NOT-FOUND
  )
)

(define-read-only (exceeds-action-level (sample-id uint))
  (match (map-get? samples { sample-id: sample-id })
    sample (ok (> (get lead-level-ppb sample) MAX-LEAD-PPB))
    ERR-SAMPLE-NOT-FOUND
  )
)

(define-read-only (get-sample-location (sample-id uint))
  (match (map-get? samples { sample-id: sample-id })
    sample (ok {
      latitude: (get latitude sample),
      longitude: (get longitude sample),
      location-hash: (get location-hash sample)
    })
    ERR-SAMPLE-NOT-FOUND
  )
)
