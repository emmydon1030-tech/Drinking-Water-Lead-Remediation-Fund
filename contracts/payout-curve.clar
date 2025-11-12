;; title: payout-curve
;; version: 1.0.0
;; summary: Bonuses for high-risk schools/childcare and percentile reductions
;; description: Calculates outcome-based payments with enhanced rewards for priority facilities and graduated reduction tiers

;; constants
(define-constant ERR-NOT-AUTHORIZED (err u300))
(define-constant ERR-PAYOUT-NOT-FOUND (err u301))
(define-constant ERR-FACILITY-EXISTS (err u302))
(define-constant ERR-INVALID-PERCENTILE (err u303))
(define-constant ERR-INVALID-REDUCTION (err u304))
(define-constant ERR-ALREADY-CLAIMED (err u305))
(define-constant ERR-INSUFFICIENT-FUNDS (err u306))
(define-constant ERR-INVALID-FACILITY-TYPE (err u307))

(define-constant CONTRACT-OWNER tx-sender)

;; Facility types
(define-constant FACILITY-SCHOOL u1)
(define-constant FACILITY-CHILDCARE u2)
(define-constant FACILITY-RESIDENTIAL u3)
(define-constant FACILITY-COMMERCIAL u4)
(define-constant FACILITY-HOSPITAL u5)

;; Base payout amounts in microstacks
(define-constant BASE-PAYOUT u1000000) ;; 1 STX
(define-constant TIER-1-PAYOUT u2000000) ;; 2 STX
(define-constant TIER-2-PAYOUT u5000000) ;; 5 STX
(define-constant TIER-3-PAYOUT u10000000) ;; 10 STX

;; Multipliers (expressed as percentages for calculation)
(define-constant SCHOOL-MULTIPLIER u200) ;; 2x
(define-constant CHILDCARE-MULTIPLIER u200) ;; 2x
(define-constant HOSPITAL-MULTIPLIER u150) ;; 1.5x
(define-constant HIGH-REDUCTION-BONUS u150) ;; 1.5x for >75% reduction

;; Percentile thresholds
(define-constant PERCENTILE-75 u75)
(define-constant PERCENTILE-90 u90)
(define-constant PERCENTILE-95 u95)

;; data vars
(define-data-var payout-counter uint u0)
(define-data-var total-disbursed uint u0)
(define-data-var fund-balance uint u0)

;; data maps
(define-map facilities
  { facility-id: uint }
  {
    owner: principal,
    facility-type: uint,
    facility-name: (string-ascii 100),
    location-hash: (buff 32),
    registered-date: uint,
    priority: bool
  }
)

(define-map payouts
  { payout-id: uint }
  {
    facility-id: uint,
    recipient: principal,
    baseline-lead-ppb: uint,
    current-lead-ppb: uint,
    reduction-percentage: uint,
    percentile-rank: uint,
    base-amount: uint,
    bonus-amount: uint,
    total-amount: uint,
    claimed: bool,
    calculation-date: uint,
    claim-date: uint
  }
)

(define-map facility-payouts
  { facility-id: uint, payout-id: uint }
  { exists: bool }
)

(define-map recipient-total-earnings
  { recipient: principal }
  { total-earned: uint, payouts-received: uint }
)

(define-map percentile-bonus-counts
  { percentile: uint }
  { count: uint }
)

;; private functions
(define-private (is-valid-facility-type (ftype uint))
  (and (>= ftype FACILITY-SCHOOL) (<= ftype FACILITY-HOSPITAL))
)

(define-private (is-priority-facility (ftype uint))
  (or (is-eq ftype FACILITY-SCHOOL) (is-eq ftype FACILITY-CHILDCARE) (is-eq ftype FACILITY-HOSPITAL))
)

(define-private (get-facility-multiplier (ftype uint))
  (if (is-eq ftype FACILITY-SCHOOL)
    SCHOOL-MULTIPLIER
    (if (is-eq ftype FACILITY-CHILDCARE)
      CHILDCARE-MULTIPLIER
      (if (is-eq ftype FACILITY-HOSPITAL)
        HOSPITAL-MULTIPLIER
        u100
      )
    )
  )
)

(define-private (calculate-reduction-percentage (baseline uint) (current uint))
  (if (is-eq baseline u0)
    u0
    (/ (* (- baseline current) u100) baseline)
  )
)

(define-private (get-base-payout-by-percentile (percentile uint))
  (if (>= percentile PERCENTILE-95)
    TIER-3-PAYOUT
    (if (>= percentile PERCENTILE-90)
      TIER-2-PAYOUT
      (if (>= percentile PERCENTILE-75)
        TIER-1-PAYOUT
        BASE-PAYOUT
      )
    )
  )
)

(define-private (calculate-bonus (base-amount uint) (reduction-pct uint) (facility-mult uint))
  (let
    (
      (facility-bonus (/ (* base-amount facility-mult) u100))
      (reduction-bonus (if (>= reduction-pct PERCENTILE-75)
        (/ (* base-amount HIGH-REDUCTION-BONUS) u100)
        u0
      ))
    )
    (+ (- facility-bonus base-amount) reduction-bonus)
  )
)

(define-private (update-recipient-earnings (recipient principal) (amount uint))
  (let
    (
      (current-earnings (default-to
        { total-earned: u0, payouts-received: u0 }
        (map-get? recipient-total-earnings { recipient: recipient })
      ))
    )
    (map-set recipient-total-earnings
      { recipient: recipient }
      {
        total-earned: (+ (get total-earned current-earnings) amount),
        payouts-received: (+ (get payouts-received current-earnings) u1)
      }
    )
  )
)

;; public functions
(define-public (register-facility (facility-type uint) (facility-name (string-ascii 100)) (location-hash (buff 32)))
  (let
    (
      (new-facility-id (+ (var-get payout-counter) u1))
    )
    (asserts! (is-valid-facility-type facility-type) ERR-INVALID-FACILITY-TYPE)
    (map-set facilities
      { facility-id: new-facility-id }
      {
        owner: tx-sender,
        facility-type: facility-type,
        facility-name: facility-name,
        location-hash: location-hash,
        registered-date: stacks-block-height,
        priority: (is-priority-facility facility-type)
      }
    )
    (var-set payout-counter new-facility-id)
    (ok new-facility-id)
  )
)

(define-public (calculate-payout
    (facility-id uint)
    (baseline-lead uint)
    (current-lead uint)
    (percentile uint))
  (let
    (
      (facility (unwrap! (map-get? facilities { facility-id: facility-id }) ERR-PAYOUT-NOT-FOUND))
      (reduction-pct (calculate-reduction-percentage baseline-lead current-lead))
      (base-amount (get-base-payout-by-percentile percentile))
      (facility-mult (get-facility-multiplier (get facility-type facility)))
      (bonus-amount (calculate-bonus base-amount reduction-pct facility-mult))
      (total-amount (+ base-amount bonus-amount))
      (new-payout-id (+ (var-get payout-counter) u1))
    )
    (asserts! (is-eq tx-sender (get owner facility)) ERR-NOT-AUTHORIZED)
    (asserts! (<= percentile u100) ERR-INVALID-PERCENTILE)
    (asserts! (< current-lead baseline-lead) ERR-INVALID-REDUCTION)
    (map-set payouts
      { payout-id: new-payout-id }
      {
        facility-id: facility-id,
        recipient: tx-sender,
        baseline-lead-ppb: baseline-lead,
        current-lead-ppb: current-lead,
        reduction-percentage: reduction-pct,
        percentile-rank: percentile,
        base-amount: base-amount,
        bonus-amount: bonus-amount,
        total-amount: total-amount,
        claimed: false,
        calculation-date: stacks-block-height,
        claim-date: u0
      }
    )
    (map-set facility-payouts { facility-id: facility-id, payout-id: new-payout-id } { exists: true })
    (var-set payout-counter new-payout-id)
    (ok { payout-id: new-payout-id, total-amount: total-amount })
  )
)

(define-public (claim-payout (payout-id uint))
  (let
    (
      (payout (unwrap! (map-get? payouts { payout-id: payout-id }) ERR-PAYOUT-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get recipient payout)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get claimed payout)) ERR-ALREADY-CLAIMED)
    (map-set payouts
      { payout-id: payout-id }
      (merge payout { claimed: true, claim-date: stacks-block-height })
    )
    (update-recipient-earnings tx-sender (get total-amount payout))
    (var-set total-disbursed (+ (var-get total-disbursed) (get total-amount payout)))
    (ok (get total-amount payout))
  )
)

;; read only functions
(define-read-only (get-facility (facility-id uint))
  (map-get? facilities { facility-id: facility-id })
)

(define-read-only (get-payout (payout-id uint))
  (map-get? payouts { payout-id: payout-id })
)

(define-read-only (get-recipient-earnings (recipient principal))
  (map-get? recipient-total-earnings { recipient: recipient })
)

(define-read-only (get-total-disbursed)
  (var-get total-disbursed)
)

(define-read-only (is-priority-facility-check (facility-id uint))
  (match (map-get? facilities { facility-id: facility-id })
    facility (ok (get priority facility))
    ERR-PAYOUT-NOT-FOUND
  )
)

(define-read-only (estimate-payout (facility-type uint) (baseline uint) (current uint) (percentile uint))
  (let
    (
      (reduction-pct (calculate-reduction-percentage baseline current))
      (base-amount (get-base-payout-by-percentile percentile))
      (facility-mult (get-facility-multiplier facility-type))
      (bonus-amount (calculate-bonus base-amount reduction-pct facility-mult))
    )
    (ok {
      base-amount: base-amount,
      bonus-amount: bonus-amount,
      total-amount: (+ base-amount bonus-amount),
      reduction-percentage: reduction-pct
    })
  )
)

(define-read-only (get-payout-details (payout-id uint))
  (match (map-get? payouts { payout-id: payout-id })
    payout (ok {
      total-amount: (get total-amount payout),
      reduction-percentage: (get reduction-percentage payout),
      claimed: (get claimed payout)
    })
    ERR-PAYOUT-NOT-FOUND
  )
)
