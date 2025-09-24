;; Space Weather Preparedness Rewards Smart Contract
;; Manages token incentives for infrastructure hardening, backup system maintenance, and education
;; Provides community preparedness initiatives without cross-contract dependencies

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_INVALID_INPUT (err u400))
(define-constant ERR_INSUFFICIENT_BALANCE (err u402))
(define-constant ERR_REWARD_ALREADY_CLAIMED (err u409))

;; Token and reward definitions
(define-fungible-token preparedness-token)

;; Participant registry
(define-map participants
    { participant: principal }
    {
        name: (string-ascii 60),
        organization: (string-ascii 80),
        registration-date: uint,
        reputation-score: uint,
        total-rewards-earned: uint,
        active: bool
    }
)

;; Preparedness activities tracking
(define-map preparedness-activities
    { activity-id: uint }
    {
        participant: principal,
        activity-type: (string-ascii 50),
        description: (string-ascii 150),
        completion-date: uint,
        verification-status: (string-ascii 20),
        reward-amount: uint,
        impact-score: uint,
        verified-by: (optional principal)
    }
)

;; Infrastructure hardening projects
(define-map hardening-projects
    { project-id: uint }
    {
        participant: principal,
        project-name: (string-ascii 80),
        infrastructure-type: (string-ascii 40),
        investment-amount: uint,
        effectiveness-rating: uint,
        completion-percentage: uint,
        reward-tier: uint,
        started-date: uint,
        estimated-completion: uint
    }
)

;; Education programs
(define-map education-programs
    { program-id: uint }
    {
        organizer: principal,
        program-name: (string-ascii 100),
        target-audience: (string-ascii 60),
        participants-count: uint,
        content-quality: uint,
        completion-rate: uint,
        reward-multiplier: uint,
        program-date: uint
    }
)

;; Backup system maintenance records
(define-map backup-maintenance
    { maintenance-id: uint }
    {
        participant: principal,
        system-type: (string-ascii 50),
        maintenance-type: (string-ascii 40),
        frequency: (string-ascii 20),
        last-maintenance: uint,
        next-scheduled: uint,
        reliability-score: uint,
        reward-points: uint
    }
)

;; Contract state variables
(define-data-var next-activity-id uint u1)
(define-data-var next-project-id uint u1)
(define-data-var next-program-id uint u1)
(define-data-var next-maintenance-id uint u1)
(define-data-var total-rewards-distributed uint u0)
(define-data-var contract-active bool true)
(define-data-var base-reward-amount uint u1000)
(define-data-var total-participants uint u0)

;; Authorization functions
(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT_OWNER)
)

(define-private (is-registered-participant)
    (is-some (map-get? participants { participant: tx-sender }))
)

;; Participant management functions
(define-public (register-participant
    (name (string-ascii 60))
    (organization (string-ascii 80))
)
    (begin
        (asserts! (var-get contract-active) (err u503))
        (asserts! (> (len name) u0) ERR_INVALID_INPUT)
        (asserts! (> (len organization) u0) ERR_INVALID_INPUT)
        (asserts! (is-none (map-get? participants { participant: tx-sender })) (err u409))
        
        (map-set participants { participant: tx-sender }
            {
                name: name,
                organization: organization,
                registration-date: stacks-block-height,
                reputation-score: u100,
                total-rewards-earned: u0,
                active: true
            }
        )
        
        ;; Mint registration bonus tokens
        (try! (ft-mint? preparedness-token u500 tx-sender))
        (var-set total-participants (+ (var-get total-participants) u1))
        (ok true)
    )
)

;; Activity logging and rewards
(define-public (log-preparedness-activity
    (activity-type (string-ascii 50))
    (description (string-ascii 150))
    (impact-score uint)
)
    (let
        (
            (activity-id (var-get next-activity-id))
            (reward-amount (calculate-activity-reward activity-type impact-score))
        )
        (asserts! (is-registered-participant) ERR_UNAUTHORIZED)
        (asserts! (> (len activity-type) u0) ERR_INVALID_INPUT)
        (asserts! (> (len description) u0) ERR_INVALID_INPUT)
        (asserts! (and (>= impact-score u1) (<= impact-score u10)) ERR_INVALID_INPUT)
        
        (map-set preparedness-activities { activity-id: activity-id }
            {
                participant: tx-sender,
                activity-type: activity-type,
                description: description,
                completion-date: stacks-block-height,
                verification-status: "pending",
                reward-amount: reward-amount,
                impact-score: impact-score,
                verified-by: none
            }
        )
        
        (var-set next-activity-id (+ activity-id u1))
        (ok { activity-id: activity-id, reward-amount: reward-amount })
    )
)

;; Infrastructure hardening project management
(define-public (register-hardening-project
    (project-name (string-ascii 80))
    (infrastructure-type (string-ascii 40))
    (investment-amount uint)
    (effectiveness-rating uint)
    (estimated-completion uint)
)
    (let ((project-id (var-get next-project-id)))
        (asserts! (is-registered-participant) ERR_UNAUTHORIZED)
        (asserts! (> (len project-name) u0) ERR_INVALID_INPUT)
        (asserts! (> (len infrastructure-type) u0) ERR_INVALID_INPUT)
        (asserts! (> investment-amount u0) ERR_INVALID_INPUT)
        (asserts! (<= effectiveness-rating u10) ERR_INVALID_INPUT)
        (asserts! (> estimated-completion stacks-block-height) ERR_INVALID_INPUT)
        
        (map-set hardening-projects { project-id: project-id }
            {
                participant: tx-sender,
                project-name: project-name,
                infrastructure-type: infrastructure-type,
                investment-amount: investment-amount,
                effectiveness-rating: effectiveness-rating,
                completion-percentage: u0,
                reward-tier: (calculate-reward-tier investment-amount effectiveness-rating),
                started-date: stacks-block-height,
                estimated-completion: estimated-completion
            }
        )
        
        (var-set next-project-id (+ project-id u1))
        (ok project-id)
    )
)

;; Education program management
(define-public (organize-education-program
    (program-name (string-ascii 100))
    (target-audience (string-ascii 60))
    (participants-count uint)
    (content-quality uint)
    (completion-rate uint)
)
    (let
        (
            (program-id (var-get next-program-id))
            (reward-multiplier (calculate-education-multiplier participants-count content-quality completion-rate))
        )
        (asserts! (is-registered-participant) ERR_UNAUTHORIZED)
        (asserts! (> (len program-name) u0) ERR_INVALID_INPUT)
        (asserts! (> (len target-audience) u0) ERR_INVALID_INPUT)
        (asserts! (> participants-count u0) ERR_INVALID_INPUT)
        (asserts! (<= content-quality u10) ERR_INVALID_INPUT)
        (asserts! (<= completion-rate u100) ERR_INVALID_INPUT)
        
        (map-set education-programs { program-id: program-id }
            {
                organizer: tx-sender,
                program-name: program-name,
                target-audience: target-audience,
                participants-count: participants-count,
                content-quality: content-quality,
                completion-rate: completion-rate,
                reward-multiplier: reward-multiplier,
                program-date: stacks-block-height
            }
        )
        
        (var-set next-program-id (+ program-id u1))
        (ok { program-id: program-id, reward-multiplier: reward-multiplier })
    )
)

;; Backup system maintenance tracking
(define-public (log-backup-maintenance
    (system-type (string-ascii 50))
    (maintenance-type (string-ascii 40))
    (frequency (string-ascii 20))
    (next-scheduled uint)
    (reliability-score uint)
)
    (let
        (
            (maintenance-id (var-get next-maintenance-id))
            (reward-points (calculate-maintenance-rewards frequency reliability-score))
        )
        (asserts! (is-registered-participant) ERR_UNAUTHORIZED)
        (asserts! (> (len system-type) u0) ERR_INVALID_INPUT)
        (asserts! (> (len maintenance-type) u0) ERR_INVALID_INPUT)
        (asserts! (> next-scheduled stacks-block-height) ERR_INVALID_INPUT)
        (asserts! (<= reliability-score u100) ERR_INVALID_INPUT)
        
        (map-set backup-maintenance { maintenance-id: maintenance-id }
            {
                participant: tx-sender,
                system-type: system-type,
                maintenance-type: maintenance-type,
                frequency: frequency,
                last-maintenance: stacks-block-height,
                next-scheduled: next-scheduled,
                reliability-score: reliability-score,
                reward-points: reward-points
            }
        )
        
        (var-set next-maintenance-id (+ maintenance-id u1))
        (ok { maintenance-id: maintenance-id, reward-points: reward-points })
    )
)

;; Reward calculation functions
(define-private (calculate-activity-reward (activity-type (string-ascii 50)) (impact-score uint))
    (let
        (
            (base-amount (var-get base-reward-amount))
            (type-multiplier
                (if (is-eq activity-type "infrastructure-hardening") u3
                    (if (is-eq activity-type "backup-system-maintenance") u2
                        (if (is-eq activity-type "education-program") u2
                            (if (is-eq activity-type "community-outreach") u1 u1)
                        )
                    )
                )
            )
        )
        (* base-amount type-multiplier impact-score)
    )
)

(define-private (calculate-reward-tier (investment uint) (effectiveness uint))
    (let ((score (+ (/ investment u10000) effectiveness)))
        (if (>= score u15) u5
            (if (>= score u12) u4
                (if (>= score u9) u3
                    (if (>= score u6) u2 u1)
                )
            )
        )
    )
)

(define-private (calculate-education-multiplier (participant-count uint) (quality uint) (completion uint))
    (let
        (
            (base-multiplier u1)
            (participant-bonus (/ participant-count u10))
            (quality-bonus (/ quality u2))
            (completion-bonus (/ completion u20))
        )
        (+ base-multiplier participant-bonus quality-bonus completion-bonus)
    )
)

(define-private (calculate-maintenance-rewards (frequency (string-ascii 20)) (reliability uint))
    (let
        (
            (frequency-score
                (if (is-eq frequency "daily") u5
                    (if (is-eq frequency "weekly") u4
                        (if (is-eq frequency "monthly") u3
                            (if (is-eq frequency "quarterly") u2 u1)
                        )
                    )
                )
            )
        )
        (+ (* frequency-score u100) (* reliability u10))
    )
)

;; Verification and reward distribution
(define-public (verify-and-reward-activity (activity-id uint) (approved bool))
    (let
        (
            (activity (unwrap! (map-get? preparedness-activities { activity-id: activity-id }) ERR_NOT_FOUND))
            (participant (get participant activity))
            (reward-amount (get reward-amount activity))
        )
        (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get verification-status activity) "pending") ERR_REWARD_ALREADY_CLAIMED)
        
        (if approved
            (begin
                ;; Mint reward tokens
                (try! (ft-mint? preparedness-token reward-amount participant))
                
                ;; Update participant statistics
                (map-set participants { participant: participant }
                    (merge (unwrap-panic (map-get? participants { participant: participant }))
                        {
                            total-rewards-earned: (+ (get total-rewards-earned (unwrap-panic (map-get? participants { participant: participant }))) reward-amount),
                            reputation-score: (if (< (+ (get reputation-score (unwrap-panic (map-get? participants { participant: participant }))) u10) u1000) (+ (get reputation-score (unwrap-panic (map-get? participants { participant: participant }))) u10) u1000)
                        }
                    )
                )
                
                ;; Update activity status
                (map-set preparedness-activities { activity-id: activity-id }
                    (merge activity { verification-status: "approved", verified-by: (some tx-sender) })
                )
                
                (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) reward-amount))
            )
            ;; Rejected
            (map-set preparedness-activities { activity-id: activity-id }
                (merge activity { verification-status: "rejected", verified-by: (some tx-sender) })
            )
        )
        
        (ok approved)
    )
)

;; Query functions
(define-read-only (get-participant (participant principal))
    (map-get? participants { participant: participant })
)

(define-read-only (get-preparedness-activity (activity-id uint))
    (map-get? preparedness-activities { activity-id: activity-id })
)

(define-read-only (get-hardening-project (project-id uint))
    (map-get? hardening-projects { project-id: project-id })
)

(define-read-only (get-education-program (program-id uint))
    (map-get? education-programs { program-id: program-id })
)

(define-read-only (get-maintenance-record (maintenance-id uint))
    (map-get? backup-maintenance { maintenance-id: maintenance-id })
)

(define-read-only (get-token-balance (holder principal))
    (ft-get-balance preparedness-token holder)
)

(define-read-only (get-contract-stats)
    {
        active: (var-get contract-active),
        total-participants: (var-get total-participants),
        total-rewards-distributed: (var-get total-rewards-distributed),
        base-reward-amount: (var-get base-reward-amount)
    }
)

;; Administrative functions
(define-public (set-base-reward-amount (amount uint))
    (begin
        (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
        (asserts! (> amount u0) ERR_INVALID_INPUT)
        (var-set base-reward-amount amount)
        (ok true)
    )
)

(define-public (toggle-contract-status)
    (begin
        (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
        (var-set contract-active (not (var-get contract-active)))
        (ok (var-get contract-active))
    )
)

;; Emergency functions
(define-public (emergency-mint (recipient principal) (amount uint))
    (begin
        (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
        (try! (ft-mint? preparedness-token amount recipient))
        (ok true)
    )
)

;; title: space-weather-preparedness-rewards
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

