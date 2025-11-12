;; title: inventory-verifier
;; version: 1.0.0
;; summary: Proof-of-replacement for service lines with address hashing
;; description: Verifies and tracks service line replacements with privacy-preserving address hashing and material validation

;; constants
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-REPLACEMENT-EXISTS (err u201))
(define-constant ERR-REPLACEMENT-NOT-FOUND (err u202))
(define-constant ERR-INVALID-MATERIAL (err u203))
(define-constant ERR-INVALID-VERIFIER (err u204))
(define-constant ERR-ALREADY-VERIFIED (err u205))
(define-constant ERR-INVALID-ADDRESS-HASH (err u206))
(define-constant ERR-INVALID-DIAMETER (err u207))

(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-DIAMETER u1)  ;; Minimum pipe diameter in inches
(define-constant MAX-DIAMETER u12) ;; Maximum pipe diameter in inches

;; Material types
(define-constant MATERIAL-COPPER u1)
(define-constant MATERIAL-PVC u2)
(define-constant MATERIAL-PEX u3)
(define-constant MATERIAL-GALVANIZED u4)
(define-constant MATERIAL-LEAD u5)  ;; Old material being replaced

;; data vars
(define-data-var replacement-counter uint u0)
(define-data-var verifier-counter uint u0)

;; data maps
(define-map replacements
  { replacement-id: uint }
  {
    contractor: principal,
    address-hash: (buff 32),
    old-material: uint,
    new-material: uint,
    diameter-inches: uint,
    length-feet: uint,
    replacement-date: uint,
    verified: bool,
    verifier-id: uint,
    verification-timestamp: uint,
    geo-coordinates-hash: (buff 32)
  }
)

(define-map authorized-verifiers
  { verifier-id: uint }
  {
    verifier-principal: principal,
    organization: (string-ascii 100),
    license-number: (string-ascii 50),
    active: bool,
    verifications-completed: uint
  }
)

(define-map verifier-principal-to-id
  { verifier-principal: principal }
  { verifier-id: uint }
)

(define-map address-replacement-history
  { address-hash: (buff 32), replacement-id: uint }
  { exists: bool }
)

(define-map material-replacement-counts
  { old-material: uint, new-material: uint }
  { count: uint }
)

(define-map contractor-stats
  { contractor: principal }
  {
    total-replacements: uint,
    verified-replacements: uint,
    total-length-feet: uint
  }
)

;; private functions
(define-private (is-valid-material (material uint))
  (and (>= material MATERIAL-COPPER) (<= material MATERIAL-LEAD))
)

(define-private (is-valid-diameter (diameter uint))
  (and (>= diameter MIN-DIAMETER) (<= diameter MAX-DIAMETER))
)

(define-private (increment-material-count (old-mat uint) (new-mat uint))
  (let
    (
      (current-count (default-to u0 (get count (map-get? material-replacement-counts { old-material: old-mat, new-material: new-mat }))))
    )
    (map-set material-replacement-counts { old-material: old-mat, new-material: new-mat } { count: (+ current-count u1) })
  )
)

(define-private (update-contractor-stats (contractor principal) (length uint) (verified bool))
  (let
    (
      (current-stats (default-to
        { total-replacements: u0, verified-replacements: u0, total-length-feet: u0 }
        (map-get? contractor-stats { contractor: contractor })
      ))
    )
    (map-set contractor-stats
      { contractor: contractor }
      {
        total-replacements: (+ (get total-replacements current-stats) u1),
        verified-replacements: (if verified (+ (get verified-replacements current-stats) u1) (get verified-replacements current-stats)),
        total-length-feet: (+ (get total-length-feet current-stats) length)
      }
    )
  )
)

;; public functions
(define-public (register-verifier (organization (string-ascii 100)) (license-number (string-ascii 50)))
  (let
    (
      (new-verifier-id (+ (var-get verifier-counter) u1))
    )
    (asserts! (is-none (map-get? verifier-principal-to-id { verifier-principal: tx-sender })) ERR-REPLACEMENT-EXISTS)
    (map-set authorized-verifiers
      { verifier-id: new-verifier-id }
      {
        verifier-principal: tx-sender,
        organization: organization,
        license-number: license-number,
        active: true,
        verifications-completed: u0
      }
    )
    (map-set verifier-principal-to-id { verifier-principal: tx-sender } { verifier-id: new-verifier-id })
    (var-set verifier-counter new-verifier-id)
    (ok new-verifier-id)
  )
)

(define-public (submit-replacement
    (address-hash (buff 32))
    (old-material uint)
    (new-material uint)
    (diameter-inches uint)
    (length-feet uint)
    (geo-hash (buff 32)))
  (let
    (
      (new-replacement-id (+ (var-get replacement-counter) u1))
    )
    (asserts! (is-valid-material old-material) ERR-INVALID-MATERIAL)
    (asserts! (is-valid-material new-material) ERR-INVALID-MATERIAL)
    (asserts! (is-valid-diameter diameter-inches) ERR-INVALID-DIAMETER)
    (asserts! (not (is-eq old-material new-material)) ERR-INVALID-MATERIAL)
    (map-set replacements
      { replacement-id: new-replacement-id }
      {
        contractor: tx-sender,
        address-hash: address-hash,
        old-material: old-material,
        new-material: new-material,
        diameter-inches: diameter-inches,
        length-feet: length-feet,
        replacement-date: stacks-block-height,
        verified: false,
        verifier-id: u0,
        verification-timestamp: u0,
        geo-coordinates-hash: geo-hash
      }
    )
    (map-set address-replacement-history { address-hash: address-hash, replacement-id: new-replacement-id } { exists: true })
    (increment-material-count old-material new-material)
    (update-contractor-stats tx-sender length-feet false)
    (var-set replacement-counter new-replacement-id)
    (ok new-replacement-id)
  )
)

(define-public (verify-replacement (replacement-id uint))
  (let
    (
      (replacement (unwrap! (map-get? replacements { replacement-id: replacement-id }) ERR-REPLACEMENT-NOT-FOUND))
      (verifier-data (unwrap! (map-get? verifier-principal-to-id { verifier-principal: tx-sender }) ERR-INVALID-VERIFIER))
      (verifier-id (get verifier-id verifier-data))
      (verifier-info (unwrap! (map-get? authorized-verifiers { verifier-id: verifier-id }) ERR-INVALID-VERIFIER))
    )
    (asserts! (get active verifier-info) ERR-NOT-AUTHORIZED)
    (asserts! (not (get verified replacement)) ERR-ALREADY-VERIFIED)
    (map-set replacements
      { replacement-id: replacement-id }
      (merge replacement {
        verified: true,
        verifier-id: verifier-id,
        verification-timestamp: stacks-block-height
      })
    )
    (map-set authorized-verifiers
      { verifier-id: verifier-id }
      (merge verifier-info { verifications-completed: (+ (get verifications-completed verifier-info) u1) })
    )
    (update-contractor-stats (get contractor replacement) u0 true)
    (ok true)
  )
)

(define-public (deactivate-verifier (verifier-id uint))
  (let
    (
      (verifier (unwrap! (map-get? authorized-verifiers { verifier-id: verifier-id }) ERR-INVALID-VERIFIER))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set authorized-verifiers { verifier-id: verifier-id } (merge verifier { active: false }))
    (ok true)
  )
)

;; read only functions
(define-read-only (get-replacement (replacement-id uint))
  (map-get? replacements { replacement-id: replacement-id })
)

(define-read-only (get-verifier-info (verifier-id uint))
  (map-get? authorized-verifiers { verifier-id: verifier-id })
)

(define-read-only (get-verifier-by-principal (verifier-principal principal))
  (match (map-get? verifier-principal-to-id { verifier-principal: verifier-principal })
    verifier-data (map-get? authorized-verifiers { verifier-id: (get verifier-id verifier-data) })
    none
  )
)

(define-read-only (get-material-transition-count (old-material uint) (new-material uint))
  (default-to u0 (get count (map-get? material-replacement-counts { old-material: old-material, new-material: new-material })))
)

(define-read-only (get-total-replacements)
  (var-get replacement-counter)
)

(define-read-only (get-contractor-stats (contractor principal))
  (map-get? contractor-stats { contractor: contractor })
)

(define-read-only (is-replacement-verified (replacement-id uint))
  (match (map-get? replacements { replacement-id: replacement-id })
    replacement (ok (get verified replacement))
    ERR-REPLACEMENT-NOT-FOUND
  )
)

(define-read-only (is-lead-replacement (replacement-id uint))
  (match (map-get? replacements { replacement-id: replacement-id })
    replacement (ok (is-eq (get old-material replacement) MATERIAL-LEAD))
    ERR-REPLACEMENT-NOT-FOUND
  )
)

(define-read-only (get-replacement-materials (replacement-id uint))
  (match (map-get? replacements { replacement-id: replacement-id })
    replacement (ok {
      old-material: (get old-material replacement),
      new-material: (get new-material replacement),
      diameter-inches: (get diameter-inches replacement)
    })
    ERR-REPLACEMENT-NOT-FOUND
  )
)
