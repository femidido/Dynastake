;; Dynastake - A Dynasty Staking Contract
;; This contract allows users to stake STX and earn rewards with dynasty multipliers

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-AMOUNT (err u101))
(define-constant ERR-NO-STAKE-FOUND (err u102))
(define-constant ERR-INSUFFICIENT-BALANCE (err u103))
(define-constant ERR-COOLDOWN-PERIOD (err u104))
(define-constant ERR-CONTRACT-PAUSED (err u105))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-STAKE-AMOUNT u1000000) ;; 1 STX minimum
(define-constant BLOCKS-PER-DAY u144) ;; Approximately 144 blocks per day
(define-constant DYNASTY-THRESHOLD u21600) ;; 150 days in blocks
(define-constant DYNASTY-MULTIPLIER u200) ;; 2x multiplier (200/100)
(define-constant BASE-REWARD-RATE u5) ;; 5% annual base rate

;; Data variables
(define-data-var contract-paused bool false)
(define-data-var total-staked uint u0)
(define-data-var reward-pool uint u0)

;; Data maps
(define-map stakes
  { staker: principal }
  {
    amount: uint,
    start-block: uint,
    last-reward-block: uint,
    total-rewards: uint
  }
)

(define-map dynasty-status
  { staker: principal }
  {
    is-dynasty: bool,
    dynasty-start-block: uint,
    consecutive-days: uint
  }
)

;; Read-only functions

;; Get stake information for a user
(define-read-only (get-stake-info (staker principal))
  (map-get? stakes { staker: staker })
)

;; Get dynasty status for a user
(define-read-only (get-dynasty-status (staker principal))
  (map-get? dynasty-status { staker: staker })
)

;; Calculate pending rewards for a staker
(define-read-only (calculate-pending-rewards (staker principal))
  (match (map-get? stakes { staker: staker })
    stake-data
    (let
      (
        (blocks-staked (- stacks-block-height (get last-reward-block stake-data)))
        (base-reward (/ (* (get amount stake-data) BASE-REWARD-RATE blocks-staked) (* u365 BLOCKS-PER-DAY u100)))
        (is-dynasty-member (default-to false (get is-dynasty (map-get? dynasty-status { staker: staker }))))
        (multiplier (if is-dynasty-member DYNASTY-MULTIPLIER u100))
      )
      (ok (/ (* base-reward multiplier) u100))
    )
    (ok u0)
  )
)

;; Get total staked amount
(define-read-only (get-total-staked)
  (var-get total-staked)
)

;; Get reward pool balance
(define-read-only (get-reward-pool)
  (var-get reward-pool)
)

;; Check if contract is paused
(define-read-only (is-contract-paused)
  (var-get contract-paused)
)

;; Private functions

;; Update dynasty status based on staking duration
(define-private (update-dynasty-status (staker principal))
  (match (map-get? stakes { staker: staker })
    stake-data
    (let
      (
        (staking-duration (- stacks-block-height (get start-block stake-data)))
        (current-dynasty (default-to 
          { is-dynasty: false, dynasty-start-block: u0, consecutive-days: u0 }
          (map-get? dynasty-status { staker: staker })
        ))
      )
      (if (>= staking-duration DYNASTY-THRESHOLD)
        (map-set dynasty-status 
          { staker: staker }
          {
            is-dynasty: true,
            dynasty-start-block: (if (get is-dynasty current-dynasty) 
              (get dynasty-start-block current-dynasty) 
              stacks-block-height),
            consecutive-days: (/ staking-duration BLOCKS-PER-DAY)
          }
        )
        (map-set dynasty-status 
          { staker: staker }
          {
            is-dynasty: false,
            dynasty-start-block: u0,
            consecutive-days: (/ staking-duration BLOCKS-PER-DAY)
          }
        )
      )
      true
    )
    false
  )
)

;; Public functions

;; Stake STX tokens
(define-public (stake (amount uint))
  (begin
    (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
    (asserts! (>= amount MIN-STAKE-AMOUNT) ERR-INVALID-AMOUNT)
    (asserts! (>= (stx-get-balance tx-sender) amount) ERR-INSUFFICIENT-BALANCE)
    
    (match (stx-transfer? amount tx-sender (as-contract tx-sender))
      success
      (let
        (
          (existing-stake (map-get? stakes { staker: tx-sender }))
        )
        (match existing-stake
          current-stake
          ;; Update existing stake
          (begin
            (map-set stakes
              { staker: tx-sender }
              {
                amount: (+ (get amount current-stake) amount),
                start-block: (get start-block current-stake),
                last-reward-block: stacks-block-height,
                total-rewards: (get total-rewards current-stake)
              }
            )
            (var-set total-staked (+ (var-get total-staked) amount))
            (update-dynasty-status tx-sender)
            (ok true)
          )
          ;; Create new stake
          (begin
            (map-set stakes
              { staker: tx-sender }
              {
                amount: amount,
                start-block: stacks-block-height,
                last-reward-block: stacks-block-height,
                total-rewards: u0
              }
            )
            (map-set dynasty-status
              { staker: tx-sender }
              {
                is-dynasty: false,
                dynasty-start-block: u0,
                consecutive-days: u0
              }
            )
            (var-set total-staked (+ (var-get total-staked) amount))
            (ok true)
          )
        )
      )
      error ERR-INSUFFICIENT-BALANCE
    )
  )
)

;; Claim rewards
(define-public (claim-rewards)
  (begin
    (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
    
    (match (map-get? stakes { staker: tx-sender })
      stake-data
      (let
        (
          (pending-rewards (unwrap! (calculate-pending-rewards tx-sender) ERR-INVALID-AMOUNT))
        )
        (asserts! (> pending-rewards u0) ERR-INVALID-AMOUNT)
        (asserts! (>= (var-get reward-pool) pending-rewards) ERR-INSUFFICIENT-BALANCE)
        
        (match (as-contract (stx-transfer? pending-rewards tx-sender tx-sender))
          success
          (begin
            (map-set stakes
              { staker: tx-sender }
              (merge stake-data 
                {
                  last-reward-block: stacks-block-height,
                  total-rewards: (+ (get total-rewards stake-data) pending-rewards)
                }
              )
            )
            (var-set reward-pool (- (var-get reward-pool) pending-rewards))
            (update-dynasty-status tx-sender)
            (ok pending-rewards)
          )
          error ERR-INSUFFICIENT-BALANCE
        )
      )
      ERR-NO-STAKE-FOUND
    )
  )
)

;; Unstake tokens
(define-public (unstake (amount uint))
  (begin
    (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    
    (match (map-get? stakes { staker: tx-sender })
      stake-data
      (begin
        (asserts! (>= (get amount stake-data) amount) ERR-INSUFFICIENT-BALANCE)
        
        ;; Claim any pending rewards first
        (try! (claim-rewards))
        
        (let
          (
            (remaining-amount (- (get amount stake-data) amount))
          )
          (if (is-eq remaining-amount u0)
            ;; Remove stake completely
            (begin
              (map-delete stakes { staker: tx-sender })
              (map-delete dynasty-status { staker: tx-sender })
            )
            ;; Update stake with remaining amount
            (map-set stakes
              { staker: tx-sender }
              (merge stake-data { amount: remaining-amount })
            )
          )
          
          (match (as-contract (stx-transfer? amount tx-sender tx-sender))
            success
            (begin
              (var-set total-staked (- (var-get total-staked) amount))
              (ok amount)
            )
            error ERR-INSUFFICIENT-BALANCE
          )
        )
      )
      ERR-NO-STAKE-FOUND
    )
  )
)

;; Emergency unstake (forfeits rewards)
(define-public (emergency-unstake)
  (begin
    (match (map-get? stakes { staker: tx-sender })
      stake-data
      (let
        (
          (staked-amount (get amount stake-data))
        )
        (map-delete stakes { staker: tx-sender })
        (map-delete dynasty-status { staker: tx-sender })
        
        (match (as-contract (stx-transfer? staked-amount tx-sender tx-sender))
          success
          (begin
            (var-set total-staked (- (var-get total-staked) staked-amount))
            (ok staked-amount)
          )
          error ERR-INSUFFICIENT-BALANCE
        )
      )
      ERR-NO-STAKE-FOUND
    )
  )
)

;; Owner functions

;; Add rewards to the pool
(define-public (add-rewards (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    
    (match (stx-transfer? amount tx-sender (as-contract tx-sender))
      success
      (begin
        (var-set reward-pool (+ (var-get reward-pool) amount))
        (ok true)
      )
      error ERR-INSUFFICIENT-BALANCE
    )
  )
)

;; Pause/unpause contract
(define-public (set-contract-paused (paused bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set contract-paused paused)
    (ok true)
  )
)

;; Withdraw excess funds (owner only)
(define-public (withdraw-excess (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    
    (match (as-contract (stx-transfer? amount tx-sender CONTRACT-OWNER))
      success (ok true)
      error ERR-INSUFFICIENT-BALANCE
    )
  )
)