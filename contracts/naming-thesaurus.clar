;; Naming Thesaurus Contract
;; Rotates variable names every sprint for freshness
;; Ensures code stays fresh through systematic name rotation

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-sprint (err u103))
(define-constant err-rotation-not-due (err u104))
(define-constant err-invalid-name (err u105))

;; Data Variables
(define-data-var current-sprint uint u0)
(define-data-var sprint-duration uint u14) ;; 14 blocks per sprint
(define-data-var last-rotation-block uint u0)
(define-data-var total-rotations uint u0)
(define-data-var active-names uint u0)

;; Data Maps
(define-map variable-names
  { variable-id: uint }
  {
    original-name: (string-ascii 50),
    current-name: (string-ascii 50),
    rotation-count: uint,
    last-rotated-sprint: uint,
    created-at: uint
  }
)

(define-map name-history
  { variable-id: uint, sprint: uint }
  {
    name: (string-ascii 50),
    rotated-at: uint
  }
)

(define-map sprint-rotation-stats
  { sprint: uint }
  {
    rotations-performed: uint,
    variables-affected: uint
  }
)

(define-map name-freshness-score
  { variable-id: uint }
  {
    freshness-level: uint,
    last-updated: uint
  }
)

;; Private Functions
(define-private (calculate-freshness (rotation-count uint) (sprints-since-rotation uint))
  (if (<= sprints-since-rotation u0)
    u100
    (if (>= sprints-since-rotation u3)
      u0
      (- u100 (* sprints-since-rotation u30))
    )
  )
)

(define-private (is-rotation-due (last-sprint uint))
  (>= (var-get current-sprint) (+ last-sprint u1))
)

(define-private (validate-name (name (string-ascii 50)))
  (and
    (> (len name) u0)
    (<= (len name) u50)
  )
)

;; Read-Only Functions
(define-read-only (get-variable-info (variable-id uint))
  (ok (map-get? variable-names { variable-id: variable-id }))
)

(define-read-only (get-name-history (variable-id uint) (sprint uint))
  (ok (map-get? name-history { variable-id: variable-id, sprint: sprint }))
)

(define-read-only (get-current-sprint)
  (ok (var-get current-sprint))
)

(define-read-only (get-sprint-stats (sprint uint))
  (ok (map-get? sprint-rotation-stats { sprint: sprint }))
)

(define-read-only (get-freshness-score (variable-id uint))
  (match (map-get? variable-names { variable-id: variable-id })
    var-info
      (let
        (
          (sprints-since (- (var-get current-sprint) (get last-rotated-sprint var-info)))
          (freshness (calculate-freshness (get rotation-count var-info) sprints-since))
        )
        (ok freshness)
      )
    (err err-not-found)
  )
)

(define-read-only (get-rotation-stats)
  (ok {
    total-rotations: (var-get total-rotations),
    current-sprint: (var-get current-sprint),
    active-names: (var-get active-names),
    last-rotation-block: (var-get last-rotation-block)
  })
)

(define-read-only (is-rotation-required (variable-id uint))
  (match (map-get? variable-names { variable-id: variable-id })
    var-info
      (ok (is-rotation-due (get last-rotated-sprint var-info)))
    (err err-not-found)
  )
)

;; Public Functions
(define-public (register-variable (variable-id uint) (original-name (string-ascii 50)))
  (begin
    (asserts! (validate-name original-name) err-invalid-name)
    (asserts! (is-none (map-get? variable-names { variable-id: variable-id })) err-already-exists)
    (map-set variable-names
      { variable-id: variable-id }
      {
        original-name: original-name,
        current-name: original-name,
        rotation-count: u0,
        last-rotated-sprint: (var-get current-sprint),
        created-at: stacks-block-height
      }
    )
    (map-set name-history
      { variable-id: variable-id, sprint: (var-get current-sprint) }
      {
        name: original-name,
        rotated-at: stacks-block-height
      }
    )
    (var-set active-names (+ (var-get active-names) u1))
    (ok true)
  )
)

(define-public (rotate-variable-name (variable-id uint) (new-name (string-ascii 50)))
  (let
    (
      (var-info (unwrap! (map-get? variable-names { variable-id: variable-id }) err-not-found))
      (current-sprint-num (var-get current-sprint))
    )
    (asserts! (validate-name new-name) err-invalid-name)
    (asserts! (is-rotation-due (get last-rotated-sprint var-info)) err-rotation-not-due)
    (map-set variable-names
      { variable-id: variable-id }
      (merge var-info {
        current-name: new-name,
        rotation-count: (+ (get rotation-count var-info) u1),
        last-rotated-sprint: current-sprint-num
      })
    )
    (map-set name-history
      { variable-id: variable-id, sprint: current-sprint-num }
      {
        name: new-name,
        rotated-at: stacks-block-height
      }
    )
    (var-set total-rotations (+ (var-get total-rotations) u1))
    (var-set last-rotation-block stacks-block-height)
    (ok true)
  )
)

(define-public (advance-sprint)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set current-sprint (+ (var-get current-sprint) u1))
    (ok (var-get current-sprint))
  )
)

(define-public (update-sprint-duration (new-duration uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-duration u0) err-invalid-sprint)
    (var-set sprint-duration new-duration)
    (ok true)
  )
)

(define-public (update-freshness-score (variable-id uint))
  (let
    (
      (var-info (unwrap! (map-get? variable-names { variable-id: variable-id }) err-not-found))
      (sprints-since (- (var-get current-sprint) (get last-rotated-sprint var-info)))
      (freshness (calculate-freshness (get rotation-count var-info) sprints-since))
    )
    (map-set name-freshness-score
      { variable-id: variable-id }
      {
        freshness-level: freshness,
        last-updated: stacks-block-height
      }
    )
    (ok freshness)
  )
)

;; title: naming-thesaurus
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

