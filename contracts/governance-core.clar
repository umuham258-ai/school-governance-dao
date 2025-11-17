;; School Governance DAO Smart Contract
;; Enables parents and teachers to vote on resource allocation

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-member (err u101))
(define-constant err-already-member (err u102))
(define-constant err-invalid-proposal (err u103))
(define-constant err-proposal-expired (err u104))
(define-constant err-already-voted (err u105))
(define-constant err-proposal-not-passed (err u106))
(define-constant err-proposal-already-executed (err u107))
(define-constant err-insufficient-budget (err u108))
(define-constant err-invalid-role (err u109))
(define-constant err-proposal-still-active (err u110))
(define-constant err-invalid-amount (err u111))
(define-constant err-invalid-duration (err u112))
(define-constant err-member-suspended (err u113))
(define-constant err-invalid-vote (err u114))

;; Role types
(define-constant role-parent u1)
(define-constant role-teacher u2)
(define-constant role-admin u3)

;; Voting parameters
(define-constant voting-period u1440) ;; blocks (~10 days)
(define-constant quorum-percentage u30) ;; 30% of members must vote
(define-constant approval-threshold u60) ;; 60% approval needed

;; Data Variables
(define-data-var total-members uint u0)
(define-data-var total-proposals uint u0)
(define-data-var total-budget uint u1000000) ;; Total available budget in STX
(define-data-var allocated-budget uint u0)
(define-data-var proposal-counter uint u0)

;; Member structure
(define-map members
  principal
  {
    role: uint,
    voting-power: uint,
    joined-at: uint,
    is-active: bool,
    proposals-created: uint,
    votes-cast: uint
  }
)

;; Proposal structure
(define-map proposals
  uint
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    amount: uint,
    category: (string-ascii 50),
    start-block: uint,
    end-block: uint,
    votes-for: uint,
    votes-against: uint,
    total-votes: uint,
    executed: bool,
    passed: bool,
    total-voters: uint
  }
)

;; Vote tracking
(define-map votes
  { proposal-id: uint, voter: principal }
  { vote: bool, weight: uint, voted-at: uint }
)

;; Budget allocation tracking
(define-map budget-allocations
  uint
  {
    proposal-id: uint,
    amount: uint,
    allocated-at: uint,
    spent: uint,
    category: (string-ascii 50)
  }
)

;; Member activity log
(define-map member-activity
  { member: principal, activity-id: uint }
  { action: (string-ascii 50), timestamp: uint, details: (string-ascii 200) }
)

;; Private Functions

(define-private (calculate-voting-power (role uint))
  (if (is-eq role role-teacher)
    u2  ;; Teachers get 2x voting power
    u1  ;; Parents get 1x voting power
  )
)

(define-private (is-proposal-active (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) false))
    )
    (and
      (>= burn-block-height (get start-block proposal))
      (<= burn-block-height (get end-block proposal))
      (not (get executed proposal))
    )
  )
)

(define-private (calculate-quorum (total-voters uint))
  (let
    (
      (members-count (var-get total-members))
    )
    (>= (* total-voters u100) (* members-count quorum-percentage))
  )
)

(define-private (calculate-approval (votes-for uint) (total-votes uint))
  (if (> total-votes u0)
    (>= (* votes-for u100) (* total-votes approval-threshold))
    false
  )
)

(define-private (record-activity (member principal) (action (string-ascii 50)) (details (string-ascii 200)))
  (let
    (
      (member-data (unwrap! (map-get? members member) false))
      (activity-count (+ (get proposals-created member-data) (get votes-cast member-data)))
    )
    (map-set member-activity
      { member: member, activity-id: activity-count }
      { action: action, timestamp: burn-block-height, details: details }
    )
    true
  )
)

;; Public Functions

;; Register new member
(define-public (register-member (member principal) (role uint))
  (begin
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender member)) err-owner-only)
    (asserts! (is-none (map-get? members member)) err-already-member)
    (asserts! (or (is-eq role role-parent) (is-eq role role-teacher)) err-invalid-role)
    (map-set members member
      {
        role: role,
        voting-power: (calculate-voting-power role),
        joined-at: burn-block-height,
        is-active: true,
        proposals-created: u0,
        votes-cast: u0
      }
    )
    (var-set total-members (+ (var-get total-members) u1))
    (ok true)
  )
)

;; Update member status
(define-public (update-member-status (member principal) (is-active bool))
  (let
    (
      (member-data (unwrap! (map-get? members member) err-not-member))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set members member
      (merge member-data { is-active: is-active })
    )
    (ok true)
  )
)

;; Create proposal
(define-public (create-proposal 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (amount uint)
    (category (string-ascii 50))
    (duration uint)
  )
  (let
    (
      (proposer-data (unwrap! (map-get? members tx-sender) err-not-member))
      (proposal-id (+ (var-get proposal-counter) u1))
      (start-block burn-block-height)
      (end-block (+ burn-block-height duration))
    )
    (asserts! (get is-active proposer-data) err-member-suspended)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (> duration u0) err-invalid-duration)
    (asserts! (<= duration voting-period) err-invalid-duration)
    (asserts! (<= (+ (var-get allocated-budget) amount) (var-get total-budget)) err-insufficient-budget)
    
    (map-set proposals proposal-id
      {
        proposer: tx-sender,
        title: title,
        description: description,
        amount: amount,
        category: category,
        start-block: start-block,
        end-block: end-block,
        votes-for: u0,
        votes-against: u0,
        total-votes: u0,
        executed: false,
        passed: false,
        total-voters: u0
      }
    )
    
    (map-set members tx-sender
      (merge proposer-data { proposals-created: (+ (get proposals-created proposer-data) u1) })
    )
    
    (var-set proposal-counter proposal-id)
    (var-set total-proposals (+ (var-get total-proposals) u1))
    (record-activity tx-sender "proposal-created" "New resource allocation proposal")
    (ok proposal-id)
  )
)

;; Cast vote on proposal
(define-public (cast-vote (proposal-id uint) (vote-for bool))
  (let
    (
      (voter-data (unwrap! (map-get? members tx-sender) err-not-member))
      (proposal (unwrap! (map-get? proposals proposal-id) err-invalid-proposal))
      (voting-power (get voting-power voter-data))
    )
    (asserts! (get is-active voter-data) err-member-suspended)
    (asserts! (is-proposal-active proposal-id) err-proposal-expired)
    (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: tx-sender })) err-already-voted)
    
    (map-set votes
      { proposal-id: proposal-id, voter: tx-sender }
      { vote: vote-for, weight: voting-power, voted-at: burn-block-height }
    )
    
    (map-set proposals proposal-id
      (merge proposal {
        votes-for: (if vote-for (+ (get votes-for proposal) voting-power) (get votes-for proposal)),
        votes-against: (if vote-for (get votes-against proposal) (+ (get votes-against proposal) voting-power)),
        total-votes: (+ (get total-votes proposal) voting-power),
        total-voters: (+ (get total-voters proposal) u1)
      })
    )
    
    (map-set members tx-sender
      (merge voter-data { votes-cast: (+ (get votes-cast voter-data) u1) })
    )
    
    (record-activity tx-sender "vote-cast" "Voted on proposal")
    (ok true)
  )
)

;; Execute proposal after voting period
(define-public (execute-proposal (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) err-invalid-proposal))
      (current-block burn-block-height)
    )
    (asserts! (not (get executed proposal)) err-proposal-already-executed)
    (asserts! (> current-block (get end-block proposal)) err-proposal-still-active)
    
    (let
      (
        (quorum-met (calculate-quorum (get total-voters proposal)))
        (approved (calculate-approval (get votes-for proposal) (get total-votes proposal)))
        (passed (and quorum-met approved))
      )
      (map-set proposals proposal-id
        (merge proposal { executed: true, passed: passed })
      )
      
      (if passed
        (begin
          (var-set allocated-budget (+ (var-get allocated-budget) (get amount proposal)))
          (map-set budget-allocations proposal-id
            {
              proposal-id: proposal-id,
              amount: (get amount proposal),
              allocated-at: burn-block-height,
              spent: u0,
              category: (get category proposal)
            }
          )
          (ok { executed: true, passed: true })
        )
        (ok { executed: true, passed: false })
      )
    )
  )
)

;; Update budget allocation
(define-public (update-total-budget (new-budget uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (>= new-budget (var-get allocated-budget)) err-insufficient-budget)
    (var-set total-budget new-budget)
    (ok true)
  )
)

;; Record spending from allocation
(define-public (record-spending (proposal-id uint) (amount uint))
  (let
    (
      (allocation (unwrap! (map-get? budget-allocations proposal-id) err-invalid-proposal))
      (proposal (unwrap! (map-get? proposals proposal-id) err-invalid-proposal))
    )
    (asserts! (is-eq tx-sender (get proposer proposal)) err-owner-only)
    (asserts! (<= (+ (get spent allocation) amount) (get amount allocation)) err-insufficient-budget)
    
    (map-set budget-allocations proposal-id
      (merge allocation { spent: (+ (get spent allocation) amount) })
    )
    (ok true)
  )
)

;; Read-only functions

(define-read-only (get-member (member principal))
  (map-get? members member)
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (get-budget-allocation (proposal-id uint))
  (map-get? budget-allocations proposal-id)
)

(define-read-only (get-total-members)
  (ok (var-get total-members))
)

(define-read-only (get-total-proposals)
  (ok (var-get total-proposals))
)

(define-read-only (get-available-budget)
  (ok (- (var-get total-budget) (var-get allocated-budget)))
)

(define-read-only (get-allocated-budget)
  (ok (var-get allocated-budget))
)

(define-read-only (get-total-budget)
  (ok (var-get total-budget))
)

(define-read-only (is-member (address principal))
  (is-some (map-get? members address))
)

(define-read-only (has-voted (proposal-id uint) (voter principal))
  (is-some (map-get? votes { proposal-id: proposal-id, voter: voter }))
)

(define-read-only (get-proposal-status (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) (err err-invalid-proposal)))
    )
    (ok {
      is-active: (is-proposal-active proposal-id),
      executed: (get executed proposal),
      passed: (get passed proposal),
      votes-for: (get votes-for proposal),
      votes-against: (get votes-against proposal),
      total-votes: (get total-votes proposal)
    })
  )
)

(define-read-only (get-member-activity (member principal) (activity-id uint))
  (map-get? member-activity { member: member, activity-id: activity-id })
)

(define-read-only (calculate-proposal-result (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) (err err-invalid-proposal)))
      (quorum-met (calculate-quorum (get total-voters proposal)))
      (approved (calculate-approval (get votes-for proposal) (get total-votes proposal)))
    )
    (ok {
      quorum-met: quorum-met,
      approved: approved,
      would-pass: (and quorum-met approved)
    })
  )
)

;; title: governance-core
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

