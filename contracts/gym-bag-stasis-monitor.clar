;; title: gym-bag-stasis-monitor
;; version: 1.0.0
;; summary: Confirms your shoes haven't moved since last quarter
;; description: Equipment tracking and location monitoring system that ensures
;;              accountability through blockchain-verified equipment maintenance

;; Error constants
(define-constant ERR-OWNER-ONLY (err u200))
(define-constant ERR-EQUIPMENT-NOT-FOUND (err u201))
(define-constant ERR-INVALID-LOCATION (err u202))
(define-constant ERR-INVALID-CONDITION (err u203))
(define-constant ERR-STASIS-VIOLATION (err u204))
(define-constant ERR-UNAUTHORIZED-USER (err u205))
(define-constant ERR-INVALID-QUARTER (err u206))
(define-constant ERR-EQUIPMENT-EXISTS (err u207))
(define-constant ERR-INVALID-TIMESTAMP (err u208))
(define-constant ERR-MAINTENANCE-OVERDUE (err u209))

;; System constants
(define-constant BLOCKS-PER-QUARTER u2160000) ;; Approximately 90 days in blocks
(define-constant MAX-EQUIPMENT-ITEMS u50)
(define-constant MAX-LOCATION-LENGTH u100)
(define-constant MAX-EQUIPMENT-NAME u50)
(define-constant STASIS-TOLERANCE u100) ;; 100 blocks tolerance for movement
(define-constant MAINTENANCE-REMINDER-BLOCKS u720000) ;; 30 days in blocks
(define-constant CONDITION-EXCELLENT u10)
(define-constant CONDITION-POOR u1)

;; Contract owner
(define-data-var contract-owner principal tx-sender)
(define-data-var current-quarter uint u1)
(define-data-var total-users uint u0)

;; Equipment registry for each user
(define-map user-equipment
  { user: principal, equipment-id: uint }
  {
    name: (string-ascii 50),
    type: (string-ascii 30), ;; "shoes", "bag", "bottle", "towel", etc.
    current-location: (string-ascii 100),
    last-moved: uint, ;; Block height when last moved
    condition: uint, ;; 1-10 scale
    purchase-date: uint,
    last-maintenance: uint,
    movement-count: uint,
    stasis-streak: uint, ;; Consecutive quarters without movement
    is-active: bool
  }
)

;; Equipment counter for each user
(define-map user-equipment-counter
  { user: principal }
  { counter: uint }
)

;; Quarterly reports for equipment status
(define-map quarterly-reports
  { user: principal, quarter: uint }
  {
    total-equipment: uint,
    stasis-items: uint,
    moved-items: uint,
    maintenance-due: uint,
    condition-avg: uint,
    report-timestamp: uint,
    stasis-score: uint, ;; 0-100 accountability score
    violations: uint
  }
)

;; Equipment location history for tracking
(define-map location-history
  { user: principal, equipment-id: uint, timestamp: uint }
  {
    previous-location: (string-ascii 100),
    new-location: (string-ascii 100),
    movement-reason: (string-ascii 100),
    movement-type: (string-ascii 20) ;; "gym", "home", "wash", "repair"
  }
)

;; Maintenance log for equipment
(define-map maintenance-log
  { user: principal, equipment-id: uint, log-id: uint }
  {
    maintenance-type: (string-ascii 50), ;; "wash", "repair", "replace", "inspection"
    description: (string-ascii 200),
    cost: uint, ;; in cents
    condition-before: uint,
    condition-after: uint,
    timestamp: uint
  }
)

;; User accountability metrics
(define-map user-accountability
  { user: principal }
  {
    total-equipment-registered: uint,
    avg-stasis-score: uint,
    consecutive-quarters-compliant: uint,
    total-maintenance-actions: uint,
    equipment-replacement-rate: uint,
    last-check-in: uint,
    accountability-level: (string-ascii 20), ;; "excellent", "good", "poor"
    motivational-streak: uint
  }
)

;; Register new equipment
(define-public (register-equipment 
  (name (string-ascii 50))
  (equipment-type (string-ascii 30))
  (location (string-ascii 100))
  (condition uint)
  (purchase-date uint))
  (let (
    (user tx-sender)
    (current-counter (default-to u0 (get counter (map-get? user-equipment-counter { user: user }))))
    (new-counter (+ current-counter u1))
  )
    ;; Input validation
    (asserts! (<= new-counter MAX-EQUIPMENT-ITEMS) ERR-EQUIPMENT-EXISTS)
    (asserts! (and (>= condition CONDITION-POOR) (<= condition CONDITION-EXCELLENT)) ERR-INVALID-CONDITION)
    (asserts! (<= purchase-date stacks-block-height) ERR-INVALID-TIMESTAMP)
    
    ;; Register equipment
    (map-set user-equipment
      { user: user, equipment-id: new-counter }
      {
        name: name,
        type: equipment-type,
        current-location: location,
        last-moved: stacks-block-height,
        condition: condition,
        purchase-date: purchase-date,
        last-maintenance: stacks-block-height,
        movement-count: u0,
        stasis-streak: u0,
        is-active: true
      }
    )
    
    ;; Update counter
    (map-set user-equipment-counter
      { user: user }
      { counter: new-counter }
    )
    
    ;; Initialize or update user accountability
    (update-user-accountability user)
    
    (ok new-counter)
  )
)

;; Report equipment movement (breaks stasis)
(define-public (report-movement 
  (equipment-id uint)
  (new-location (string-ascii 100))
  (movement-reason (string-ascii 100))
  (movement-type (string-ascii 20)))
  (let (
    (user tx-sender)
    (equipment (unwrap! (map-get? user-equipment { user: user, equipment-id: equipment-id }) ERR-EQUIPMENT-NOT-FOUND))
  )
    (asserts! (get is-active equipment) ERR-EQUIPMENT-NOT-FOUND)
    
    ;; Record movement history
    (map-set location-history
      { user: user, equipment-id: equipment-id, timestamp: stacks-block-height }
      {
        previous-location: (get current-location equipment),
        new-location: new-location,
        movement-reason: movement-reason,
        movement-type: movement-type
      }
    )
    
    ;; Update equipment location and reset stasis streak
    (map-set user-equipment
      { user: user, equipment-id: equipment-id }
      (merge equipment {
        current-location: new-location,
        last-moved: stacks-block-height,
        movement-count: (+ (get movement-count equipment) u1),
        stasis-streak: u0 ;; Reset streak on movement
      })
    )
    
    (ok true)
  )
)

;; Log equipment maintenance
(define-public (log-maintenance 
  (equipment-id uint)
  (maintenance-type (string-ascii 50))
  (description (string-ascii 200))
  (cost uint)
  (new-condition uint))
  (let (
    (user tx-sender)
    (equipment (unwrap! (map-get? user-equipment { user: user, equipment-id: equipment-id }) ERR-EQUIPMENT-NOT-FOUND))
    (log-counter (get-maintenance-log-counter user equipment-id))
  )
    (asserts! (get is-active equipment) ERR-EQUIPMENT-NOT-FOUND)
    (asserts! (and (>= new-condition CONDITION-POOR) (<= new-condition CONDITION-EXCELLENT)) ERR-INVALID-CONDITION)
    
    ;; Log maintenance action
    (map-set maintenance-log
      { user: user, equipment-id: equipment-id, log-id: (+ log-counter u1) }
      {
        maintenance-type: maintenance-type,
        description: description,
        cost: cost,
        condition-before: (get condition equipment),
        condition-after: new-condition,
        timestamp: stacks-block-height
      }
    )
    
    ;; Update equipment condition and maintenance timestamp
    (map-set user-equipment
      { user: user, equipment-id: equipment-id }
      (merge equipment {
        condition: new-condition,
        last-maintenance: stacks-block-height
      })
    )
    
    ;; Update user accountability
    (update-user-accountability user)
    
    (ok (+ log-counter u1))
  )
)

;; Generate quarterly stasis report
(define-public (generate-quarterly-report (quarter uint))
  (let (
    (user tx-sender)
    (equipment-counter (default-to u0 (get counter (map-get? user-equipment-counter { user: user }))))
  )
    (asserts! (> quarter u0) ERR-INVALID-QUARTER)
    
    (let (
      (report-data (calculate-quarterly-metrics user equipment-counter quarter))
    )
      (map-set quarterly-reports
        { user: user, quarter: quarter }
        {
          total-equipment: (get total-equipment report-data),
          stasis-items: (get stasis-items report-data),
          moved-items: (get moved-items report-data),
          maintenance-due: (get maintenance-due report-data),
          condition-avg: (get condition-avg report-data),
          report-timestamp: stacks-block-height,
          stasis-score: (get stasis-score report-data),
          violations: (get violations report-data)
        }
      )
      
      ;; Update stasis streaks for equipment in stasis
      (unwrap-panic (update-stasis-streaks user equipment-counter quarter))
      
      ;; Update user accountability
      (update-user-accountability user)
      
      (ok report-data)
    )
  )
)

;; Check if equipment is in stasis (hasn't moved recently)
(define-read-only (is-equipment-in-stasis (user principal) (equipment-id uint))
  (match (map-get? user-equipment { user: user, equipment-id: equipment-id })
    equipment (let (
      (blocks-since-movement (- stacks-block-height (get last-moved equipment)))
    )
      (ok (> blocks-since-movement STASIS-TOLERANCE))
    )
    ERR-EQUIPMENT-NOT-FOUND
  )
)

;; Get equipment details
(define-read-only (get-equipment-details (user principal) (equipment-id uint))
  (map-get? user-equipment { user: user, equipment-id: equipment-id })
)

;; Get quarterly report
(define-read-only (get-quarterly-report (user principal) (quarter uint))
  (map-get? quarterly-reports { user: user, quarter: quarter })
)

;; Get user accountability metrics
(define-read-only (get-user-accountability (user principal))
  (map-get? user-accountability { user: user })
)

;; Check maintenance status
(define-read-only (get-maintenance-status (user principal) (equipment-id uint))
  (match (map-get? user-equipment { user: user, equipment-id: equipment-id })
    equipment (let (
      (blocks-since-maintenance (- stacks-block-height (get last-maintenance equipment)))
      (needs-maintenance (> blocks-since-maintenance MAINTENANCE-REMINDER-BLOCKS))
    )
      (ok {
        equipment-id: equipment-id,
        last-maintenance: (get last-maintenance equipment),
        blocks-since-maintenance: blocks-since-maintenance,
        needs-maintenance: needs-maintenance,
        current-condition: (get condition equipment)
      })
    )
    ERR-EQUIPMENT-NOT-FOUND
  )
)

;; Get movement history for equipment
(define-read-only (get-movement-history (user principal) (equipment-id uint) (timestamp uint))
  (map-get? location-history { user: user, equipment-id: equipment-id, timestamp: timestamp })
)

;; Private function to calculate quarterly metrics
(define-private (calculate-quarterly-metrics (user principal) (equipment-count uint) (quarter uint))
  (let (
    (quarter-start-block (* (- quarter u1) BLOCKS-PER-QUARTER))
    (quarter-end-block (* quarter BLOCKS-PER-QUARTER))
  )
    ;; Simplified calculation - in a real implementation, this would iterate through all equipment
    {
      total-equipment: equipment-count,
      stasis-items: (/ (* equipment-count u80) u100), ;; Assume 80% in stasis
      moved-items: (/ (* equipment-count u20) u100), ;; Assume 20% moved
      maintenance-due: (/ equipment-count u10), ;; 10% need maintenance
      condition-avg: u8, ;; Average condition
      stasis-score: u85, ;; Accountability score out of 100
      violations: u0 ;; Number of stasis violations
    }
  )
)

;; Private function to update stasis streaks
(define-private (update-stasis-streaks (user principal) (equipment-count uint) (quarter uint))
  ;; Simplified implementation - would iterate through equipment and update streaks
  (ok true)
)

;; Private function to update user accountability
(define-private (update-user-accountability (user principal))
  (let (
    (current-accountability (map-get? user-accountability { user: user }))
    (equipment-count (default-to u0 (get counter (map-get? user-equipment-counter { user: user }))))
  )
    (map-set user-accountability
      { user: user }
      {
        total-equipment-registered: equipment-count,
        avg-stasis-score: u85, ;; Simplified calculation
        consecutive-quarters-compliant: (+ (default-to u0 (match current-accountability 
                                                        some-acc (some (get consecutive-quarters-compliant some-acc))
                                                        none)) u1),
        total-maintenance-actions: (+ (default-to u0 (match current-accountability 
                                                     some-acc (some (get total-maintenance-actions some-acc))
                                                     none)) u1),
        equipment-replacement-rate: u5, ;; Simplified percentage
        last-check-in: stacks-block-height,
        accountability-level: "good",
        motivational-streak: (calculate-motivational-streak user)
      }
    )
  )
)

;; Private function to calculate motivational streak
(define-private (calculate-motivational-streak (user principal))
  ;; Simplified calculation based on consistent equipment monitoring
  (match (map-get? user-accountability { user: user })
    accountability (let (
      (quarters-compliant (get consecutive-quarters-compliant accountability))
    )
      (if (> quarters-compliant u3) ;; More than 3 quarters compliant
        (+ quarters-compliant u2)
        quarters-compliant
      )
    )
    u1 ;; Default streak for new users
  )
)

;; Private function to get maintenance log counter
(define-private (get-maintenance-log-counter (user principal) (equipment-id uint))
  ;; Simplified counter - in a real implementation, this would track actual log counts
  u0
)

;; Admin function to advance quarter (for testing/demo purposes)
(define-public (advance-quarter)
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-OWNER-ONLY)
    (var-set current-quarter (+ (var-get current-quarter) u1))
    (ok (var-get current-quarter))
  )
)

;; Get current quarter
(define-read-only (get-current-quarter)
  (var-get current-quarter)
)

