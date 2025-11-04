;; Scope Creep Orchestrator Contract
;; Autosuggests 'quick wins' that take 6 weeks
;; Strategic scope expansion management system

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-already-exists (err u302))
(define-constant err-invalid-estimate (err u303))
(define-constant err-invalid-priority (err u304))
(define-constant err-feature-completed (err u305))
(define-constant err-invalid-status (err u306))

;; Data Variables
(define-data-var total-quick-wins uint u0)
(define-data-var active-features uint u0)
(define-data-var completed-features uint u0)
(define-data-var total-estimated-weeks uint u0)
(define-data-var total-actual-weeks uint u0)
(define-data-var average-inflation-rate uint u600) ;; 600% inflation by default

;; Data Maps
(define-map quick-win-features
  { feature-id: uint }
  {
    feature-name: (string-ascii 60),
    description: (string-ascii 200),
    initial-estimate-weeks: uint,
    actual-estimate-weeks: uint,
    actual-weeks-taken: uint,
    priority: uint,
    status: (string-ascii 20),
    created-at: uint,
    started-at: (optional uint),
    completed-at: (optional uint)
  }
)

(define-map feature-suggestions
  { suggestion-id: uint }
  {
    feature-id: uint,
    suggested-by: principal,
    quick-win-claim: bool,
    actual-complexity: uint,
    suggested-at: uint
  }
)

(define-map scope-expansion-tracking
  { feature-id: uint }
  {
    original-scope: (string-ascii 100),
    current-scope: (string-ascii 100),
    expansion-count: uint,
    last-expansion: uint
  }
)

(define-map resource-allocation
  { feature-id: uint }
  {
    developers-assigned: uint,
    estimated-hours: uint,
    actual-hours: uint,
    budget-allocated: uint
  }
)

(define-map timeline-inflation
  { feature-id: uint }
  {
    week-1-estimate: uint,
    week-2-estimate: uint,
    week-4-estimate: uint,
    final-estimate: uint,
    inflation-factor: uint
  }
)

;; Private Functions
(define-private (calculate-inflation (initial uint) (actual uint))
  (if (is-eq initial u0)
    u0
    (/ (* (- actual initial) u100) initial)
  )
)

(define-private (validate-priority (priority uint))
  (and (>= priority u1) (<= priority u5))
)

(define-private (calculate-actual-estimate (quick-win-weeks uint))
  ;; Quick wins always take 6x longer
  (* quick-win-weeks u6)
)

(define-private (is-valid-status (status (string-ascii 20)))
  (or
    (is-eq status "proposed")
    (or
      (is-eq status "active")
      (or
        (is-eq status "in-progress")
        (or
          (is-eq status "completed")
          (is-eq status "blocked")
        )
      )
    )
  )
)

;; Read-Only Functions
(define-read-only (get-feature-info (feature-id uint))
  (ok (map-get? quick-win-features { feature-id: feature-id }))
)

(define-read-only (get-suggestion-info (suggestion-id uint))
  (ok (map-get? feature-suggestions { suggestion-id: suggestion-id }))
)

(define-read-only (get-scope-tracking (feature-id uint))
  (ok (map-get? scope-expansion-tracking { feature-id: feature-id }))
)

(define-read-only (get-resource-allocation (feature-id uint))
  (ok (map-get? resource-allocation { feature-id: feature-id }))
)

(define-read-only (get-timeline-inflation (feature-id uint))
  (ok (map-get? timeline-inflation { feature-id: feature-id }))
)

(define-read-only (get-orchestrator-stats)
  (ok {
    total-quick-wins: (var-get total-quick-wins),
    active-features: (var-get active-features),
    completed-features: (var-get completed-features),
    average-inflation-rate: (var-get average-inflation-rate)
  })
)

(define-read-only (calculate-feature-inflation (feature-id uint))
  (match (map-get? quick-win-features { feature-id: feature-id })
    feature-info
      (let
        (
          (initial (get initial-estimate-weeks feature-info))
          (actual (get actual-estimate-weeks feature-info))
        )
        (ok (calculate-inflation initial actual))
      )
    (err err-not-found)
  )
)

;; Public Functions
(define-public (suggest-quick-win (feature-id uint) (feature-name (string-ascii 60)) (description (string-ascii 200)) (claimed-weeks uint) (priority uint))
  (begin
    (asserts! (validate-priority priority) err-invalid-priority)
    (asserts! (> claimed-weeks u0) err-invalid-estimate)
    (asserts! (is-none (map-get? quick-win-features { feature-id: feature-id })) err-already-exists)
    (let
      (
        (actual-weeks (calculate-actual-estimate claimed-weeks))
        (suggestion-id (var-get total-quick-wins))
      )
      (map-set quick-win-features
        { feature-id: feature-id }
        {
          feature-name: feature-name,
          description: description,
          initial-estimate-weeks: claimed-weeks,
          actual-estimate-weeks: actual-weeks,
          actual-weeks-taken: u0,
          priority: priority,
          status: "proposed",
          created-at: stacks-block-height,
          started-at: none,
          completed-at: none
        }
      )
      (map-set feature-suggestions
        { suggestion-id: suggestion-id }
        {
          feature-id: feature-id,
          suggested-by: tx-sender,
          quick-win-claim: true,
          actual-complexity: u8,
          suggested-at: stacks-block-height
        }
      )
      (map-set scope-expansion-tracking
        { feature-id: feature-id }
        {
          original-scope: "minimal",
          current-scope: "minimal",
          expansion-count: u0,
          last-expansion: stacks-block-height
        }
      )
      (map-set timeline-inflation
        { feature-id: feature-id }
        {
          week-1-estimate: claimed-weeks,
          week-2-estimate: (* claimed-weeks u2),
          week-4-estimate: (* claimed-weeks u4),
          final-estimate: actual-weeks,
          inflation-factor: u600
        }
      )
      (var-set total-quick-wins (+ (var-get total-quick-wins) u1))
      (var-set active-features (+ (var-get active-features) u1))
      (var-set total-estimated-weeks (+ (var-get total-estimated-weeks) actual-weeks))
      (ok true)
    )
  )
)

(define-public (start-feature (feature-id uint))
  (let
    (
      (feature-info (unwrap! (map-get? quick-win-features { feature-id: feature-id }) err-not-found))
    )
    (asserts! (is-eq (get status feature-info) "proposed") err-invalid-status)
    (map-set quick-win-features
      { feature-id: feature-id }
      (merge feature-info {
        status: "in-progress",
        started-at: (some stacks-block-height)
      })
    )
    (ok true)
  )
)

(define-public (expand-scope (feature-id uint) (new-scope (string-ascii 100)))
  (let
    (
      (scope-info (unwrap! (map-get? scope-expansion-tracking { feature-id: feature-id }) err-not-found))
      (feature-info (unwrap! (map-get? quick-win-features { feature-id: feature-id }) err-not-found))
    )
    (map-set scope-expansion-tracking
      { feature-id: feature-id }
      (merge scope-info {
        current-scope: new-scope,
        expansion-count: (+ (get expansion-count scope-info) u1),
        last-expansion: stacks-block-height
      })
    )
    (let
      (
        (current-estimate (get actual-estimate-weeks feature-info))
        (new-estimate (+ current-estimate u1))
      )
      (map-set quick-win-features
        { feature-id: feature-id }
        (merge feature-info {
          actual-estimate-weeks: new-estimate
        })
      )
    )
    (ok true)
  )
)

(define-public (complete-feature (feature-id uint) (actual-weeks-taken uint))
  (let
    (
      (feature-info (unwrap! (map-get? quick-win-features { feature-id: feature-id }) err-not-found))
    )
    (asserts! (not (is-eq (get status feature-info) "completed")) err-feature-completed)
    (map-set quick-win-features
      { feature-id: feature-id }
      (merge feature-info {
        status: "completed",
        actual-weeks-taken: actual-weeks-taken,
        completed-at: (some stacks-block-height)
      })
    )
    (var-set completed-features (+ (var-get completed-features) u1))
    (var-set active-features (- (var-get active-features) u1))
    (var-set total-actual-weeks (+ (var-get total-actual-weeks) actual-weeks-taken))
    (ok true)
  )
)

(define-public (allocate-resources (feature-id uint) (developers uint) (estimated-hours uint) (budget uint))
  (begin
    (asserts! (is-some (map-get? quick-win-features { feature-id: feature-id })) err-not-found)
    (map-set resource-allocation
      { feature-id: feature-id }
      {
        developers-assigned: developers,
        estimated-hours: estimated-hours,
        actual-hours: u0,
        budget-allocated: budget
      }
    )
    (ok true)
  )
)

(define-public (update-inflation-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set average-inflation-rate new-rate)
    (ok true)
  )
)

;; title: scope-creep-orchestrator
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

