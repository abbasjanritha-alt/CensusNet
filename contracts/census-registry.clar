;; Census Registry Contract
;; Blockchain Census - Manages census campaigns and participant registration

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-PARAMETER (err u103))
(define-constant ERR-CENSUS-CLOSED (err u104))
(define-constant ERR-CENSUS-NOT-ACTIVE (err u105))
(define-constant ERR-ALREADY-PARTICIPATED (err u106))
(define-constant ERR-INVALID-DEMOGRAPHIC-DATA (err u107))
(define-constant ERR-COMMITMENT-FAILED (err u108))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-CENSUS-DURATION u144000) ;; ~100 days in blocks
(define-constant MIN-CENSUS-DURATION u1008) ;; ~1 week in blocks
(define-constant COMMITMENT-REVEAL-WINDOW u2016) ;; ~2 weeks in blocks

;; Census status constants
(define-constant STATUS-DRAFT u0)
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-CLOSED u2)
(define-constant STATUS-FINALIZED u3)

;; Demographic category constants
(define-constant AGE-YOUNG-ADULT u1)  ;; 18-25
(define-constant AGE-EARLY-CAREER u2) ;; 26-35
(define-constant AGE-MID-CAREER u3)   ;; 36-45
(define-constant AGE-ESTABLISHED u4)  ;; 46-55
(define-constant AGE-PRE-RETIREMENT u5) ;; 56-65
(define-constant AGE-SENIOR u6)       ;; 65+

(define-constant REGION-URBAN u1)
(define-constant REGION-SUBURBAN u2)
(define-constant REGION-RURAL u3)
(define-constant REGION-METROPOLITAN u4)
(define-constant REGION-REMOTE u5)

(define-constant EDUCATION-PRIMARY u1)
(define-constant EDUCATION-SECONDARY u2)
(define-constant EDUCATION-VOCATIONAL u3)
(define-constant EDUCATION-UNDERGRADUATE u4)
(define-constant EDUCATION-GRADUATE u5)
(define-constant EDUCATION-PROFESSIONAL u6)

(define-constant EMPLOYMENT-FULL-TIME u1)
(define-constant EMPLOYMENT-PART-TIME u2)
(define-constant EMPLOYMENT-SELF-EMPLOYED u3)
(define-constant EMPLOYMENT-STUDENT u4)
(define-constant EMPLOYMENT-UNEMPLOYED u5)
(define-constant EMPLOYMENT-RETIRED u6)

;; Data variables
(define-data-var next-census-id uint u1)
(define-data-var total-census-campaigns uint u0)
(define-data-var total-participants uint u0)
(define-data-var platform-admin principal tx-sender)

;; Census campaign structure
(define-map census-campaigns
  uint ;; census-id
  {
    organizer: principal,
    title: (string-ascii 256),
    description: (string-utf8 1024),
    status: uint,
    start-block: uint,
    end-block: uint,
    reveal-deadline: uint,
    participant-count: uint,
    commitment-count: uint,
    reveal-count: uint,
    target-demographics: (list 10 uint),
    privacy-level: uint,
    created-at: uint
  }
)

;; Participant commitments (cryptographic commitments to demographic data)
(define-map participant-commitments
  { census-id: uint, participant: principal }
  {
    commitment-hash: (buff 32),
    committed-at: uint,
    revealed: bool,
    reveal-data: (optional {
      age-group: uint,
      region: uint,
      education: uint,
      employment: uint,
      household-size: uint,
      income-bracket: uint
    })
  }
)

;; Anonymous participation tracking (prevents double participation)
(define-map participation-tracker
  { census-id: uint, commitment-hash: (buff 32) }
  bool
)

;; Census organizer registry
(define-map census-organizers
  principal
  {
    name: (string-ascii 128),
    organization: (string-ascii 256),
    verified: bool,
    campaigns-created: uint,
    total-participants: uint,
    reputation-score: uint
  }
)

;; Demographic validation rules
(define-map demographic-validators
  (string-ascii 32)
  { min-value: uint, max-value: uint }
)

;; Initialize demographic validators
(map-set demographic-validators "age-group" { min-value: AGE-YOUNG-ADULT, max-value: AGE-SENIOR })
(map-set demographic-validators "region" { min-value: REGION-URBAN, max-value: REGION-REMOTE })
(map-set demographic-validators "education" { min-value: EDUCATION-PRIMARY, max-value: EDUCATION-PROFESSIONAL })
(map-set demographic-validators "employment" { min-value: EMPLOYMENT-FULL-TIME, max-value: EMPLOYMENT-RETIRED })
(map-set demographic-validators "household-size" { min-value: u1, max-value: u10 })
(map-set demographic-validators "income-bracket" { min-value: u1, max-value: u8 })

;; Public functions

;; Create a new census campaign
(define-public (create-census-campaign
    (title (string-ascii 256))
    (description (string-utf8 1024))
    (duration uint)
    (target-demographics (list 10 uint))
    (privacy-level uint)
  )
  (let
    (
      (census-id (var-get next-census-id))
      (start-block burn-block-height)
      (end-block (+ start-block duration))
      (reveal-deadline (+ end-block COMMITMENT-REVEAL-WINDOW))
    )
    (asserts! (>= duration MIN-CENSUS-DURATION) ERR-INVALID-PARAMETER)
    (asserts! (<= duration MAX-CENSUS-DURATION) ERR-INVALID-PARAMETER)
    (asserts! (and (>= privacy-level u1) (<= privacy-level u3)) ERR-INVALID-PARAMETER)
    
    ;; Create census campaign
    (map-set census-campaigns census-id {
      organizer: tx-sender,
      title: title,
      description: description,
      status: STATUS-DRAFT,
      start-block: start-block,
      end-block: end-block,
      reveal-deadline: reveal-deadline,
      participant-count: u0,
      commitment-count: u0,
      reveal-count: u0,
      target-demographics: target-demographics,
      privacy-level: privacy-level,
      created-at: burn-block-height
    })
    
    ;; Update organizer profile
    (update-organizer-profile tx-sender)
    
    ;; Update counters
    (var-set next-census-id (+ census-id u1))
    (var-set total-census-campaigns (+ (var-get total-census-campaigns) u1))
    
    (ok census-id)
  )
)

;; Activate a census campaign
(define-public (activate-census-campaign (census-id uint))
  (let
    (
      (campaign (unwrap! (map-get? census-campaigns census-id) ERR-NOT-FOUND))
    )
    (asserts! (is-eq (get organizer campaign) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status campaign) STATUS-DRAFT) ERR-INVALID-PARAMETER)
    
    ;; Activate the campaign
    (map-set census-campaigns census-id
      (merge campaign { status: STATUS-ACTIVE })
    )
    
    (ok true)
  )
)

;; Submit demographic commitment (anonymous participation)
(define-public (submit-demographic-commitment
    (census-id uint)
    (commitment-hash (buff 32))
  )
  (let
    (
      (campaign (unwrap! (map-get? census-campaigns census-id) ERR-NOT-FOUND))
      (existing-commitment (map-get? participant-commitments { census-id: census-id, participant: tx-sender }))
    )
    (asserts! (is-eq (get status campaign) STATUS-ACTIVE) ERR-CENSUS-NOT-ACTIVE)
    (asserts! (<= burn-block-height (get end-block campaign)) ERR-CENSUS-CLOSED)
    (asserts! (is-none existing-commitment) ERR-ALREADY-PARTICIPATED)
    (asserts! (is-none (map-get? participation-tracker { census-id: census-id, commitment-hash: commitment-hash })) ERR-ALREADY-PARTICIPATED)
    
    ;; Record commitment
    (map-set participant-commitments { census-id: census-id, participant: tx-sender } {
      commitment-hash: commitment-hash,
      committed-at: burn-block-height,
      revealed: false,
      reveal-data: none
    })
    
    ;; Track anonymous participation
    (map-set participation-tracker { census-id: census-id, commitment-hash: commitment-hash } true)
    
    ;; Update campaign counters
    (map-set census-campaigns census-id
      (merge campaign {
        participant-count: (+ (get participant-count campaign) u1),
        commitment-count: (+ (get commitment-count campaign) u1)
      })
    )
    
    ;; Update global counter
    (var-set total-participants (+ (var-get total-participants) u1))
    
    (ok true)
  )
)

;; Reveal demographic data (commitment reveal phase)
(define-public (reveal-demographic-data
    (census-id uint)
    (age-group uint)
    (region uint)
    (education uint)
    (employment uint)
    (household-size uint)
    (income-bracket uint)
    (nonce uint)
  )
  (let
    (
      (campaign (unwrap! (map-get? census-campaigns census-id) ERR-NOT-FOUND))
      (commitment (unwrap! (map-get? participant-commitments { census-id: census-id, participant: tx-sender }) ERR-NOT-FOUND))
      (reveal-hash (sha256 (concat
        (concat 
          (concat (unwrap-panic (to-consensus-buff? age-group)) (unwrap-panic (to-consensus-buff? region)))
          (concat (unwrap-panic (to-consensus-buff? education)) (unwrap-panic (to-consensus-buff? employment))))
        (concat (unwrap-panic (to-consensus-buff? household-size)) (unwrap-panic (to-consensus-buff? income-bracket)))
      )))
    )
    (asserts! (> burn-block-height (get end-block campaign)) ERR-CENSUS-NOT-ACTIVE)
    (asserts! (<= burn-block-height (get reveal-deadline campaign)) ERR-CENSUS-CLOSED)
    (asserts! (is-eq (get revealed commitment) false) ERR-ALREADY-PARTICIPATED)
    (asserts! (is-eq (get commitment-hash commitment) reveal-hash) ERR-COMMITMENT-FAILED)
    
    ;; Validate demographic data
    (asserts! (validate-demographic-value "age-group" age-group) ERR-INVALID-DEMOGRAPHIC-DATA)
    (asserts! (validate-demographic-value "region" region) ERR-INVALID-DEMOGRAPHIC-DATA)
    (asserts! (validate-demographic-value "education" education) ERR-INVALID-DEMOGRAPHIC-DATA)
    (asserts! (validate-demographic-value "employment" employment) ERR-INVALID-DEMOGRAPHIC-DATA)
    (asserts! (validate-demographic-value "household-size" household-size) ERR-INVALID-DEMOGRAPHIC-DATA)
    (asserts! (validate-demographic-value "income-bracket" income-bracket) ERR-INVALID-DEMOGRAPHIC-DATA)
    
    ;; Record revealed data
    (map-set participant-commitments { census-id: census-id, participant: tx-sender }
      (merge commitment {
        revealed: true,
        reveal-data: (some {
          age-group: age-group,
          region: region,
          education: education,
          employment: employment,
          household-size: household-size,
          income-bracket: income-bracket
        })
      })
    )
    
    ;; Update campaign reveal count
    (map-set census-campaigns census-id
      (merge campaign { reveal-count: (+ (get reveal-count campaign) u1) })
    )
    
    (ok true)
  )
)

;; Close census campaign
(define-public (close-census-campaign (census-id uint))
  (let
    (
      (campaign (unwrap! (map-get? census-campaigns census-id) ERR-NOT-FOUND))
    )
    (asserts! (is-eq (get organizer campaign) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status campaign) STATUS-ACTIVE) ERR-INVALID-PARAMETER)
    (asserts! (> burn-block-height (get end-block campaign)) ERR-CENSUS-NOT-ACTIVE)
    
    ;; Close the campaign
    (map-set census-campaigns census-id
      (merge campaign { status: STATUS-CLOSED })
    )
    
    (ok true)
  )
)

;; Read-only functions

;; Get census campaign details
(define-read-only (get-census-campaign (census-id uint))
  (map-get? census-campaigns census-id)
)

;; Get participant commitment
(define-read-only (get-participant-commitment (census-id uint) (participant principal))
  (map-get? participant-commitments { census-id: census-id, participant: participant })
)

;; Get organizer profile
(define-read-only (get-organizer-profile (organizer principal))
  (map-get? census-organizers organizer)
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  {
    total-campaigns: (var-get total-census-campaigns),
    total-participants: (var-get total-participants),
    next-census-id: (var-get next-census-id),
    platform-admin: (var-get platform-admin)
  }
)

;; Check if demographic value is valid
(define-read-only (is-valid-demographic-value (category (string-ascii 32)) (value uint))
  (validate-demographic-value category value)
)

;; Get demographic validation rules
(define-read-only (get-demographic-validator (category (string-ascii 32)))
  (map-get? demographic-validators category)
)

;; Private functions

;; Validate demographic value against rules
(define-private (validate-demographic-value (category (string-ascii 32)) (value uint))
  (match (map-get? demographic-validators category)
    validator (and (>= value (get min-value validator)) (<= value (get max-value validator)))
    false
  )
)

;; Update organizer profile
(define-private (update-organizer-profile (organizer principal))
  (let
    (
      (current-profile (default-to {
        name: "",
        organization: "",
        verified: false,
        campaigns-created: u0,
        total-participants: u0,
        reputation-score: u100
      } (map-get? census-organizers organizer)))
    )
    (map-set census-organizers organizer
      (merge current-profile {
        campaigns-created: (+ (get campaigns-created current-profile) u1)
      })
    )
  )
)

;; Convert integer to ASCII for hashing
(define-private (uint-to-ascii (value uint))
  (if (is-eq value u0) "0"
  (if (is-eq value u1) "1"
  (if (is-eq value u2) "2"
  (if (is-eq value u3) "3"
  (if (is-eq value u4) "4"
  (if (is-eq value u5) "5"
  (if (is-eq value u6) "6"
  (if (is-eq value u7) "7"
  (if (is-eq value u8) "8"
  (if (is-eq value u9) "9"
  "X"))))))))))
)

