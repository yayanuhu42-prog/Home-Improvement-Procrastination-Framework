;; title: home-depot-trip-multiplication-service
;; version: 1.0.0
;; summary: Ensures every simple fix requires exactly 7 store visits and 3 YouTube tutorial rabbit holes
;; description: This contract calculates and enforces the minimum number of hardware store trips required for any project

;; Constants
(define-constant ERR-INVALID-INPUT (err u2001))
(define-constant ERR-TRIP-NOT-FOUND (err u2002))
(define-constant ERR-UNAUTHORIZED (err u2003))
(define-constant ERR-INVALID-TRIP-SEQUENCE (err u2004))
(define-constant ERR-PROJECT-NOT-STARTED (err u2005))
(define-constant BASE-TRIP-MULTIPLIER u7)
(define-constant YOUTUBE-RABBIT-HOLE-FACTOR u3)
(define-constant FORGOTTEN-ITEM-PROBABILITY u75)
(define-constant MIDNIGHT-TRIP-THRESHOLD u22)
(define-constant WEEKEND-MULTIPLIER u150)
(define-constant COMPLEXITY-SCALING u25)
(define-constant MAX-TRIPS-PER-PROJECT u50)
(define-constant MIN-TRIPS-PER-PROJECT u2)

;; Data Variables
(define-data-var total-trips-logged uint u0)
(define-data-var total-projects uint u0)
(define-data-var average-trips-per-project uint u7)
(define-data-var youtube-spiral-count uint u0)
(define-data-var contract-owner principal tx-sender)

;; Data Maps
(define-map project-trips
  { project-id: uint }
  {
    owner: principal,
    project-name: (string-ascii 64),
    project-type: (string-ascii 32),
    complexity-level: uint,
    predicted-trips: uint,
    actual-trips: uint,
    forgotten-items-count: uint,
    youtube-tutorials-watched: uint,
    midnight-trips: uint,
    weekend-trips: uint,
    status: (string-ascii 20),
    created-at: uint,
    last-trip-at: uint,
    completion-efficiency: uint
  }
)

(define-map individual-trips
  { trip-id: uint }
  {
    project-id: uint,
    owner: principal,
    trip-number: uint,
    store-type: (string-ascii 32),
    items-intended: (string-ascii 256),
    items-purchased: (string-ascii 256),
    items-forgotten: (string-ascii 256),
    total-cost: uint,
    trip-duration: uint,
    impulse-purchases: uint,
    employee-questions-asked: uint,
    timestamp: uint,
    was-midnight-trip: bool,
    was-weekend: bool
  }
)

(define-map user-trip-stats
  { user: principal }
  {
    total-trips: uint,
    total-projects: uint,
    average-trips-per-project: uint,
    forgotten-items-total: uint,
    youtube-tutorials-total: uint,
    midnight-trips-total: uint,
    total-spent: uint,
    efficiency-rating: uint,
    procrastination-level: uint
  }
)

(define-map project-types
  { type-name: (string-ascii 32) }
  {
    base-trips: uint,
    complexity-multiplier: uint,
    forgotten-item-probability: uint,
    youtube-spiral-risk: uint,
    typical-duration-days: uint
  }
)

(define-map youtube-tutorial-tracking
  { tutorial-id: uint }
  {
    project-id: uint,
    user: principal,
    tutorial-title: (string-ascii 128),
    watch-duration: uint,
    rabbit-hole-depth: uint,
    related-videos-watched: uint,
    confusion-level: uint,
    created-at: uint
  }
)

;; Initialize project types with realistic trip multiplication factors
(map-set project-types { type-name: "simple-repair" }
  { base-trips: u3, complexity-multiplier: u120, forgotten-item-probability: u60, youtube-spiral-risk: u40, typical-duration-days: u2 })
(map-set project-types { type-name: "furniture-assembly" }
  { base-trips: u5, complexity-multiplier: u140, forgotten-item-probability: u70, youtube-spiral-risk: u60, typical-duration-days: u7 })
(map-set project-types { type-name: "plumbing" }
  { base-trips: u8, complexity-multiplier: u180, forgotten-item-probability: u85, youtube-spiral-risk: u90, typical-duration-days: u14 })
(map-set project-types { type-name: "electrical" }
  { base-trips: u9, complexity-multiplier: u200, forgotten-item-probability: u90, youtube-spiral-risk: u95, typical-duration-days: u21 })
(map-set project-types { type-name: "flooring" }
  { base-trips: u12, complexity-multiplier: u220, forgotten-item-probability: u80, youtube-spiral-risk: u70, typical-duration-days: u10 })
(map-set project-types { type-name: "painting" }
  { base-trips: u4, complexity-multiplier: u130, forgotten-item-probability: u65, youtube-spiral-risk: u50, typical-duration-days: u3 })

;; Data Variables for sequence tracking
(define-data-var next-project-id uint u1)
(define-data-var next-trip-id uint u1)
(define-data-var next-tutorial-id uint u1)

;; Private Functions

;; Calculate base trip count using project type and complexity
(define-private (calculate-base-trips (project-type (string-ascii 32)) (complexity-level uint))
  (let (
    (type-data (map-get? project-types { type-name: project-type }))
    (base-trips (match type-data
      data (get base-trips data)
      u7)) ;; Default to 7 trips if type not found
    (complexity-multiplier (match type-data
      data (get complexity-multiplier data)
      u150))
    (calculated-trips (/ (* base-trips complexity-multiplier complexity-level) u1000))
  )
    (if (> calculated-trips MAX-TRIPS-PER-PROJECT)
      MAX-TRIPS-PER-PROJECT
      (if (< calculated-trips MIN-TRIPS-PER-PROJECT)
        MIN-TRIPS-PER-PROJECT
        calculated-trips))
  )
)

;; Calculate forgotten item probability
(define-private (calculate-forgotten-items (project-type (string-ascii 32)) (trip-number uint))
  (let (
    (type-data (map-get? project-types { type-name: project-type }))
    (base-probability (match type-data
      data (get forgotten-item-probability data)
      FORGOTTEN-ITEM-PROBABILITY))
    ;; Probability increases with trip number (experience doesn't help!)
    (trip-penalty (* trip-number u5))
    (final-probability (+ base-probability trip-penalty))
  )
    (if (> final-probability u95) u95 final-probability)
  )
)

;; Determine if this will be a midnight trip
(define-private (is-midnight-trip (trip-number uint) (complexity-level uint))
  (let (
    (desperation-factor (* trip-number complexity-level))
    (midnight-threshold (* MIDNIGHT-TRIP-THRESHOLD u10))
  )
    (>= desperation-factor midnight-threshold)
  )
)

;; Calculate YouTube tutorial spiral depth
(define-private (calculate-youtube-spiral (project-type (string-ascii 32)) (complexity-level uint))
  (let (
    (type-data (map-get? project-types { type-name: project-type }))
    (spiral-risk (match type-data
      data (get youtube-spiral-risk data)
      u50))
    (complexity-bonus (* complexity-level u10))
    (spiral-depth (/ (+ spiral-risk complexity-bonus) u20))
  )
    (if (> spiral-depth u10) u10 spiral-depth)
  )
)

;; Update user statistics after each trip
(define-private (update-user-trip-stats (user principal) (cost uint) (forgotten-items uint))
  (let (
    (current-stats (default-to
      { total-trips: u0, total-projects: u0, average-trips-per-project: u7,
        forgotten-items-total: u0, youtube-tutorials-total: u0, midnight-trips-total: u0,
        total-spent: u0, efficiency-rating: u50, procrastination-level: u50 }
      (map-get? user-trip-stats { user: user })))
    (new-trip-count (+ (get total-trips current-stats) u1))
    (new-total-spent (+ (get total-spent current-stats) cost))
    (new-forgotten-total (+ (get forgotten-items-total current-stats) forgotten-items))
    ;; Calculate efficiency (lower is better, ironically)
    (new-efficiency (if (> new-trip-count u0)
      (/ (* new-forgotten-total u100) new-trip-count) u50))
  )
    (map-set user-trip-stats { user: user }
      {
        total-trips: new-trip-count,
        total-projects: (get total-projects current-stats),
        average-trips-per-project: (if (> (get total-projects current-stats) u0)
          (/ new-trip-count (get total-projects current-stats)) u7),
        forgotten-items-total: new-forgotten-total,
        youtube-tutorials-total: (get youtube-tutorials-total current-stats),
        midnight-trips-total: (get midnight-trips-total current-stats),
        total-spent: new-total-spent,
        efficiency-rating: new-efficiency,
        procrastination-level: (get procrastination-level current-stats)
      }
    )
  )
)

;; Public Functions

;; Start a new project and calculate required trips
(define-public (start-project
  (project-name (string-ascii 64))
  (project-type (string-ascii 32))
  (complexity-level uint)
)
  (let (
    (project-id (var-get next-project-id))
    (predicted-trips (calculate-base-trips project-type complexity-level))
    (youtube-tutorials (calculate-youtube-spiral project-type complexity-level))
  )
    ;; Input validation
    (asserts! (and (> complexity-level u0) (<= complexity-level u10)) ERR-INVALID-INPUT)
    (asserts! (> (len project-name) u0) ERR-INVALID-INPUT)
    
    ;; Store project data
    (map-set project-trips { project-id: project-id }
      {
        owner: tx-sender,
        project-name: project-name,
        project-type: project-type,
        complexity-level: complexity-level,
        predicted-trips: predicted-trips,
        actual-trips: u0,
        forgotten-items-count: u0,
        youtube-tutorials-watched: u0,
        midnight-trips: u0,
        weekend-trips: u0,
        status: "planning",
        created-at: stacks-block-height,
        last-trip-at: u0,
        completion-efficiency: u0
      }
    )
    
    ;; Update global counters
    (var-set next-project-id (+ project-id u1))
    (var-set total-projects (+ (var-get total-projects) u1))
    
    ;; Update user stats
    (let (
      (current-stats (default-to
        { total-trips: u0, total-projects: u0, average-trips-per-project: u7,
          forgotten-items-total: u0, youtube-tutorials-total: u0, midnight-trips-total: u0,
          total-spent: u0, efficiency-rating: u50, procrastination-level: u50 }
        (map-get? user-trip-stats { user: tx-sender })))
    )
      (map-set user-trip-stats { user: tx-sender }
        (merge current-stats { total-projects: (+ (get total-projects current-stats) u1) })
      )
    )
    
    (ok {
      project-id: project-id,
      predicted-trips: predicted-trips,
      youtube-tutorials-expected: youtube-tutorials
    })
  )
)

;; Log a trip to the hardware store
(define-public (log-trip
  (project-id uint)
  (trip-number uint)
  (store-type (string-ascii 32))
  (items-intended (string-ascii 256))
  (items-purchased (string-ascii 256))
  (items-forgotten (string-ascii 256))
  (total-cost uint)
  (trip-duration uint)
  (impulse-purchases uint)
  (employee-questions-asked uint)
)
  (let (
    (project (unwrap! (map-get? project-trips { project-id: project-id }) ERR-TRIP-NOT-FOUND))
    (trip-id (var-get next-trip-id))
    (forgotten-count (if (> (len items-forgotten) u0) u1 u0))
    (is-midnight (is-midnight-trip trip-number (get complexity-level project)))
    (is-weekend (> (mod stacks-block-height u7) u4)) ;; Rough weekend approximation
  )
    ;; Validate project ownership and status
    (asserts! (is-eq (get owner project) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (or (is-eq (get status project) "planning")
                  (is-eq (get status project) "in-progress")) ERR-PROJECT-NOT-STARTED)
    
    ;; Validate trip sequence
    (asserts! (is-eq trip-number (+ (get actual-trips project) u1)) ERR-INVALID-TRIP-SEQUENCE)
    
    ;; Store individual trip data
    (map-set individual-trips { trip-id: trip-id }
      {
        project-id: project-id,
        owner: tx-sender,
        trip-number: trip-number,
        store-type: store-type,
        items-intended: items-intended,
        items-purchased: items-purchased,
        items-forgotten: items-forgotten,
        total-cost: total-cost,
        trip-duration: trip-duration,
        impulse-purchases: impulse-purchases,
        employee-questions-asked: employee-questions-asked,
        timestamp: stacks-block-height,
        was-midnight-trip: is-midnight,
        was-weekend: is-weekend
      }
    )
    
    ;; Update project data
    (map-set project-trips { project-id: project-id }
      (merge project {
        actual-trips: trip-number,
        forgotten-items-count: (+ (get forgotten-items-count project) forgotten-count),
        midnight-trips: (if is-midnight (+ (get midnight-trips project) u1) (get midnight-trips project)),
        weekend-trips: (if is-weekend (+ (get weekend-trips project) u1) (get weekend-trips project)),
        status: "in-progress",
        last-trip-at: stacks-block-height
      })
    )
    
    ;; Update global and user statistics
    (update-user-trip-stats tx-sender total-cost forgotten-count)
    (var-set next-trip-id (+ trip-id u1))
    (var-set total-trips-logged (+ (var-get total-trips-logged) u1))
    
    (ok trip-id)
  )
)

;; Log YouTube tutorial spiral
(define-public (log-youtube-tutorial
  (project-id uint)
  (tutorial-title (string-ascii 128))
  (watch-duration uint)
  (rabbit-hole-depth uint)
  (related-videos-watched uint)
  (confusion-level uint)
)
  (let (
    (project (unwrap! (map-get? project-trips { project-id: project-id }) ERR-TRIP-NOT-FOUND))
    (tutorial-id (var-get next-tutorial-id))
  )
    ;; Validate project ownership
    (asserts! (is-eq (get owner project) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (and (> watch-duration u0) (<= confusion-level u10) (<= rabbit-hole-depth u20)) ERR-INVALID-INPUT)
    
    ;; Store tutorial data
    (map-set youtube-tutorial-tracking { tutorial-id: tutorial-id }
      {
        project-id: project-id,
        user: tx-sender,
        tutorial-title: tutorial-title,
        watch-duration: watch-duration,
        rabbit-hole-depth: rabbit-hole-depth,
        related-videos-watched: related-videos-watched,
        confusion-level: confusion-level,
        created-at: stacks-block-height
      }
    )
    
    ;; Update project tutorial count
    (map-set project-trips { project-id: project-id }
      (merge project {
        youtube-tutorials-watched: (+ (get youtube-tutorials-watched project) u1)
      })
    )
    
    ;; Update global counter and user stats
    (var-set next-tutorial-id (+ tutorial-id u1))
    (var-set youtube-spiral-count (+ (var-get youtube-spiral-count) u1))
    
    (let (
      (current-stats (default-to
        { total-trips: u0, total-projects: u0, average-trips-per-project: u7,
          forgotten-items-total: u0, youtube-tutorials-total: u0, midnight-trips-total: u0,
          total-spent: u0, efficiency-rating: u50, procrastination-level: u50 }
        (map-get? user-trip-stats { user: tx-sender })))
    )
      (map-set user-trip-stats { user: tx-sender }
        (merge current-stats {
          youtube-tutorials-total: (+ (get youtube-tutorials-total current-stats) u1),
          procrastination-level: (+ (get procrastination-level current-stats) rabbit-hole-depth)
        })
      )
    )
    
    (ok tutorial-id)
  )
)

;; Calculate total trip prediction for given parameters
(define-public (calculate-trips
  (project-type (string-ascii 32))
  (complexity-level uint)
)
  (let (
    (base-trips (calculate-base-trips project-type complexity-level))
    (youtube-spiral (calculate-youtube-spiral project-type complexity-level))
    (type-data (map-get? project-types { type-name: project-type }))
    (forgotten-probability (match type-data
      data (get forgotten-item-probability data)
      FORGOTTEN-ITEM-PROBABILITY))
  )
    ;; Input validation
    (asserts! (and (> complexity-level u0) (<= complexity-level u10)) ERR-INVALID-INPUT)
    
    (ok {
      predicted-trips: base-trips,
      youtube-tutorials-expected: youtube-spiral,
      forgotten-item-probability: forgotten-probability,
      midnight-trip-threshold: (/ (* complexity-level u20) u10)
    })
  )
)

;; Mark project as completed and calculate efficiency
(define-public (complete-project (project-id uint))
  (let (
    (project (unwrap! (map-get? project-trips { project-id: project-id }) ERR-TRIP-NOT-FOUND))
    (actual-trips (get actual-trips project))
    (predicted-trips (get predicted-trips project))
    (efficiency (if (> predicted-trips u0)
      (/ (* u100 predicted-trips) actual-trips) u0))
  )
    ;; Validate ownership
    (asserts! (is-eq (get owner project) tx-sender) ERR-UNAUTHORIZED)
    
    ;; Update project status
    (map-set project-trips { project-id: project-id }
      (merge project {
        status: "completed",
        completion-efficiency: efficiency,
        last-trip-at: stacks-block-height
      })
    )
    
    (ok {
      efficiency-score: efficiency,
      trips-over-prediction: (if (> actual-trips predicted-trips) (- actual-trips predicted-trips) u0),
      total-forgotten-items: (get forgotten-items-count project)
    })
  )
)

;; Read-only Functions

;; Get project trip details
(define-read-only (get-project-trips (project-id uint))
  (map-get? project-trips { project-id: project-id })
)

;; Get individual trip details
(define-read-only (get-trip-details (trip-id uint))
  (map-get? individual-trips { trip-id: trip-id })
)

;; Get user trip statistics
(define-read-only (get-user-trip-stats (user principal))
  (map-get? user-trip-stats { user: user })
)

;; Get project type information
(define-read-only (get-project-type-info (type-name (string-ascii 32)))
  (map-get? project-types { type-name: type-name })
)

;; Get YouTube tutorial details
(define-read-only (get-tutorial-details (tutorial-id uint))
  (map-get? youtube-tutorial-tracking { tutorial-id: tutorial-id })
)

;; Get next available IDs
(define-read-only (get-next-project-id)
  (var-get next-project-id)
)

(define-read-only (get-next-trip-id)
  (var-get next-trip-id)
)

;; Get global statistics
(define-read-only (get-global-stats)
  {
    total-trips-logged: (var-get total-trips-logged),
    total-projects: (var-get total-projects),
    average-trips-per-project: (var-get average-trips-per-project),
    youtube-spiral-count: (var-get youtube-spiral-count)
  }
)

;; Check if user is experiencing high procrastination
(define-read-only (is-high-procrastination-user (user principal))
  (match (map-get? user-trip-stats { user: user })
    stats (> (get procrastination-level stats) u100)
    false
  )
)

;; Predict if midnight trip is likely
(define-read-only (predict-midnight-trip (project-type (string-ascii 32)) (complexity-level uint) (trip-number uint))
  (let (
    (desperation-factor (* trip-number complexity-level))
    (type-data (map-get? project-types { type-name: project-type }))
    (difficulty-multiplier (match type-data
      data (/ (get complexity-multiplier data) u100)
      u1))
    (adjusted-threshold (* MIDNIGHT-TRIP-THRESHOLD difficulty-multiplier))
  )
    (>= desperation-factor adjusted-threshold)
  )
)

;; Get trip efficiency interpretation
(define-read-only (interpret-trip-efficiency (predicted-trips uint) (actual-trips uint))
  (let (
    (efficiency (if (> actual-trips u0)
      (/ (* predicted-trips u100) actual-trips) u0))
  )
    (if (>= efficiency u80)
      "Surprisingly efficient - you might actually know what you're doing!"
      (if (>= efficiency u60)
        "Pretty good - only a few extra trips for forgotten screws"
        (if (>= efficiency u40)
          "Standard DIY performance - welcome to the club"
          "Olympic-level trip multiplication - you've mastered the art of inefficiency"
        )
      )
    )
  )
)

