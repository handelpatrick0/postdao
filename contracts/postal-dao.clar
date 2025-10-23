;; PostDAO - Blockchain Postal DAO Smart Contract
;; Community-driven delivery funding system

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-already-voted (err u104))
(define-constant err-proposal-not-active (err u105))
(define-constant err-insufficient-funds (err u106))
(define-constant err-already-claimed (err u107))
(define-constant err-not-provider (err u108))
(define-constant err-delivery-not-ready (err u109))
(define-constant err-already-verified (err u110))
(define-constant err-goal-not-met (err u111))
(define-constant err-already-registered (err u112))

;; Minimum funding goal (in microSTX)
(define-constant min-funding-goal u1000000)

;; Minimum stake for providers (in microSTX)
(define-constant provider-stake u500000)

;; Voting period in blocks
(define-constant voting-period u144)

;; Data Variables
(define-data-var proposal-nonce uint u0)
(define-data-var delivery-nonce uint u0)
(define-data-var total-dao-funds uint u0)

;; Proposal Status
(define-constant status-pending u0)
(define-constant status-active u1)
(define-constant status-funded u2)
(define-constant status-completed u3)
(define-constant status-cancelled u4)

;; Delivery Status
(define-constant delivery-pending u0)
(define-constant delivery-in-progress u1)
(define-constant delivery-completed u2)
(define-constant delivery-verified u3)

;; Data Maps

;; Proposals: Store delivery service proposals
(define-map proposals
  { proposal-id: uint }
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    funding-goal: uint,
    funds-raised: uint,
    votes-for: uint,
    votes-against: uint,
    status: uint,
    created-at: uint,
    end-block: uint
  }
)

;; Votes: Track who voted on what
(define-map votes
  { proposal-id: uint, voter: principal }
  { vote: bool, amount: uint }
)

;; Proposal Funders: Track funding contributions
(define-map proposal-funders
  { proposal-id: uint, funder: principal }
  { amount: uint }
)

;; Providers: Delivery service providers
(define-map providers
  { provider: principal }
  {
    name: (string-ascii 50),
    reputation-score: uint,
    total-deliveries: uint,
    successful-deliveries: uint,
    stake-amount: uint,
    is-active: bool,
    registered-at: uint
  }
)

;; Deliveries: Individual delivery tasks
(define-map deliveries
  { delivery-id: uint }
  {
    proposal-id: uint,
    provider: (optional principal),
    recipient: principal,
    from-location: (string-ascii 100),
    to-location: (string-ascii 100),
    reward-amount: uint,
    status: uint,
    created-at: uint,
    claimed-at: (optional uint),
    completed-at: (optional uint),
    verifications: uint
  }
)

;; Delivery Verifiers: Track who verified deliveries
(define-map delivery-verifiers
  { delivery-id: uint, verifier: principal }
  { verified: bool }
)

;; Private Functions

(define-private (calculate-reputation-score (successful uint) (total uint))
  (if (is-eq total u0)
    u0
    (/ (* successful u100) total)
  )
)

;; Read-Only Functions

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

(define-read-only (get-provider-info (provider principal))
  (map-get? providers { provider: provider })
)

(define-read-only (get-delivery (delivery-id uint))
  (map-get? deliveries { delivery-id: delivery-id })
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (get-funding-contribution (proposal-id uint) (funder principal))
  (map-get? proposal-funders { proposal-id: proposal-id, funder: funder })
)

(define-read-only (get-proposal-nonce)
  (ok (var-get proposal-nonce))
)

(define-read-only (get-delivery-nonce)
  (ok (var-get delivery-nonce))
)

(define-read-only (get-total-dao-funds)
  (ok (var-get total-dao-funds))
)

(define-read-only (has-voted (proposal-id uint) (voter principal))
  (is-some (map-get? votes { proposal-id: proposal-id, voter: voter }))
)

(define-read-only (is-provider-registered (provider principal))
  (match (map-get? providers { provider: provider })
    provider-data (get is-active provider-data)
    false
  )
)

(define-read-only (get-delivery-verification-count (delivery-id uint))
  (match (map-get? deliveries { delivery-id: delivery-id })
    delivery-data (ok (get verifications delivery-data))
    err-not-found
  )
)

;; Public Functions

;; Create a new delivery proposal
(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)) (funding-goal uint))
  (let
    (
      (proposal-id (+ (var-get proposal-nonce) u1))
    )
    (asserts! (>= funding-goal min-funding-goal) err-invalid-amount)
    
    (map-set proposals
      { proposal-id: proposal-id }
      {
        proposer: tx-sender,
        title: title,
        description: description,
        funding-goal: funding-goal,
        funds-raised: u0,
        votes-for: u0,
        votes-against: u0,
        status: status-pending,
        created-at: stacks-block-height,
        end-block: (+ stacks-block-height voting-period)
      }
    )
    
    (var-set proposal-nonce proposal-id)
    (ok proposal-id)
  )
)

;; Fund a proposal
(define-public (fund-proposal (proposal-id uint) (amount uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
      (current-funding (default-to { amount: u0 } (map-get? proposal-funders { proposal-id: proposal-id, funder: tx-sender })))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (or (is-eq (get status proposal) status-pending) (is-eq (get status proposal) status-active)) err-proposal-not-active)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update funder record
    (map-set proposal-funders
      { proposal-id: proposal-id, funder: tx-sender }
      { amount: (+ (get amount current-funding) amount) }
    )
    
    ;; Update proposal
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal {
        funds-raised: (+ (get funds-raised proposal) amount),
        status: (if (>= (+ (get funds-raised proposal) amount) (get funding-goal proposal))
                  status-funded
                  (get status proposal))
      })
    )
    
    ;; Update total DAO funds
    (var-set total-dao-funds (+ (var-get total-dao-funds) amount))
    
    (ok true)
  )
)

;; Vote on a proposal
(define-public (vote-on-proposal (proposal-id uint) (vote-for bool) (vote-weight uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
    )
    (asserts! (not (has-voted proposal-id tx-sender)) err-already-voted)
    (asserts! (<= stacks-block-height (get end-block proposal)) err-proposal-not-active)
    (asserts! (> vote-weight u0) err-invalid-amount)
    
    ;; Record vote
    (map-set votes
      { proposal-id: proposal-id, voter: tx-sender }
      { vote: vote-for, amount: vote-weight }
    )
    
    ;; Update proposal vote counts
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal {
        votes-for: (if vote-for (+ (get votes-for proposal) vote-weight) (get votes-for proposal)),
        votes-against: (if vote-for (get votes-against proposal) (+ (get votes-against proposal) vote-weight)),
        status: (if (and (is-eq (get status proposal) status-pending) (> stacks-block-height (get end-block proposal)))
                  status-active
                  (get status proposal))
      })
    )
    
    (ok true)
  )
)

;; Register as a delivery provider
(define-public (register-provider (name (string-ascii 50)))
  (let
    (
      (existing-provider (map-get? providers { provider: tx-sender }))
    )
    (asserts! (is-none existing-provider) err-already-registered)
    
    ;; Require stake
    (try! (stx-transfer? provider-stake tx-sender (as-contract tx-sender)))
    
    (map-set providers
      { provider: tx-sender }
      {
        name: name,
        reputation-score: u100,
        total-deliveries: u0,
        successful-deliveries: u0,
        stake-amount: provider-stake,
        is-active: true,
        registered-at: stacks-block-height
      }
    )
    
    (ok true)
  )
)

;; Create a delivery task
(define-public (create-delivery (proposal-id uint) (recipient principal) (from-location (string-ascii 100)) (to-location (string-ascii 100)) (reward-amount uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
      (delivery-id (+ (var-get delivery-nonce) u1))
    )
    (asserts! (is-eq (get status proposal) status-funded) err-goal-not-met)
    (asserts! (>= (get funds-raised proposal) reward-amount) err-insufficient-funds)
    
    (map-set deliveries
      { delivery-id: delivery-id }
      {
        proposal-id: proposal-id,
        provider: none,
        recipient: recipient,
        from-location: from-location,
        to-location: to-location,
        reward-amount: reward-amount,
        status: delivery-pending,
        created-at: stacks-block-height,
        claimed-at: none,
        completed-at: none,
        verifications: u0
      }
    )
    
    (var-set delivery-nonce delivery-id)
    (ok delivery-id)
  )
)

;; Provider claims a delivery
(define-public (claim-delivery (delivery-id uint))
  (let
    (
      (delivery (unwrap! (map-get? deliveries { delivery-id: delivery-id }) err-not-found))
      (provider-info (unwrap! (map-get? providers { provider: tx-sender }) err-not-provider))
    )
    (asserts! (get is-active provider-info) err-unauthorized)
    (asserts! (is-eq (get status delivery) delivery-pending) err-already-claimed)
    
    (map-set deliveries
      { delivery-id: delivery-id }
      (merge delivery {
        provider: (some tx-sender),
        status: delivery-in-progress,
        claimed-at: (some stacks-block-height)
      })
    )
    
    (ok true)
  )
)

;; Mark delivery as completed by provider
(define-public (complete-delivery (delivery-id uint))
  (let
    (
      (delivery (unwrap! (map-get? deliveries { delivery-id: delivery-id }) err-not-found))
    )
    (asserts! (is-eq (some tx-sender) (get provider delivery)) err-unauthorized)
    (asserts! (is-eq (get status delivery) delivery-in-progress) err-delivery-not-ready)
    
    (map-set deliveries
      { delivery-id: delivery-id }
      (merge delivery {
        status: delivery-completed,
        completed-at: (some stacks-block-height)
      })
    )
    
    (ok true)
  )
)

;; Verify a completed delivery
(define-public (verify-delivery (delivery-id uint))
  (let
    (
      (delivery (unwrap! (map-get? deliveries { delivery-id: delivery-id }) err-not-found))
      (provider-principal (unwrap! (get provider delivery) err-not-provider))
      (provider-info (unwrap! (map-get? providers { provider: provider-principal }) err-not-provider))
      (already-verified (map-get? delivery-verifiers { delivery-id: delivery-id, verifier: tx-sender }))
    )
    (asserts! (is-none already-verified) err-already-verified)
    (asserts! (is-eq (get status delivery) delivery-completed) err-delivery-not-ready)
    
    ;; Record verification
    (map-set delivery-verifiers
      { delivery-id: delivery-id, verifier: tx-sender }
      { verified: true }
    )
    
    (let
      (
        (new-verifications (+ (get verifications delivery) u1))
      )
      ;; Update delivery
      (map-set deliveries
        { delivery-id: delivery-id }
        (merge delivery {
          verifications: new-verifications,
          status: (if (>= new-verifications u3) delivery-verified (get status delivery))
        })
      )
      
      ;; If verified (3+ verifications), release funds
      (if (>= new-verifications u3)
        (begin
          (try! (as-contract (stx-transfer? (get reward-amount delivery) tx-sender provider-principal)))
          
          ;; Update provider stats
          (map-set providers
            { provider: provider-principal }
            (merge provider-info {
              total-deliveries: (+ (get total-deliveries provider-info) u1),
              successful-deliveries: (+ (get successful-deliveries provider-info) u1),
              reputation-score: (calculate-reputation-score 
                                  (+ (get successful-deliveries provider-info) u1)
                                  (+ (get total-deliveries provider-info) u1))
            })
          )
          
          (ok true)
        )
        (ok true)
      )
    )
  )
)

;; Cancel a proposal (owner only)
(define-public (cancel-proposal (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal { status: status-cancelled })
    )
    
    (ok true)
  )
)

;; Deactivate a provider
(define-public (deactivate-provider)
  (let
    (
      (provider-info (unwrap! (map-get? providers { provider: tx-sender }) err-not-provider))
    )
    (asserts! (get is-active provider-info) err-unauthorized)
    
    (map-set providers
      { provider: tx-sender }
      (merge provider-info { is-active: false })
    )
    
    ;; Return stake
    (try! (as-contract (stx-transfer? (get stake-amount provider-info) tx-sender tx-sender)))
    
    (ok true)
  )
)

;; title: postal-dao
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

