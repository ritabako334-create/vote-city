;; VoteCity - Blockchain City Voting Ledger
;; A decentralized municipal referendum system

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-REGISTERED (err u101))
(define-constant ERR-NOT-REGISTERED (err u102))
(define-constant ERR-REFERENDUM-NOT-FOUND (err u103))
(define-constant ERR-VOTING-NOT-ACTIVE (err u104))
(define-constant ERR-ALREADY-VOTED (err u105))
(define-constant ERR-INVALID-VOTE-OPTION (err u106))
(define-constant ERR-QUORUM-NOT-MET (err u107))
(define-constant ERR-ALREADY-FINALIZED (err u108))
(define-constant ERR-NOT-FINALIZED (err u109))
(define-constant ERR-INVALID-PARAMETERS (err u110))
(define-constant ERR-REFERENDUM-EXPIRED (err u111))
(define-constant ERR-CONTRACT-PAUSED (err u112))

;; Referendum types
(define-constant TYPE-STANDARD u1)
(define-constant TYPE-EMERGENCY u2)
(define-constant TYPE-BUDGET u3)

;; Vote options
(define-constant VOTE-YES u1)
(define-constant VOTE-NO u2)
(define-constant VOTE-ABSTAIN u3)

;; Data Variables
(define-data-var contract-paused bool false)
(define-data-var referendum-nonce uint u0)
(define-data-var total-registered-citizens uint u0)
(define-data-var base-voting-power uint u100)
(define-data-var participation-reward uint u10)

;; Data Maps

;; Citizen registry
(define-map citizens
  principal
  {
    registered-at: uint,
    participation-score: uint,
    total-votes-cast: uint,
    is-active: bool
  }
)

;; Referendum storage
(define-map referendums
  uint
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    creator: principal,
    referendum-type: uint,
    start-block: uint,
    end-block: uint,
    quorum-percentage: uint,
    yes-votes: uint,
    no-votes: uint,
    abstain-votes: uint,
    total-votes: uint,
    is-active: bool,
    is-finalized: bool,
    passed: bool
  }
)

;; Track individual votes
(define-map votes
  { referendum-id: uint, voter: principal }
  {
    vote-option: uint,
    voting-power: uint,
    voted-at: uint
  }
)

;; Admin registry
(define-map admins principal bool)

;; Initialize contract owner as admin
(map-set admins CONTRACT-OWNER true)

;; Private Functions

(define-private (is-admin (user principal))
  (default-to false (map-get? admins user))
)

(define-private (calculate-voting-power (citizen principal))
  (let
    (
      (citizen-data (unwrap! (map-get? citizens citizen) u0))
      (base-power (var-get base-voting-power))
      (participation-bonus (get participation-score citizen-data))
    )
    (+ base-power participation-bonus)
  )
)

(define-private (is-voting-active (referendum-id uint))
  (let
    (
      (referendum (unwrap! (map-get? referendums referendum-id) false))
    )
    (and
      (get is-active referendum)
      (>= burn-block-height (get start-block referendum))
      (<= burn-block-height (get end-block referendum))
      (not (get is-finalized referendum))
    )
  )
)

(define-private (calculate-required-quorum (referendum-id uint))
  (let
    (
      (referendum (unwrap! (map-get? referendums referendum-id) u0))
      (total-citizens (var-get total-registered-citizens))
      (quorum-pct (get quorum-percentage referendum))
    )
    (/ (* total-citizens quorum-pct) u100)
  )
)

;; Public Functions

;; Citizen registration
(define-public (register-citizen)
  (let
    (
      (caller tx-sender)
      (existing (map-get? citizens caller))
    )
    (asserts! (is-none existing) ERR-ALREADY-REGISTERED)
    (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
    
    (map-set citizens caller {
      registered-at: burn-block-height,
      participation-score: u0,
      total-votes-cast: u0,
      is-active: true
    })
    
    (var-set total-registered-citizens (+ (var-get total-registered-citizens) u1))
    (ok true)
  )
)

;; Create a new referendum (admin only)
(define-public (create-referendum 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (referendum-type uint)
  (duration uint)
  (quorum-percentage uint))
  (let
    (
      (caller tx-sender)
      (referendum-id (+ (var-get referendum-nonce) u1))
      (start-block (+ burn-block-height u1))
      (end-block (+ burn-block-height duration))
    )
    (asserts! (is-admin caller) ERR-NOT-AUTHORIZED)
    (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
    (asserts! (and (>= quorum-percentage u1) (<= quorum-percentage u100)) ERR-INVALID-PARAMETERS)
    (asserts! (> duration u0) ERR-INVALID-PARAMETERS)
    (asserts! (or (is-eq referendum-type TYPE-STANDARD) 
                   (is-eq referendum-type TYPE-EMERGENCY) 
                   (is-eq referendum-type TYPE-BUDGET)) ERR-INVALID-PARAMETERS)
    
    (map-set referendums referendum-id {
      title: title,
      description: description,
      creator: caller,
      referendum-type: referendum-type,
      start-block: start-block,
      end-block: end-block,
      quorum-percentage: quorum-percentage,
      yes-votes: u0,
      no-votes: u0,
      abstain-votes: u0,
      total-votes: u0,
      is-active: true,
      is-finalized: false,
      passed: false
    })
    
    (var-set referendum-nonce referendum-id)
    (ok referendum-id)
  )
)

;; Cast a vote on a referendum
(define-public (cast-vote (referendum-id uint) (vote-option uint))
  (let
    (
      (caller tx-sender)
      (referendum (unwrap! (map-get? referendums referendum-id) ERR-REFERENDUM-NOT-FOUND))
      (citizen (unwrap! (map-get? citizens caller) ERR-NOT-REGISTERED))
      (existing-vote (map-get? votes { referendum-id: referendum-id, voter: caller }))
      (voting-power (calculate-voting-power caller))
    )
    (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
    (asserts! (get is-active citizen) ERR-NOT-REGISTERED)
    (asserts! (is-none existing-vote) ERR-ALREADY-VOTED)
    (asserts! (is-voting-active referendum-id) ERR-VOTING-NOT-ACTIVE)
    (asserts! (or (is-eq vote-option VOTE-YES) 
                   (is-eq vote-option VOTE-NO) 
                   (is-eq vote-option VOTE-ABSTAIN)) ERR-INVALID-VOTE-OPTION)
    
    ;; Record the vote
    (map-set votes { referendum-id: referendum-id, voter: caller } {
      vote-option: vote-option,
      voting-power: voting-power,
      voted-at: burn-block-height
    })
    
    ;; Update referendum vote counts
    (map-set referendums referendum-id
      (merge referendum {
        yes-votes: (if (is-eq vote-option VOTE-YES) 
                      (+ (get yes-votes referendum) voting-power) 
                      (get yes-votes referendum)),
        no-votes: (if (is-eq vote-option VOTE-NO) 
                     (+ (get no-votes referendum) voting-power) 
                     (get no-votes referendum)),
        abstain-votes: (if (is-eq vote-option VOTE-ABSTAIN) 
                          (+ (get abstain-votes referendum) voting-power) 
                          (get abstain-votes referendum)),
        total-votes: (+ (get total-votes referendum) voting-power)
      })
    )
    
    ;; Update citizen participation
    (map-set citizens caller
      (merge citizen {
        total-votes-cast: (+ (get total-votes-cast citizen) u1),
        participation-score: (+ (get participation-score citizen) u1)
      })
    )
    
    (ok true)
  )
)

;; Finalize a referendum after voting period ends
(define-public (finalize-referendum (referendum-id uint))
  (let
    (
      (referendum (unwrap! (map-get? referendums referendum-id) ERR-REFERENDUM-NOT-FOUND))
      (current-block burn-block-height)
      (required-quorum (calculate-required-quorum referendum-id))
      (total-votes (get total-votes referendum))
      (yes-votes (get yes-votes referendum))
      (no-votes (get no-votes referendum))
    )
    (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
    (asserts! (not (get is-finalized referendum)) ERR-ALREADY-FINALIZED)
    (asserts! (> current-block (get end-block referendum)) ERR-VOTING-NOT-ACTIVE)
    
    (let
      (
        (quorum-met (>= total-votes required-quorum))
        (referendum-passed (and quorum-met (> yes-votes no-votes)))
      )
      (map-set referendums referendum-id
        (merge referendum {
          is-finalized: true,
          is-active: false,
          passed: referendum-passed
        })
      )
      
      (ok referendum-passed)
    )
  )
)

;; Claim participation reward for voting
(define-public (claim-participation-reward (referendum-id uint))
  (let
    (
      (caller tx-sender)
      (referendum (unwrap! (map-get? referendums referendum-id) ERR-REFERENDUM-NOT-FOUND))
      (vote (unwrap! (map-get? votes { referendum-id: referendum-id, voter: caller }) ERR-NOT-REGISTERED))
      (citizen (unwrap! (map-get? citizens caller) ERR-NOT-REGISTERED))
      (reward (var-get participation-reward))
    )
    (asserts! (get is-finalized referendum) ERR-NOT-FINALIZED)
    
    ;; Add reward to participation score
    (map-set citizens caller
      (merge citizen {
        participation-score: (+ (get participation-score citizen) reward)
      })
    )
    
    (ok reward)
  )
)

;; Admin: Add new admin
(define-public (add-admin (new-admin principal))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (map-set admins new-admin true)
    (ok true)
  )
)

;; Admin: Remove admin
(define-public (remove-admin (admin principal))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq admin CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
    (map-set admins admin false)
    (ok true)
  )
)

;; Admin: Pause contract
(define-public (pause-contract)
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (var-set contract-paused true)
    (ok true)
  )
)

;; Admin: Unpause contract
(define-public (unpause-contract)
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (var-set contract-paused false)
    (ok true)
  )
)

;; Admin: Cancel referendum
(define-public (cancel-referendum (referendum-id uint))
  (let
    (
      (referendum (unwrap! (map-get? referendums referendum-id) ERR-REFERENDUM-NOT-FOUND))
    )
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-finalized referendum)) ERR-ALREADY-FINALIZED)
    
    (map-set referendums referendum-id
      (merge referendum {
        is-active: false
      })
    )
    
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-referendum-info (referendum-id uint))
  (map-get? referendums referendum-id)
)

(define-read-only (get-citizen-info (citizen principal))
  (map-get? citizens citizen)
)

(define-read-only (get-vote-status (referendum-id uint) (voter principal))
  (map-get? votes { referendum-id: referendum-id, voter: voter })
)

(define-read-only (calculate-quorum (referendum-id uint))
  (ok (calculate-required-quorum referendum-id))
)

(define-read-only (get-results (referendum-id uint))
  (let
    (
      (referendum (unwrap! (map-get? referendums referendum-id) ERR-REFERENDUM-NOT-FOUND))
    )
    (ok {
      yes-votes: (get yes-votes referendum),
      no-votes: (get no-votes referendum),
      abstain-votes: (get abstain-votes referendum),
      total-votes: (get total-votes referendum),
      passed: (get passed referendum),
      is-finalized: (get is-finalized referendum)
    })
  )
)

(define-read-only (is-referendum-active (referendum-id uint))
  (ok (is-voting-active referendum-id))
)

(define-read-only (get-contract-stats)
  (ok {
    total-referendums: (var-get referendum-nonce),
    total-citizens: (var-get total-registered-citizens),
    is-paused: (var-get contract-paused)
  })
)

(define-read-only (check-admin (user principal))
  (ok (is-admin user))
)

(define-read-only (get-citizen-voting-power (citizen principal))
  (ok (calculate-voting-power citizen))
)

;; title: vote-city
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

