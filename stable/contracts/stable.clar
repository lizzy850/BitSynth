;; BitSynth - Decentralized Stablecoin with BTC Backing
;; A synthetic USD stablecoin backed by sBTC on Stacks

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-insufficient-collateral (err u101))
(define-constant err-vault-not-found (err u102))
(define-constant err-insufficient-balance (err u103))
(define-constant err-liquidation-threshold-not-met (err u104))
(define-constant err-vault-underwater (err u105))
(define-constant err-invalid-amount (err u106))

;; Collateralization ratio: 150% (150)
(define-constant min-collateral-ratio u150)

;; Liquidation penalty: 10% (10)
(define-constant liquidation-penalty u10)

;; Price oracle constant (mock - in production use Redstone/Pyth)
;; BTC price in cents (e.g., 43000 USD = 4300000 cents)
(define-data-var btc-price-cents uint u4300000)

;; Data Variables
(define-data-var total-bitsynth-supply uint u0)
(define-data-var total-collateral-locked uint u0)

;; Data Maps
(define-map vaults
  principal
  {
    collateral: uint,        ;; sBTC in sats
    debt: uint,              ;; BitSynth debt in cents
    last-update: uint
  }
)

(define-map balances principal uint)

;; SIP-010 Token Trait (simplified for BitSynth)
(define-fungible-token bitsynth-token)

;; Read-only functions

(define-read-only (get-balance (account principal))
  (ok (ft-get-balance bitsynth-token account))
)

(define-read-only (get-total-supply)
  (ok (ft-get-supply bitsynth-token))
)

(define-read-only (get-vault (owner principal))
  (ok (map-get? vaults owner))
)

(define-read-only (get-btc-price)
  (ok (var-get btc-price-cents))
)

(define-read-only (calculate-collateral-ratio (collateral uint) (debt uint))
  (if (is-eq debt u0)
    (ok u0)
    (ok (/ (* collateral (var-get btc-price-cents)) (* debt u100)))
  )
)

(define-read-only (get-vault-collateral-ratio (owner principal))
  (match (map-get? vaults owner)
    vault (calculate-collateral-ratio (get collateral vault) (get debt vault))
    (ok u0)
  )
)

(define-read-only (is-vault-safe (owner principal))
  (match (map-get? vaults owner)
    vault (let
      ((ratio (unwrap-panic (calculate-collateral-ratio (get collateral vault) (get debt vault)))))
      (ok (>= ratio min-collateral-ratio))
    )
    (ok true)
  )
)

;; Public functions

(define-public (mint-bitsynth (collateral-amount uint) (bitsynth-amount uint))
  (let
    (
      (sender tx-sender)
      (current-vault (default-to {collateral: u0, debt: u0, last-update: u0} (map-get? vaults sender)))
      (new-collateral (+ (get collateral current-vault) collateral-amount))
      (new-debt (+ (get debt current-vault) bitsynth-amount))
      (collateral-value (* new-collateral (var-get btc-price-cents)))
      (debt-value (* new-debt u100))
      (collateral-ratio (/ collateral-value debt-value))
    )
    ;; Validate amounts
    (asserts! (> collateral-amount u0) err-invalid-amount)
    (asserts! (> bitsynth-amount u0) err-invalid-amount)
    
    ;; Check collateralization ratio
    (asserts! (>= collateral-ratio min-collateral-ratio) err-insufficient-collateral)
    
    ;; Update vault
    (map-set vaults sender {
      collateral: new-collateral,
      debt: new-debt,
      last-update: block-height
    })
    
    ;; Mint BitSynth tokens
    (try! (ft-mint? bitsynth-token bitsynth-amount sender))
    
    ;; Update total supply and collateral
    (var-set total-bitsynth-supply (+ (var-get total-bitsynth-supply) bitsynth-amount))
    (var-set total-collateral-locked (+ (var-get total-collateral-locked) collateral-amount))
    
    (ok {collateral: new-collateral, debt: new-debt})
  )
)

(define-public (burn-bitsynth (bitsynth-amount uint))
  (let
    (
      (sender tx-sender)
      (vault (unwrap! (map-get? vaults sender) err-vault-not-found))
      (new-debt (- (get debt vault) bitsynth-amount))
    )
    ;; Validate amount
    (asserts! (> bitsynth-amount u0) err-invalid-amount)
    (asserts! (>= (get debt vault) bitsynth-amount) err-insufficient-balance)
    
    ;; Burn BitSynth tokens
    (try! (ft-burn? bitsynth-token bitsynth-amount sender))
    
    ;; Update vault
    (map-set vaults sender {
      collateral: (get collateral vault),
      debt: new-debt,
      last-update: block-height
    })
    
    ;; Update total supply
    (var-set total-bitsynth-supply (- (var-get total-bitsynth-supply) bitsynth-amount))
    
    (ok new-debt)
  )
)

(define-public (withdraw-collateral (amount uint))
  (let
    (
      (sender tx-sender)
      (vault (unwrap! (map-get? vaults sender) err-vault-not-found))
      (new-collateral (- (get collateral vault) amount))
      (collateral-value (* new-collateral (var-get btc-price-cents)))
      (debt-value (* (get debt vault) u100))
    )
    ;; Validate amount
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (get collateral vault) amount) err-insufficient-balance)
    
    ;; Check if vault remains safe after withdrawal
    (if (> (get debt vault) u0)
      (asserts! (>= (/ collateral-value debt-value) min-collateral-ratio) err-insufficient-collateral)
      true
    )
    
    ;; Update vault
    (map-set vaults sender {
      collateral: new-collateral,
      debt: (get debt vault),
      last-update: block-height
    })
    
    ;; Update total collateral
    (var-set total-collateral-locked (- (var-get total-collateral-locked) amount))
    
    ;; In production: transfer sBTC back to sender
    (ok new-collateral)
  )
)

(define-public (liquidate-vault (vault-owner principal))
  (let
    (
      (vault (unwrap! (map-get? vaults vault-owner) err-vault-not-found))
      (collateral-ratio (unwrap! (calculate-collateral-ratio (get collateral vault) (get debt vault)) err-vault-not-found))
      (liquidator tx-sender)
      (penalty-amount (/ (* (get debt vault) liquidation-penalty) u100))
      (total-to-repay (+ (get debt vault) penalty-amount))
    )
    ;; Check if vault is underwater
    (asserts! (< collateral-ratio min-collateral-ratio) err-liquidation-threshold-not-met)
    
    ;; Burn BitSynth from liquidator
    (try! (ft-burn? bitsynth-token (get debt vault) liquidator))
    
    ;; Transfer collateral to liquidator (with penalty bonus)
    ;; In production: transfer sBTC to liquidator
    
    ;; Clear vault
    (map-delete vaults vault-owner)
    
    ;; Update totals
    (var-set total-bitsynth-supply (- (var-get total-bitsynth-supply) (get debt vault)))
    (var-set total-collateral-locked (- (var-get total-collateral-locked) (get collateral vault)))
    
    (ok true)
  )
)

;; Admin functions

(define-public (update-btc-price (new-price uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set btc-price-cents new-price)
    (ok true)
  )
)

;; Transfer function (SIP-010 compatibility)
(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
  (begin
    (asserts! (is-eq tx-sender sender) err-owner-only)
    (try! (ft-transfer? bitsynth-token amount sender recipient))
    (match memo to-print (print to-print) 0x)
    (ok true)
  )
)