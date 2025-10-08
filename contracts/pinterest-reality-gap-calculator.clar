;; title: pinterest-reality-gap-calculator
;; version: 1.0.0
;; summary: Measures the distance between your vision board and your actual ability to hang a picture frame
;; description: This contract calculates the reality coefficient for home improvement projects

;; Constants
(define-constant ERR-INVALID-INPUT (err u1001))
(define-constant ERR-PROJECT-NOT-FOUND (err u1002))
(define-constant ERR-UNAUTHORIZED (err u1003))
(define-constant ERR-PROJECT-EXISTS (err u1004))
(define-constant MAX-INSPIRATION-SCORE u100)
(define-constant MAX-SKILL-LEVEL u10)
(define-constant MAX-TOOL-ADEQUACY u100)
(define-constant MIN-REALITY-GAP u0)
(define-constant MAX-REALITY-GAP u1000)
(define-constant PROCRASTINATION-MULTIPLIER u150)
(define-constant OPTIMISM-BIAS-FACTOR u200)

;; Data Variables
(define-data-var next-project-id uint u1)
(define-data-var total-projects uint u0)
(define-data-var average-reality-gap uint u0)
(define-data-var contract-owner principal tx-sender)

;; Data Maps
(define-map projects
  { project-id: uint }
  {
    owner: principal,
    name: (string-ascii 64),
    description: (string-ascii 256),
    inspiration-score: uint,
    skill-level: uint,
    tool-adequacy: uint,
    reality-gap: uint,
    procrastination-factor: uint,
    optimism-bias: uint,
    completion-probability: uint,
    created-at: uint,
    last-updated: uint,
    status: (string-ascii 20)
  }
)

(define-map user-stats
  { user: principal }
  {
    total-projects: uint,
    average-reality-gap: uint,
    highest-reality-gap: uint,
    lowest-reality-gap: uint,
    total-procrastination: uint,
    completion-rate: uint
  }
)

(define-map project-categories
  { category: (string-ascii 32) }
  {
    base-complexity: uint,
    tool-requirement-multiplier: uint,
    skill-threshold: uint,
    average-reality-gap: uint
  }
)

;; Initialize project categories
(map-set project-categories { category: "wall-hanging" } 
  { base-complexity: u20, tool-requirement-multiplier: u110, skill-threshold: u3, average-reality-gap: u85 })
(map-set project-categories { category: "furniture-assembly" } 
  { base-complexity: u45, tool-requirement-multiplier: u135, skill-threshold: u5, average-reality-gap: u120 })
(map-set project-categories { category: "painting" } 
  { base-complexity: u30, tool-requirement-multiplier: u120, skill-threshold: u4, average-reality-gap: u95 })
(map-set project-categories { category: "plumbing" } 
  { base-complexity: u80, tool-requirement-multiplier: u180, skill-threshold: u8, average-reality-gap: u200 })
(map-set project-categories { category: "electrical" } 
  { base-complexity: u90, tool-requirement-multiplier: u200, skill-threshold: u9, average-reality-gap: u250 })
(map-set project-categories { category: "landscaping" } 
  { base-complexity: u60, tool-requirement-multiplier: u150, skill-threshold: u6, average-reality-gap: u140 })

;; Private Functions

;; Calculate base reality gap using inspiration score, skill level, and tool adequacy
(define-private (calculate-base-reality-gap (inspiration-score uint) (skill-level uint) (tool-adequacy uint))
  (let (
    (skill-inadequacy (- MAX-SKILL-LEVEL skill-level))
    (tool-inadequacy (- MAX-TOOL-ADEQUACY tool-adequacy))
    (inspiration-excess (if (> inspiration-score (* skill-level u8)) 
                         (- inspiration-score (* skill-level u8)) u0))
    (base-gap (+ (* skill-inadequacy u15) 
                 (* tool-inadequacy u2)
                 (* inspiration-excess u3)))
  )
    (if (> base-gap MAX-REALITY-GAP) MAX-REALITY-GAP base-gap)
  )
)

;; Calculate procrastination factor based on project complexity
(define-private (calculate-procrastination-factor (inspiration-score uint) (skill-level uint))
  (let (
    (complexity-ratio (if (> skill-level u0) 
                       (/ (* inspiration-score u100) skill-level) u100))
    (base-procrastination (* complexity-ratio PROCRASTINATION-MULTIPLIER))
  )
    (/ base-procrastination u100)
  )
)

;; Calculate optimism bias based on historical performance
(define-private (calculate-optimism-bias (user principal))
  (match (map-get? user-stats { user: user })
    user-data (let (
      (completion-rate (get completion-rate user-data))
      (average-gap (get average-reality-gap user-data))
      (bias-multiplier (if (< completion-rate u30) u300
                        (if (< completion-rate u60) u200
                         (if (< completion-rate u80) u150 u100))))
    )
      (/ (* average-gap bias-multiplier) u100)
    )
    u150 ;; Default optimism bias for new users
  )
)

;; Calculate completion probability based on all factors
(define-private (calculate-completion-probability (reality-gap uint) (skill-level uint) (tool-adequacy uint))
  (let (
    (skill-bonus (* skill-level u8))
    (tool-bonus (/ tool-adequacy u2))
    (gap-penalty (/ reality-gap u5))
    (base-probability (+ u10 skill-bonus tool-bonus))
    (adjusted-probability (if (> gap-penalty base-probability) u5
                          (- base-probability gap-penalty)))
  )
    (if (> adjusted-probability u95) u95 adjusted-probability)
  )
)

;; Update user statistics
(define-private (update-user-stats (user principal) (reality-gap uint))
  (let (
    (current-stats (default-to 
      { total-projects: u0, average-reality-gap: u0, highest-reality-gap: u0, 
        lowest-reality-gap: u1000, total-procrastination: u0, completion-rate: u50 }
      (map-get? user-stats { user: user })))
    (new-project-count (+ (get total-projects current-stats) u1))
    (new-total-gap (+ (* (get average-reality-gap current-stats) (get total-projects current-stats)) reality-gap))
    (new-average-gap (/ new-total-gap new-project-count))
    (new-highest (if (> reality-gap (get highest-reality-gap current-stats)) 
                    reality-gap (get highest-reality-gap current-stats)))
    (new-lowest (if (< reality-gap (get lowest-reality-gap current-stats)) 
                   reality-gap (get lowest-reality-gap current-stats)))
  )
    (map-set user-stats { user: user }
      {
        total-projects: new-project-count,
        average-reality-gap: new-average-gap,
        highest-reality-gap: new-highest,
        lowest-reality-gap: new-lowest,
        total-procrastination: (+ (get total-procrastination current-stats) reality-gap),
        completion-rate: (get completion-rate current-stats)
      }
    )
  )
)

;; Public Functions

;; Register a new DIY project with vision board details
(define-public (register-project 
  (name (string-ascii 64))
  (description (string-ascii 256))
  (inspiration-score uint)
  (skill-level uint)
  (tool-adequacy uint)
  (category (string-ascii 32))
)
  (let (
    (project-id (var-get next-project-id))
    (base-gap (calculate-base-reality-gap inspiration-score skill-level tool-adequacy))
    (procrastination (calculate-procrastination-factor inspiration-score skill-level))
    (optimism-bias (calculate-optimism-bias tx-sender))
    (category-data (map-get? project-categories { category: category }))
    (category-multiplier (match category-data
      data (get tool-requirement-multiplier data)
      u100))
    (adjusted-gap (/ (* base-gap category-multiplier) u100))
    (final-reality-gap (+ adjusted-gap (/ optimism-bias u10)))
    (completion-prob (calculate-completion-probability final-reality-gap skill-level tool-adequacy))
  )
    ;; Input validation
    (asserts! (and (<= inspiration-score MAX-INSPIRATION-SCORE)
                   (<= skill-level MAX-SKILL-LEVEL)
                   (<= tool-adequacy MAX-TOOL-ADEQUACY)
                   (> inspiration-score u0)
                   (> skill-level u0)) ERR-INVALID-INPUT)
    
    ;; Project ID is auto-incremented, so no need to check for duplicates
    ;; This assertion was incorrectly using index-of? on optional type
    
    ;; Store project data
    (map-set projects { project-id: project-id }
      {
        owner: tx-sender,
        name: name,
        description: description,
        inspiration-score: inspiration-score,
        skill-level: skill-level,
        tool-adequacy: tool-adequacy,
        reality-gap: final-reality-gap,
        procrastination-factor: procrastination,
        optimism-bias: optimism-bias,
        completion-probability: completion-prob,
        created-at: stacks-block-height,
        last-updated: stacks-block-height,
        status: "planning"
      }
    )
    
    ;; Update statistics
    (update-user-stats tx-sender final-reality-gap)
    (var-set next-project-id (+ project-id u1))
    (var-set total-projects (+ (var-get total-projects) u1))
    
    (ok project-id)
  )
)

;; Calculate reality gap for given parameters without storing
(define-public (calculate-gap 
  (inspiration-score uint)
  (skill-level uint)
  (tool-adequacy uint)
  (category (string-ascii 32))
)
  (let (
    (base-gap (calculate-base-reality-gap inspiration-score skill-level tool-adequacy))
    (procrastination (calculate-procrastination-factor inspiration-score skill-level))
    (optimism-bias (calculate-optimism-bias tx-sender))
    (category-data (map-get? project-categories { category: category }))
    (category-multiplier (match category-data
      data (get tool-requirement-multiplier data)
      u100))
    (adjusted-gap (/ (* base-gap category-multiplier) u100))
    (final-reality-gap (+ adjusted-gap (/ optimism-bias u10)))
    (completion-prob (calculate-completion-probability final-reality-gap skill-level tool-adequacy))
  )
    ;; Input validation
    (asserts! (and (<= inspiration-score MAX-INSPIRATION-SCORE)
                   (<= skill-level MAX-SKILL-LEVEL)
                   (<= tool-adequacy MAX-TOOL-ADEQUACY)
                   (> inspiration-score u0)
                   (> skill-level u0)) ERR-INVALID-INPUT)
    
    (ok {
      reality-gap: final-reality-gap,
      procrastination-factor: procrastination,
      optimism-bias: optimism-bias,
      completion-probability: completion-prob,
      category-multiplier: category-multiplier
    })
  )
)

;; Update project status (planning -> started -> stalled -> abandoned -> completed)
(define-public (update-project-status (project-id uint) (new-status (string-ascii 20)))
  (let (
    (project (unwrap! (map-get? projects { project-id: project-id }) ERR-PROJECT-NOT-FOUND))
  )
    (asserts! (is-eq (get owner project) tx-sender) ERR-UNAUTHORIZED)
    
    (map-set projects { project-id: project-id }
      (merge project { status: new-status, last-updated: stacks-block-height })
    )
    
    ;; Update completion rate if project is completed
    (if (is-eq new-status "completed")
      (let (
        (user-data (unwrap! (map-get? user-stats { user: tx-sender }) ERR-PROJECT-NOT-FOUND))
        (completed-projects (+ (/ (* (get completion-rate user-data) (get total-projects user-data)) u100) u1))
        (new-completion-rate (/ (* completed-projects u100) (get total-projects user-data)))
      )
        (map-set user-stats { user: tx-sender }
          (merge user-data { completion-rate: new-completion-rate })
        )
        (ok true)
      )
      (ok true)
    )
  )
)

;; Read-only Functions

;; Get project details
(define-read-only (get-project (project-id uint))
  (map-get? projects { project-id: project-id })
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
  (map-get? user-stats { user: user })
)

;; Get category information
(define-read-only (get-category-info (category (string-ascii 32)))
  (map-get? project-categories { category: category })
)

;; Get next available project ID
(define-read-only (get-next-project-id)
  (var-get next-project-id)
)

;; Get total projects count
(define-read-only (get-total-projects)
  (var-get total-projects)
)

;; Check if reality gap indicates high procrastination risk
(define-read-only (is-high-procrastination-risk (reality-gap uint))
  (> reality-gap u150)
)

;; Get reality gap interpretation
(define-read-only (interpret-reality-gap (reality-gap uint))
  (if (<= reality-gap u50)
    "Realistic expectations - you might actually finish this!"
    (if (<= reality-gap u100)
      "Moderate delusion - expect some extra trips to Home Depot"
      (if (<= reality-gap u200)
        "High fantasy level - consider starting with something smaller"
        "Complete Pinterest delusion - maybe just buy it pre-made?"
      )
    )
  )
)

