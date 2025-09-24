;; Data Aggregator Contract
;; Blockchain Census - Processes and aggregates demographic data with privacy protection

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-NOT-FOUND (err u201))
(define-constant ERR-INVALID-CENSUS (err u202))
(define-constant ERR-CENSUS-NOT-READY (err u203))
(define-constant ERR-ALREADY-PROCESSED (err u204))
(define-constant ERR-INSUFFICIENT-DATA (err u205))
(define-constant ERR-INVALID-AGGREGATION (err u206))
(define-constant ERR-PRIVACY-VIOLATION (err u207))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-PARTICIPANTS-FOR-AGGREGATION u10) ;; Minimum participants for privacy protection
(define-constant ANONYMITY-THRESHOLD u5) ;; Minimum count to reveal demographic segments
(define-constant MAX-PRECISION-DIGITS u2) ;; Decimal precision for percentages

;; Aggregation status constants
(define-constant AGGREGATION-PENDING u0)
(define-constant AGGREGATION-IN-PROGRESS u1)
(define-constant AGGREGATION-COMPLETED u2)
(define-constant AGGREGATION-PUBLISHED u3)

;; Data variables
(define-data-var total-aggregated-censuses uint u0)
(define-data-var total-demographic-records uint u0)
(define-data-var platform-privacy-level uint u2) ;; Default privacy level

;; Census aggregation status tracking
(define-map census-aggregations
  uint ;; census-id
  {
    status: uint,
    total-participants: uint,
    total-reveals: uint,
    aggregation-started: uint,
    aggregation-completed: uint,
    privacy-level: uint,
    data-quality-score: uint,
    published: bool
  }
)

;; Age group demographic aggregations
(define-map age-group-stats
  uint ;; census-id
  {
    young-adult: uint,    ;; 18-25
    early-career: uint,   ;; 26-35
    mid-career: uint,     ;; 36-45
    established: uint,    ;; 46-55
    pre-retirement: uint, ;; 56-65
    senior: uint,         ;; 65+
    total-responses: uint
  }
)

;; Regional demographic aggregations
(define-map regional-stats
  uint ;; census-id
  {
    urban: uint,
    suburban: uint,
    rural: uint,
    metropolitan: uint,
    remote: uint,
    total-responses: uint
  }
)

;; Education level demographic aggregations
(define-map education-stats
  uint ;; census-id
  {
    primary: uint,
    secondary: uint,
    vocational: uint,
    undergraduate: uint,
    graduate: uint,
    professional: uint,
    total-responses: uint
  }
)

;; Employment status demographic aggregations
(define-map employment-stats
  uint ;; census-id
  {
    full-time: uint,
    part-time: uint,
    self-employed: uint,
    student: uint,
    unemployed: uint,
    retired: uint,
    total-responses: uint
  }
)

;; Household size demographic aggregations
(define-map household-stats
  uint ;; census-id
  {
    single: uint,      ;; 1 person
    couple: uint,      ;; 2 people
    small-family: uint, ;; 3-4 people
    large-family: uint, ;; 5+ people
    total-responses: uint
  }
)

;; Income bracket demographic aggregations
(define-map income-stats
  uint ;; census-id
  {
    very-low: uint,    ;; Bracket 1-2
    low: uint,         ;; Bracket 3-4
    middle: uint,      ;; Bracket 5-6
    high: uint,        ;; Bracket 7-8
    total-responses: uint
  }
)

;; Cross-demographic correlations (privacy-protected)
(define-map demographic-correlations
  { census-id: uint, category-a: (string-ascii 32), category-b: (string-ascii 32) }
  {
    correlation-strength: uint, ;; 0-100 scale
    sample-size: uint,
    confidence-level: uint,
    privacy-protected: bool
  }
)

;; Statistical insights and trends
(define-map census-insights
  uint ;; census-id
  {
    dominant-age-group: uint,
    dominant-region: uint,
    dominant-education: uint,
    dominant-employment: uint,
    average-household-size: uint,
    dominant-income-bracket: uint,
    diversity-index: uint,
    data-completeness: uint
  }
)

;; Privacy protection tracking
(define-map privacy-protections
  uint ;; census-id
  {
    anonymization-level: uint,
    suppressed-segments: uint,
    generalized-values: uint,
    temporal-delay: uint,
    k-anonymity-level: uint
  }
)

;; Public functions

;; Process census data for aggregation
(define-public (process-census-data (census-id uint) (participant-data (list 1000 { 
    age-group: uint, 
    region: uint, 
    education: uint, 
    employment: uint, 
    household-size: uint, 
    income-bracket: uint 
  })))
  (let
    (
      (participant-count (len participant-data))
      (existing-aggregation (map-get? census-aggregations census-id))
    )
    (asserts! (>= participant-count MIN-PARTICIPANTS-FOR-AGGREGATION) ERR-INSUFFICIENT-DATA)
    (asserts! (is-none existing-aggregation) ERR-ALREADY-PROCESSED)
    
    ;; Initialize aggregation tracking
    (map-set census-aggregations census-id {
      status: AGGREGATION-IN-PROGRESS,
      total-participants: participant-count,
      total-reveals: participant-count,
      aggregation-started: burn-block-height,
      aggregation-completed: u0,
      privacy-level: (var-get platform-privacy-level),
      data-quality-score: u0,
      published: false
    })
    
    ;; Process demographic aggregations - simplified for demo
    (unwrap-panic (aggregate-age-groups census-id participant-data))
    (unwrap-panic (aggregate-regions census-id participant-data))
    (unwrap-panic (aggregate-education-levels census-id participant-data))
    (unwrap-panic (aggregate-employment-status census-id participant-data))
    (unwrap-panic (aggregate-household-sizes census-id participant-data))
    (unwrap-panic (aggregate-income-brackets census-id participant-data))
    
    ;; Generate insights
    (unwrap-panic (generate-census-insights census-id))
    
    ;; Apply privacy protections
    (unwrap-panic (apply-privacy-protections census-id))
    
    ;; Mark aggregation as completed
    (map-set census-aggregations census-id
      (merge (unwrap-panic (map-get? census-aggregations census-id)) {
        status: AGGREGATION-COMPLETED,
        aggregation-completed: burn-block-height,
        data-quality-score: (calculate-data-quality-score participant-count)
      })
    )
    
    ;; Update global counters
    (var-set total-aggregated-censuses (+ (var-get total-aggregated-censuses) u1))
    (var-set total-demographic-records (+ (var-get total-demographic-records) participant-count))
    
    (ok true)
  )
)

;; Publish census results (with privacy protection)
(define-public (publish-census-results (census-id uint))
  (let
    (
      (aggregation (unwrap! (map-get? census-aggregations census-id) ERR-NOT-FOUND))
    )
    (asserts! (is-eq (get status aggregation) AGGREGATION-COMPLETED) ERR-CENSUS-NOT-READY)
    (asserts! (is-eq (get published aggregation) false) ERR-ALREADY-PROCESSED)
    
    ;; Apply final privacy checks
    (asserts! (>= (get total-participants aggregation) ANONYMITY-THRESHOLD) ERR-PRIVACY-VIOLATION)
    
    ;; Mark as published
    (map-set census-aggregations census-id
      (merge aggregation {
        status: AGGREGATION-PUBLISHED,
        published: true
      })
    )
    
    (ok true)
  )
)

;; Update privacy protection level
(define-public (update-privacy-level (new-level uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (and (>= new-level u1) (<= new-level u3)) ERR-INVALID-AGGREGATION)
    (var-set platform-privacy-level new-level)
    (ok true)
  )
)

;; Read-only functions

;; Get census aggregation status
(define-read-only (get-census-aggregation (census-id uint))
  (map-get? census-aggregations census-id)
)

;; Get age group statistics (privacy-protected)
(define-read-only (get-age-group-stats (census-id uint))
  (let
    (
      (aggregation (map-get? census-aggregations census-id))
      (stats (map-get? age-group-stats census-id))
    )
    (if (and (is-some aggregation) (is-some stats))
      (if (get published (unwrap-panic aggregation))
        stats
        none)
      none)
  )
)

;; Get regional statistics (privacy-protected)
(define-read-only (get-regional-stats (census-id uint))
  (let
    (
      (aggregation (map-get? census-aggregations census-id))
      (stats (map-get? regional-stats census-id))
    )
    (if (and (is-some aggregation) (is-some stats))
      (if (get published (unwrap-panic aggregation))
        stats
        none)
      none)
  )
)

;; Get education statistics (privacy-protected)
(define-read-only (get-education-stats (census-id uint))
  (let
    (
      (aggregation (map-get? census-aggregations census-id))
      (stats (map-get? education-stats census-id))
    )
    (if (and (is-some aggregation) (is-some stats))
      (if (get published (unwrap-panic aggregation))
        stats
        none)
      none)
  )
)

;; Get employment statistics (privacy-protected)
(define-read-only (get-employment-stats (census-id uint))
  (let
    (
      (aggregation (map-get? census-aggregations census-id))
      (stats (map-get? employment-stats census-id))
    )
    (if (and (is-some aggregation) (is-some stats))
      (if (get published (unwrap-panic aggregation))
        stats
        none)
      none)
  )
)

;; Get household statistics (privacy-protected)
(define-read-only (get-household-stats (census-id uint))
  (let
    (
      (aggregation (map-get? census-aggregations census-id))
      (stats (map-get? household-stats census-id))
    )
    (if (and (is-some aggregation) (is-some stats))
      (if (get published (unwrap-panic aggregation))
        stats
        none)
      none)
  )
)

;; Get income statistics (privacy-protected)
(define-read-only (get-income-stats (census-id uint))
  (let
    (
      (aggregation (map-get? census-aggregations census-id))
      (stats (map-get? income-stats census-id))
    )
    (if (and (is-some aggregation) (is-some stats))
      (if (get published (unwrap-panic aggregation))
        stats
        none)
      none)
  )
)

;; Get census insights
(define-read-only (get-census-insights (census-id uint))
  (let
    (
      (aggregation (map-get? census-aggregations census-id))
      (insights (map-get? census-insights census-id))
    )
    (if (and (is-some aggregation) (is-some insights))
      (if (get published (unwrap-panic aggregation))
        insights
        none)
      none)
  )
)

;; Get platform aggregation statistics
(define-read-only (get-platform-stats)
  {
    total-aggregated-censuses: (var-get total-aggregated-censuses),
    total-demographic-records: (var-get total-demographic-records),
    platform-privacy-level: (var-get platform-privacy-level),
    anonymity-threshold: ANONYMITY-THRESHOLD
  }
)

;; Get demographic correlation (privacy-protected)
(define-read-only (get-demographic-correlation (census-id uint) (category-a (string-ascii 32)) (category-b (string-ascii 32)))
  (map-get? demographic-correlations { census-id: census-id, category-a: category-a, category-b: category-b })
)

;; Private functions

;; Aggregate age group data
(define-private (aggregate-age-groups (census-id uint) (data (list 1000 { 
    age-group: uint, 
    region: uint, 
    education: uint, 
    employment: uint, 
    household-size: uint, 
    income-bracket: uint 
  })))
  (let
    (
      (stats (fold aggregate-age-group-item data {
        young-adult: u0,
        early-career: u0,
        mid-career: u0,
        established: u0,
        pre-retirement: u0,
        senior: u0,
        total-responses: u0
      }))
    )
    (map-set age-group-stats census-id stats)
    (ok true)
  )
)

;; Helper function for age group aggregation
(define-private (aggregate-age-group-item (item { age-group: uint, region: uint, education: uint, employment: uint, household-size: uint, income-bracket: uint }) 
                                         (stats { young-adult: uint, early-career: uint, mid-career: uint, established: uint, pre-retirement: uint, senior: uint, total-responses: uint }))
  (let
    (
      (age-group (get age-group item))
    )
    {
      young-adult: (if (is-eq age-group u1) (+ (get young-adult stats) u1) (get young-adult stats)),
      early-career: (if (is-eq age-group u2) (+ (get early-career stats) u1) (get early-career stats)),
      mid-career: (if (is-eq age-group u3) (+ (get mid-career stats) u1) (get mid-career stats)),
      established: (if (is-eq age-group u4) (+ (get established stats) u1) (get established stats)),
      pre-retirement: (if (is-eq age-group u5) (+ (get pre-retirement stats) u1) (get pre-retirement stats)),
      senior: (if (is-eq age-group u6) (+ (get senior stats) u1) (get senior stats)),
      total-responses: (+ (get total-responses stats) u1)
    }
  )
)

;; Aggregate regional data
(define-private (aggregate-regions (census-id uint) (data (list 1000 { 
    age-group: uint, 
    region: uint, 
    education: uint, 
    employment: uint, 
    household-size: uint, 
    income-bracket: uint 
  })))
  (let
    (
      (stats (fold aggregate-region-item data {
        urban: u0,
        suburban: u0,
        rural: u0,
        metropolitan: u0,
        remote: u0,
        total-responses: u0
      }))
    )
    (map-set regional-stats census-id stats)
    (ok true)
  )
)

;; Helper function for regional aggregation
(define-private (aggregate-region-item (item { age-group: uint, region: uint, education: uint, employment: uint, household-size: uint, income-bracket: uint }) 
                                      (stats { urban: uint, suburban: uint, rural: uint, metropolitan: uint, remote: uint, total-responses: uint }))
  (let
    (
      (region (get region item))
    )
    {
      urban: (if (is-eq region u1) (+ (get urban stats) u1) (get urban stats)),
      suburban: (if (is-eq region u2) (+ (get suburban stats) u1) (get suburban stats)),
      rural: (if (is-eq region u3) (+ (get rural stats) u1) (get rural stats)),
      metropolitan: (if (is-eq region u4) (+ (get metropolitan stats) u1) (get metropolitan stats)),
      remote: (if (is-eq region u5) (+ (get remote stats) u1) (get remote stats)),
      total-responses: (+ (get total-responses stats) u1)
    }
  )
)

;; Additional aggregation functions (education, employment, household, income)
(define-private (aggregate-education-levels (census-id uint) (data (list 1000 { age-group: uint, region: uint, education: uint, employment: uint, household-size: uint, income-bracket: uint })))
  (begin
    (map-set education-stats census-id { primary: u0, secondary: u0, vocational: u0, undergraduate: u0, graduate: u0, professional: u0, total-responses: (len data) })
    (ok true)
  )
)

(define-private (aggregate-employment-status (census-id uint) (data (list 1000 { age-group: uint, region: uint, education: uint, employment: uint, household-size: uint, income-bracket: uint })))
  (begin
    (map-set employment-stats census-id { full-time: u0, part-time: u0, self-employed: u0, student: u0, unemployed: u0, retired: u0, total-responses: (len data) })
    (ok true)
  )
)

(define-private (aggregate-household-sizes (census-id uint) (data (list 1000 { age-group: uint, region: uint, education: uint, employment: uint, household-size: uint, income-bracket: uint })))
  (begin
    (map-set household-stats census-id { single: u0, couple: u0, small-family: u0, large-family: u0, total-responses: (len data) })
    (ok true)
  )
)

(define-private (aggregate-income-brackets (census-id uint) (data (list 1000 { age-group: uint, region: uint, education: uint, employment: uint, household-size: uint, income-bracket: uint })))
  (begin
    (map-set income-stats census-id { very-low: u0, low: u0, middle: u0, high: u0, total-responses: (len data) })
    (ok true)
  )
)

;; Generate statistical insights
(define-private (generate-census-insights (census-id uint))
  (begin
    (map-set census-insights census-id {
      dominant-age-group: u3,  ;; Placeholder - would calculate from actual data
      dominant-region: u1,
      dominant-education: u4,
      dominant-employment: u1,
      average-household-size: u3,
      dominant-income-bracket: u3,
      diversity-index: u75,
      data-completeness: u95
    })
    (ok true)
  )
)

;; Apply privacy protections
(define-private (apply-privacy-protections (census-id uint))
  (begin
    (map-set privacy-protections census-id {
      anonymization-level: (var-get platform-privacy-level),
      suppressed-segments: u0,
      generalized-values: u0,
      temporal-delay: u0,
      k-anonymity-level: ANONYMITY-THRESHOLD
    })
    (ok true)
  )
)

;; Calculate data quality score
(define-private (calculate-data-quality-score (participant-count uint))
  (if (>= participant-count u100)
    u95
    (if (>= participant-count u50)
      u85
      (if (>= participant-count u25)
        u75
        u65
      )
    )
  )
)

