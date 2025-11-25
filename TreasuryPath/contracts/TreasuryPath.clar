;; TreasuryPath - Goal-Oriented Wealth Accumulation Protocol
;; A smart contract for structured financial growth through milestone-based savings

;; Constants
(define-constant protocol-admin tx-sender)
(define-constant err-admin-only (err u100))
(define-constant err-treasury-not-found (err u101))
(define-constant err-treasury-already-exists (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-treasury-disabled (err u105))
(define-constant err-unauthorized-access (err u106))

;; Data Variables
(define-data-var total-treasuries-initialized uint u0)
(define-data-var extraction-penalty-rate uint u100) ;; 1% = 100 basis points

;; Data Maps
(define-map financial-treasuries
  { account-owner: principal }
  {
    treasury-label: (string-ascii 50),
    goal-threshold: uint,
    accumulated-funds: uint,
    contribution-size: uint,
    contribution-interval-blocks: uint, ;; blocks between scheduled contributions
    last-contribution-block: uint,
    treasury-initialized-block: uint,
    treasury-enabled: bool,
    auto-reinvest-enabled: bool
  }
)

(define-map account-metrics
  { account-owner: principal }
  { 
    total-contributions: uint,
    total-extractions: uint,
    reward-earnings: uint
  }
)

(define-map activity-ledger
  { account-owner: principal, activity-id: uint }
  {
    activity-amount: uint,
    block-timestamp: uint,
    activity-category: (string-ascii 20) ;; "contribution", "milestone", "reward"
  }
)

(define-map account-activity-count
  { account-owner: principal }
  { total: uint }
)

;; Read-only functions
(define-read-only (get-treasury-details (account-owner principal))
  (map-get? financial-treasuries { account-owner: account-owner })
)

(define-read-only (get-account-metrics (account-owner principal))
  (default-to 
    { total-contributions: u0, total-extractions: u0, reward-earnings: u0 }
    (map-get? account-metrics { account-owner: account-owner })
  )
)

(define-read-only (get-activity-entry (account-owner principal) (activity-id uint))
  (map-get? activity-ledger { account-owner: account-owner, activity-id: activity-id })
)

(define-read-only (get-extraction-penalty)
  (var-get extraction-penalty-rate)
)

(define-read-only (calculate-treasury-completion (account-owner principal))
  (let (
    (treasury (unwrap! (get-treasury-details account-owner) (err err-treasury-not-found)))
  )
    (ok {
      completion-ratio: (/ (* (get accumulated-funds treasury) u10000) (get goal-threshold treasury)),
      shortfall-amount: (- (get goal-threshold treasury) (get accumulated-funds treasury))
    })
  )
)

(define-read-only (get-activity-total (account-owner principal))
  (default-to 
    { total: u0 }
    (map-get? account-activity-count { account-owner: account-owner })
  )
)

(define-read-only (get-current-block)
  stacks-block-height
)

;; Public functions
(define-public (initialize-treasury 
  (treasury-label (string-ascii 50))
  (goal-threshold uint)
  (contribution-size uint)
  (contribution-interval-blocks uint)
  (auto-reinvest-enabled bool)
)
  (let (
    (existing-treasury (get-treasury-details tx-sender))
    (initialization-block stacks-block-height)
  )
    (asserts! (is-none existing-treasury) err-treasury-already-exists)
    (asserts! (> goal-threshold u0) err-invalid-input)
    
    (map-set financial-treasuries
      { account-owner: tx-sender }
      {
        treasury-label: treasury-label,
        goal-threshold: goal-threshold,
        accumulated-funds: u0,
        contribution-size: contribution-size,
        contribution-interval-blocks: contribution-interval-blocks,
        last-contribution-block: initialization-block,
        treasury-initialized-block: initialization-block,
        treasury-enabled: true,
        auto-reinvest-enabled: auto-reinvest-enabled
      }
    )
    
    (var-set total-treasuries-initialized (+ (var-get total-treasuries-initialized) u1))
    (ok true)
  )
)

(define-public (add-contribution (contribution-amount uint))
  (let (
    (treasury (unwrap! (get-treasury-details tx-sender) err-treasury-not-found))
    (metrics (get-account-metrics tx-sender))
    (activity-id (get total (get-activity-total tx-sender)))
    (current-block stacks-block-height)
  )
    (asserts! (> contribution-amount u0) err-invalid-input)
    (asserts! (get treasury-enabled treasury) err-treasury-disabled)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? contribution-amount tx-sender (as-contract tx-sender)))
    
    ;; Update treasury funds
    (map-set financial-treasuries
      { account-owner: tx-sender }
      (merge treasury {
        accumulated-funds: (+ (get accumulated-funds treasury) contribution-amount),
        last-contribution-block: current-block
      })
    )
    
    ;; Update account metrics
    (map-set account-metrics
      { account-owner: tx-sender }
      (merge metrics {
        total-contributions: (+ (get total-contributions metrics) contribution-amount)
      })
    )
    
    ;; Record activity
    (map-set activity-ledger
      { account-owner: tx-sender, activity-id: activity-id }
      {
        activity-amount: contribution-amount,
        block-timestamp: current-block,
        activity-category: "contribution"
      }
    )
    
    ;; Increment activity counter
    (map-set account-activity-count
      { account-owner: tx-sender }
      { total: (+ activity-id u1) }
    )
    
    (ok true)
  )
)

(define-public (extract-funds (extraction-amount uint))
  (let (
    (treasury (unwrap! (get-treasury-details tx-sender) err-treasury-not-found))
    (metrics (get-account-metrics tx-sender))
    (penalty-amount (/ (* extraction-amount (var-get extraction-penalty-rate)) u10000))
    (net-extraction (- extraction-amount penalty-amount))
  )
    (asserts! (> extraction-amount u0) err-invalid-input)
    (asserts! (>= (get accumulated-funds treasury) extraction-amount) err-insufficient-funds)
    
    ;; Transfer STX from contract to account owner (minus penalty)
    (try! (as-contract (stx-transfer? net-extraction tx-sender tx-sender)))
    
    ;; Update treasury funds
    (map-set financial-treasuries
      { account-owner: tx-sender }
      (merge treasury {
        accumulated-funds: (- (get accumulated-funds treasury) extraction-amount)
      })
    )
    
    ;; Update account metrics
    (map-set account-metrics
      { account-owner: tx-sender }
      (merge metrics {
        total-extractions: (+ (get total-extractions metrics) extraction-amount)
      })
    )
    
    (ok net-extraction)
  )
)

(define-public (modify-goal (new-goal uint))
  (let (
    (treasury (unwrap! (get-treasury-details tx-sender) err-treasury-not-found))
  )
    (asserts! (> new-goal u0) err-invalid-input)
    
    (map-set financial-treasuries
      { account-owner: tx-sender }
      (merge treasury { goal-threshold: new-goal })
    )
    (ok true)
  )
)

(define-public (toggle-treasury-state)
  (let (
    (treasury (unwrap! (get-treasury-details tx-sender) err-treasury-not-found))
  )
    (map-set financial-treasuries
      { account-owner: tx-sender }
      (merge treasury { treasury-enabled: (not (get treasury-enabled treasury)) })
    )
    (ok (not (get treasury-enabled treasury)))
  )
)

(define-public (grant-reward (beneficiary principal) (reward-amount uint))
  (let (
    (treasury (unwrap! (get-treasury-details beneficiary) err-treasury-not-found))
    (metrics (get-account-metrics beneficiary))
    (activity-id (get total (get-activity-total beneficiary)))
    (current-block stacks-block-height)
  )
    (asserts! (is-eq tx-sender protocol-admin) err-admin-only)
    (asserts! (> reward-amount u0) err-invalid-input)
    
    ;; Update treasury funds
    (map-set financial-treasuries
      { account-owner: beneficiary }
      (merge treasury {
        accumulated-funds: (+ (get accumulated-funds treasury) reward-amount)
      })
    )
    
    ;; Update account metrics with reward earnings
    (map-set account-metrics
      { account-owner: beneficiary }
      (merge metrics {
        reward-earnings: (+ (get reward-earnings metrics) reward-amount)
      })
    )
    
    ;; Record as reward activity
    (map-set activity-ledger
      { account-owner: beneficiary, activity-id: activity-id }
      {
        activity-amount: reward-amount,
        block-timestamp: current-block,
        activity-category: "reward"
      }
    )
    
    (map-set account-activity-count
      { account-owner: beneficiary }
      { total: (+ activity-id u1) }
    )
    
    (ok true)
  )
)

;; Admin functions
(define-public (update-extraction-penalty (new-penalty uint))
  (begin
    (asserts! (is-eq tx-sender protocol-admin) err-admin-only)
    (asserts! (<= new-penalty u1000) err-invalid-input) ;; Max 10%
    (var-set extraction-penalty-rate new-penalty)
    (ok true)
  )
)