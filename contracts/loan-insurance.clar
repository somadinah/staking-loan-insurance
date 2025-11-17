;; title: loan-insurance
;; version: 1.0.0
;; summary: Staking-powered loan collateral insurance protocol
;; description: A decentralized insurance system where stakers pool funds to cover loan defaults from vetted borrowers

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-not-approved (err u104))
(define-constant err-expired (err u105))
(define-constant err-invalid-amount (err u106))
(define-constant err-locked (err u107))
(define-constant err-unauthorized (err u108))
(define-constant err-claim-exists (err u109))
(define-constant err-pool-depleted (err u110))
(define-constant err-minimum-stake (err u111))

(define-constant minimum-stake-amount u1000000000)
(define-constant lock-period u90)
(define-constant claim-window u30)
(define-constant max-coverage-ratio u80)
(define-constant base-premium-rate u10)

;; data variables
(define-data-var total-pool-balance uint u0)
(define-data-var total-staked-amount uint u0)
(define-data-var total-active-coverage uint u0)
(define-data-var next-policy-id uint u1)
(define-data-var next-claim-id uint u1)
(define-data-var contract-paused bool false)
(define-data-var total-premiums-collected uint u0)
(define-data-var total-claims-paid uint u0)

;; data maps
(define-map stakers
  principal
  {
    stake-amount: uint,
    stake-time: uint,
    earned-premiums: uint,
    withdrawal-requested: bool,
    last-action-block: uint
  }
)

(define-map borrowers
  principal
  {
    approved: bool,
    risk-score: uint,
    total-borrowed: uint,
    total-claims-filed: uint,
    approval-time: uint,
    active-policies: uint
  }
)

(define-map policies
  uint
  {
    borrower: principal,
    loan-amount: uint,
    coverage-amount: uint,
    premium-paid: uint,
    start-block: uint,
    maturity-block: uint,
    active: bool,
    claimed: bool
  }
)

(define-map claims
  uint
  {
    policy-id: uint,
    borrower: principal,
    claim-amount: uint,
    filed-block: uint,
    approved: bool,
    processed: bool,
    payout-amount: uint
  }
)

(define-map borrower-policies
  { borrower: principal, policy-index: uint }
  uint
)

;; private functions
(define-private (calculate-premium (loan-amount uint) (risk-score uint) (duration uint))
  (let
    (
      (base-premium (/ (* loan-amount base-premium-rate) u100))
      (risk-multiplier (+ u100 (* risk-score u5)))
      (time-multiplier (+ u100 (/ duration u10)))
    )
    (/ (* (* base-premium risk-multiplier) time-multiplier) u10000)
  )
)

(define-private (calculate-coverage (loan-amount uint))
  (/ (* loan-amount max-coverage-ratio) u100)
)

(define-private (distribute-premium-to-stakers (premium-amount uint))
  (let
    (
      (total-staked (var-get total-staked-amount))
    )
    (if (> total-staked u0)
      (begin
        (var-set total-pool-balance (+ (var-get total-pool-balance) premium-amount))
        (var-set total-premiums-collected (+ (var-get total-premiums-collected) premium-amount))
        true
      )
      false
    )
  )
)

(define-private (check-staker-lock-expired (staker principal) (current-height uint))
  (let
    (
      (staker-data (unwrap! (map-get? stakers staker) false))
      (stake-time (get stake-time staker-data))
      (blocks-passed (- current-height stake-time))
    )
    (>= blocks-passed lock-period)
  )
)

;; public functions
(define-public (stake-funds (amount uint))
  (let
    (
      (staker tx-sender)
      (existing-stake (map-get? stakers staker))
    )
    (asserts! (not (var-get contract-paused)) err-unauthorized)
    (asserts! (>= amount minimum-stake-amount) err-minimum-stake)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (match existing-stake
      stake-data
      (begin
        (map-set stakers staker
          {
            stake-amount: (+ (get stake-amount stake-data) amount),
            stake-time: stacks-block-height,
            earned-premiums: (get earned-premiums stake-data),
            withdrawal-requested: false,
            last-action-block: stacks-block-height
          }
        )
        (var-set total-staked-amount (+ (var-get total-staked-amount) amount))
        (var-set total-pool-balance (+ (var-get total-pool-balance) amount))
        (ok true)
      )
      (begin
        (map-set stakers staker
          {
            stake-amount: amount,
            stake-time: stacks-block-height,
            earned-premiums: u0,
            withdrawal-requested: false,
            last-action-block: stacks-block-height
          }
        )
        (var-set total-staked-amount (+ (var-get total-staked-amount) amount))
        (var-set total-pool-balance (+ (var-get total-pool-balance) amount))
        (ok true)
      )
    )
  )
)

(define-public (request-withdrawal)
  (let
    (
      (staker tx-sender)
      (staker-data (unwrap! (map-get? stakers staker) err-not-found))
    )
    (asserts! (check-staker-lock-expired staker stacks-block-height) err-locked)
    (asserts! (not (get withdrawal-requested staker-data)) err-already-exists)
    
    (map-set stakers staker
      (merge staker-data { withdrawal-requested: true })
    )
    (ok true)
  )
)

(define-public (withdraw-stake)
  (let
    (
      (staker tx-sender)
      (staker-data (unwrap! (map-get? stakers staker) err-not-found))
      (stake-amount (get stake-amount staker-data))
      (earned-premiums (get earned-premiums staker-data))
      (total-withdrawal (+ stake-amount earned-premiums))
    )
    (asserts! (get withdrawal-requested staker-data) err-unauthorized)
    (asserts! (check-staker-lock-expired staker stacks-block-height) err-locked)
    (asserts! (>= (var-get total-pool-balance) total-withdrawal) err-pool-depleted)
    
    (try! (as-contract (stx-transfer? total-withdrawal tx-sender staker)))
    
    (var-set total-staked-amount (- (var-get total-staked-amount) stake-amount))
    (var-set total-pool-balance (- (var-get total-pool-balance) total-withdrawal))
    
    (map-delete stakers staker)
    (ok true)
  )
)

(define-public (approve-borrower (borrower principal) (risk-score uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= risk-score u10) err-invalid-amount)
    
    (map-set borrowers borrower
      {
        approved: true,
        risk-score: risk-score,
        total-borrowed: u0,
        total-claims-filed: u0,
        approval-time: stacks-block-height,
        active-policies: u0
      }
    )
    (ok true)
  )
)

(define-public (revoke-borrower (borrower principal))
  (let
    (
      (borrower-data (unwrap! (map-get? borrowers borrower) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set borrowers borrower
      (merge borrower-data { approved: false })
    )
    (ok true)
  )
)

(define-public (purchase-coverage (loan-amount uint) (duration uint))
  (let
    (
      (borrower tx-sender)
      (borrower-data (unwrap! (map-get? borrowers borrower) err-not-found))
      (risk-score (get risk-score borrower-data))
      (premium (calculate-premium loan-amount risk-score duration))
      (coverage (calculate-coverage loan-amount))
      (policy-id (var-get next-policy-id))
      (maturity-block (+ stacks-block-height duration))
    )
    (asserts! (not (var-get contract-paused)) err-unauthorized)
    (asserts! (get approved borrower-data) err-not-approved)
    (asserts! (> loan-amount u0) err-invalid-amount)
    (asserts! (> duration u0) err-invalid-amount)
    (asserts! (<= coverage (var-get total-pool-balance)) err-pool-depleted)
    
    (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
    
    (distribute-premium-to-stakers premium)
    
    (map-set policies policy-id
      {
        borrower: borrower,
        loan-amount: loan-amount,
        coverage-amount: coverage,
        premium-paid: premium,
        start-block: stacks-block-height,
        maturity-block: maturity-block,
        active: true,
        claimed: false
      }
    )
    
    (map-set borrower-policies
      { borrower: borrower, policy-index: (get active-policies borrower-data) }
      policy-id
    )
    
    (map-set borrowers borrower
      (merge borrower-data 
        { 
          total-borrowed: (+ (get total-borrowed borrower-data) loan-amount),
          active-policies: (+ (get active-policies borrower-data) u1)
        }
      )
    )
    
    (var-set next-policy-id (+ policy-id u1))
    (var-set total-active-coverage (+ (var-get total-active-coverage) coverage))
    
    (ok policy-id)
  )
)

(define-public (file-claim (policy-id uint))
  (let
    (
      (borrower tx-sender)
      (policy-data (unwrap! (map-get? policies policy-id) err-not-found))
      (claim-id (var-get next-claim-id))
      (coverage-amount (get coverage-amount policy-data))
    )
    (asserts! (is-eq borrower (get borrower policy-data)) err-unauthorized)
    (asserts! (get active policy-data) err-expired)
    (asserts! (not (get claimed policy-data)) err-claim-exists)
    (asserts! (>= stacks-block-height (get maturity-block policy-data)) err-unauthorized)
    (asserts! (<= stacks-block-height (+ (get maturity-block policy-data) claim-window)) err-expired)
    
    (map-set claims claim-id
      {
        policy-id: policy-id,
        borrower: borrower,
        claim-amount: coverage-amount,
        filed-block: stacks-block-height,
        approved: false,
        processed: false,
        payout-amount: u0
      }
    )
    
    (map-set policies policy-id
      (merge policy-data { claimed: true })
    )
    
    (var-set next-claim-id (+ claim-id u1))
    
    (ok claim-id)
  )
)

(define-public (approve-claim (claim-id uint))
  (let
    (
      (claim-data (unwrap! (map-get? claims claim-id) err-not-found))
      (policy-id (get policy-id claim-data))
      (policy-data (unwrap! (map-get? policies policy-id) err-not-found))
      (borrower (get borrower claim-data))
      (borrower-data (unwrap! (map-get? borrowers borrower) err-not-found))
      (payout-amount (get claim-amount claim-data))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get processed claim-data)) err-already-exists)
    (asserts! (>= (var-get total-pool-balance) payout-amount) err-pool-depleted)
    
    (try! (as-contract (stx-transfer? payout-amount tx-sender borrower)))
    
    (map-set claims claim-id
      (merge claim-data 
        { 
          approved: true,
          processed: true,
          payout-amount: payout-amount
        }
      )
    )
    
    (map-set policies policy-id
      (merge policy-data { active: false })
    )
    
    (map-set borrowers borrower
      (merge borrower-data 
        { total-claims-filed: (+ (get total-claims-filed borrower-data) u1) }
      )
    )
    
    (var-set total-pool-balance (- (var-get total-pool-balance) payout-amount))
    (var-set total-claims-paid (+ (var-get total-claims-paid) payout-amount))
    (var-set total-active-coverage (- (var-get total-active-coverage) (get coverage-amount policy-data)))
    
    (ok true)
  )
)

(define-public (reject-claim (claim-id uint))
  (let
    (
      (claim-data (unwrap! (map-get? claims claim-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get processed claim-data)) err-already-exists)
    
    (map-set claims claim-id
      (merge claim-data 
        { 
          approved: false,
          processed: true,
          payout-amount: u0
        }
      )
    )
    
    (ok true)
  )
)

(define-public (toggle-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok true)
  )
)

;; read-only functions
(define-read-only (get-staker-info (staker principal))
  (map-get? stakers staker)
)

(define-read-only (get-borrower-info (borrower principal))
  (map-get? borrowers borrower)
)

(define-read-only (get-policy-info (policy-id uint))
  (map-get? policies policy-id)
)

(define-read-only (get-claim-info (claim-id uint))
  (map-get? claims claim-id)
)

(define-read-only (get-pool-stats)
  {
    total-pool: (var-get total-pool-balance),
    total-staked: (var-get total-staked-amount),
    total-coverage: (var-get total-active-coverage),
    premiums-collected: (var-get total-premiums-collected),
    claims-paid: (var-get total-claims-paid),
    is-paused: (var-get contract-paused)
  }
)

(define-read-only (calculate-quote (loan-amount uint) (risk-score uint) (duration uint))
  {
    premium: (calculate-premium loan-amount risk-score duration),
    coverage: (calculate-coverage loan-amount)
  }
)

(define-read-only (get-borrower-policy (borrower principal) (policy-index uint))
  (map-get? borrower-policies { borrower: borrower, policy-index: policy-index })
)

(define-read-only (is-withdrawal-available (staker principal) (current-height uint))
  (check-staker-lock-expired staker current-height)
)

