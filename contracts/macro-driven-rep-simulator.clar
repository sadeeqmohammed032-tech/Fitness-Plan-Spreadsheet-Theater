;; title: macro-driven-rep-simulator
;; version: 1.0.0
;; summary: Calculates hypothetical PRs using confidence intervals instead of dumbbells
;; description: Advanced fitness tracking system that uses statistical modeling 
;;              to predict workout performance and calculate confidence intervals

;; Error constants
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-INVALID-WEIGHT (err u101))
(define-constant ERR-INVALID-REPS (err u102))
(define-constant ERR-INVALID-RPE (err u103))
(define-constant ERR-WORKOUT-NOT-FOUND (err u104))
(define-constant ERR-INSUFFICIENT-DATA (err u105))
(define-constant ERR-INVALID-CONFIDENCE (err u106))
(define-constant ERR-INVALID-MACROS (err u107))
(define-constant ERR-USER-NOT-FOUND (err u108))

;; Constants for calculations
(define-constant MAX-WEIGHT u1000)
(define-constant MAX-REPS u100)
(define-constant MAX-RPE u10)
(define-constant MIN-WORKOUTS-FOR-PREDICTION u5)
(define-constant CONFIDENCE-MULTIPLIER u196) ;; Represents 1.96 * 100 for 95% confidence
(define-constant MACRO-WEIGHT-FACTOR u120) ;; 1.2 * 100
(define-constant BASE-PROGRESSION u105) ;; 1.05 * 100 for 5% progression

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; User tracking
(define-map user-profiles 
  { user: principal }
  {
    total-workouts: uint,
    avg-weight: uint,
    avg-reps: uint,
    avg-rpe: uint,
    personal-record: uint,
    confidence-level: uint,
    macro-protein: uint,
    macro-carbs: uint,
    macro-fat: uint,
    last-updated: uint
  }
)

;; Individual workout records
(define-map workout-records
  { user: principal, workout-id: uint }
  {
    weight: uint,
    reps: uint,
    rpe: uint, ;; Rate of Perceived Exertion (1-10)
    exercise-type: (string-ascii 50),
    timestamp: uint,
    macro-protein: uint,
    macro-carbs: uint,
    macro-fat: uint,
    recovery-hours: uint
  }
)

;; Workout counter for each user
(define-map user-workout-counter
  { user: principal }
  { counter: uint }
)

;; Statistical data for predictions
(define-map user-statistics
  { user: principal }
  {
    variance: uint,
    standard-deviation: uint,
    trend-slope: uint,
    prediction-accuracy: uint,
    last-calculation: uint
  }
)

;; Macro performance correlation
(define-map macro-performance
  { user: principal }
  {
    protein-correlation: uint,
    carb-correlation: uint,
    fat-correlation: uint,
    optimal-protein: uint,
    optimal-carbs: uint,
    optimal-fat: uint
  }
)

;; Public function to log a workout
(define-public (log-workout 
  (weight uint) 
  (reps uint) 
  (rpe uint) 
  (exercise-type (string-ascii 50))
  (protein uint)
  (carbs uint)
  (fat uint)
  (recovery-hours uint))
  (let (
    (user tx-sender)
    (current-counter (default-to u0 (get counter (map-get? user-workout-counter { user: user }))))
    (new-counter (+ current-counter u1))
  )
    ;; Input validation
    (asserts! (<= weight MAX-WEIGHT) ERR-INVALID-WEIGHT)
    (asserts! (and (> reps u0) (<= reps MAX-REPS)) ERR-INVALID-REPS)
    (asserts! (and (> rpe u0) (<= rpe MAX-RPE)) ERR-INVALID-RPE)
    (asserts! (< protein u500) ERR-INVALID-MACROS) ;; Max 500g protein
    (asserts! (< carbs u1000) ERR-INVALID-MACROS) ;; Max 1000g carbs
    (asserts! (< fat u200) ERR-INVALID-MACROS) ;; Max 200g fat
    
    ;; Store workout record
    (map-set workout-records
      { user: user, workout-id: new-counter }
      {
        weight: weight,
        reps: reps,
        rpe: rpe,
        exercise-type: exercise-type,
        timestamp: stacks-block-height,
        macro-protein: protein,
        macro-carbs: carbs,
        macro-fat: fat,
        recovery-hours: recovery-hours
      }
    )
    
    ;; Update workout counter
    (map-set user-workout-counter
      { user: user }
      { counter: new-counter }
    )
    
    ;; Update user profile
    (update-user-profile user weight reps rpe protein carbs fat)
    
    (ok new-counter)
  )
)

;; Calculate and predict 1RM with confidence intervals
(define-public (calculate-predicted-1rm (user principal) (confidence-level uint))
  (let (
    (profile (unwrap! (map-get? user-profiles { user: user }) ERR-USER-NOT-FOUND))
    (stats (map-get? user-statistics { user: user }))
    (workout-count (get total-workouts profile))
  )
    (asserts! (>= workout-count MIN-WORKOUTS-FOR-PREDICTION) ERR-INSUFFICIENT-DATA)
    (asserts! (and (>= confidence-level u90) (<= confidence-level u99)) ERR-INVALID-CONFIDENCE)
    
    (let (
      (avg-weight (get avg-weight profile))
      (avg-reps (get avg-reps profile))
      (avg-rpe (get avg-rpe profile))
      ;; Brzycki formula adaptation: 1RM = weight / (1.0278 - (0.0278 * reps))
      (base-1rm (/ (* avg-weight u10278) (- u10278 (* u278 avg-reps))))
      ;; RPE adjustment: higher RPE means closer to actual max
      (rpe-adjusted-1rm (/ (* base-1rm (* avg-rpe u10)) u100))
      ;; Macro adjustment based on nutrition
      (macro-factor (calculate-macro-factor user))
      (predicted-1rm (/ (* rpe-adjusted-1rm macro-factor) u100))
      ;; Calculate confidence interval
      (std-dev (default-to u50 (match stats some-stats (some (get standard-deviation some-stats)) none)))
      (margin-error (/ (* std-dev CONFIDENCE-MULTIPLIER) u100))
      (lower-bound (- predicted-1rm margin-error))
      (upper-bound (+ predicted-1rm margin-error))
    )
      ;; Update statistics
      (map-set user-statistics
        { user: user }
        {
          variance: (pow std-dev u2),
          standard-deviation: std-dev,
          trend-slope: (calculate-trend-slope user),
          prediction-accuracy: (calculate-prediction-accuracy user predicted-1rm),
          last-calculation: stacks-block-height
        }
      )
      
      (ok {
        predicted-1rm: predicted-1rm,
        confidence-level: confidence-level,
        lower-bound: lower-bound,
        upper-bound: upper-bound,
        macro-factor: macro-factor,
        data-points: workout-count
      })
    )
  )
)

;; Get optimal macro recommendations based on performance
(define-read-only (get-macro-recommendations (user principal))
  (match (map-get? macro-performance { user: user })
    macro-data (ok {
      optimal-protein: (get optimal-protein macro-data),
      optimal-carbs: (get optimal-carbs macro-data),
      optimal-fat: (get optimal-fat macro-data),
      protein-correlation: (get protein-correlation macro-data),
      carb-correlation: (get carb-correlation macro-data),
      fat-correlation: (get fat-correlation macro-data)
    })
    ERR-USER-NOT-FOUND
  )
)

;; Calculate progressive overload recommendation
(define-read-only (calculate-progressive-overload (user principal))
  (match (map-get? user-profiles { user: user })
    profile (let (
      (current-avg-weight (get avg-weight profile))
      (trend-slope (default-to u100 (match (map-get? user-statistics { user: user }) 
                                     some-stats (some (get trend-slope some-stats)) 
                                     none)))
      (progression-rate (/ (* BASE-PROGRESSION trend-slope) u10000))
      (recommended-weight (+ current-avg-weight (/ (* current-avg-weight progression-rate) u100)))
    )
      (ok {
        current-weight: current-avg-weight,
        recommended-weight: recommended-weight,
        progression-rate: progression-rate,
        trend-slope: trend-slope
      })
    )
    ERR-USER-NOT-FOUND
  )
)

;; Get user profile information
(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles { user: user })
)

;; Get workout record
(define-read-only (get-workout-record (user principal) (workout-id uint))
  (map-get? workout-records { user: user, workout-id: workout-id })
)

;; Get user statistics
(define-read-only (get-user-statistics (user principal))
  (map-get? user-statistics { user: user })
)

;; Private function to update user profile
(define-private (update-user-profile (user principal) (weight uint) (reps uint) (rpe uint) (protein uint) (carbs uint) (fat uint))
  (let (
    (current-profile (default-to 
      {
        total-workouts: u0,
        avg-weight: weight,
        avg-reps: reps,
        avg-rpe: rpe,
        personal-record: weight,
        confidence-level: u95,
        macro-protein: protein,
        macro-carbs: carbs,
        macro-fat: fat,
        last-updated: stacks-block-height
      }
      (map-get? user-profiles { user: user })
    ))
    (total-workouts (+ (get total-workouts current-profile) u1))
    (new-avg-weight (/ (+ (* (get avg-weight current-profile) (get total-workouts current-profile)) weight) total-workouts))
    (new-avg-reps (/ (+ (* (get avg-reps current-profile) (get total-workouts current-profile)) reps) total-workouts))
    (new-avg-rpe (/ (+ (* (get avg-rpe current-profile) (get total-workouts current-profile)) rpe) total-workouts))
    (new-pr (if (> weight (get personal-record current-profile)) weight (get personal-record current-profile)))
  )
    (map-set user-profiles
      { user: user }
      {
        total-workouts: total-workouts,
        avg-weight: new-avg-weight,
        avg-reps: new-avg-reps,
        avg-rpe: new-avg-rpe,
        personal-record: new-pr,
        confidence-level: u95,
        macro-protein: (/ (+ (* (get macro-protein current-profile) (get total-workouts current-profile)) protein) total-workouts),
        macro-carbs: (/ (+ (* (get macro-carbs current-profile) (get total-workouts current-profile)) carbs) total-workouts),
        macro-fat: (/ (+ (* (get macro-fat current-profile) (get total-workouts current-profile)) fat) total-workouts),
        last-updated: stacks-block-height
      }
    )
    
    ;; Update macro performance correlation
    (update-macro-performance user protein carbs fat weight reps)
  )
)

;; Private function to calculate macro factor for performance
(define-private (calculate-macro-factor (user principal))
  (match (map-get? user-profiles { user: user })
    profile (let (
      (protein (get macro-protein profile))
      (carbs (get macro-carbs profile))
      (fat (get macro-fat profile))
      ;; Simple macro scoring: protein has highest impact, then carbs, then fat
      (protein-score (if (< (/ (* protein u100) u150) u150) (/ (* protein u100) u150) u150)) ;; Target 1.5g/kg, max 150%
      (carb-score (if (< (/ (* carbs u100) u200) u120) (/ (* carbs u100) u200) u120)) ;; Target 2g/kg, max 120%
      (fat-score (if (< (/ (* fat u100) u80) u110) (/ (* fat u100) u80) u110)) ;; Target 0.8g/kg, max 110%
      (combined-score (/ (+ (* protein-score u50) (* carb-score u30) (* fat-score u20)) u100))
    )
      (if (< combined-score u80) u80 (if (> combined-score u120) u120 combined-score)) ;; Constrain between 80-120%
    )
    u100 ;; Default factor if no profile
  )
)

;; Private function to calculate trend slope
(define-private (calculate-trend-slope (user principal))
  ;; Simplified trend calculation - in a real implementation, 
  ;; this would analyze multiple workouts for trend analysis
  (match (map-get? user-profiles { user: user })
    profile (let (
      (total-workouts (get total-workouts profile))
      (current-avg (get avg-weight profile))
      (pr (get personal-record profile))
    )
      (if (> total-workouts u10)
        (/ (* (- pr current-avg) u100) current-avg) ;; Percentage improvement
        u100 ;; Default trend if insufficient data
      )
    )
    u100
  )
)

;; Private function to calculate prediction accuracy
(define-private (calculate-prediction-accuracy (user principal) (predicted-1rm uint))
  (match (map-get? user-profiles { user: user })
    profile (let (
      (actual-pr (get personal-record profile))
      (accuracy (if (> predicted-1rm u0)
                   (/ (* u100 (if (< actual-pr predicted-1rm) actual-pr predicted-1rm)) (if (> actual-pr predicted-1rm) actual-pr predicted-1rm))
                   u0))
    )
      accuracy
    )
    u0
  )
)

;; Private function to update macro performance correlation
(define-private (update-macro-performance (user principal) (protein uint) (carbs uint) (fat uint) (weight uint) (reps uint))
  (let (
    (performance-score (/ (* weight reps) u10)) ;; Simple performance metric
    (current-macro-perf (default-to
      {
        protein-correlation: u100,
        carb-correlation: u100,
        fat-correlation: u100,
        optimal-protein: protein,
        optimal-carbs: carbs,
        optimal-fat: fat
      }
      (map-get? macro-performance { user: user })
    ))
  )
    (map-set macro-performance
      { user: user }
      {
        protein-correlation: (/ (+ (get protein-correlation current-macro-perf) (/ (* protein u100) performance-score)) u2),
        carb-correlation: (/ (+ (get carb-correlation current-macro-perf) (/ (* carbs u100) performance-score)) u2),
        fat-correlation: (/ (+ (get fat-correlation current-macro-perf) (/ (* fat u100) performance-score)) u2),
        optimal-protein: (if (> performance-score u100) protein (get optimal-protein current-macro-perf)),
        optimal-carbs: (if (> performance-score u100) carbs (get optimal-carbs current-macro-perf)),
        optimal-fat: (if (> performance-score u100) fat (get optimal-fat current-macro-perf))
      }
    )
  )
)

