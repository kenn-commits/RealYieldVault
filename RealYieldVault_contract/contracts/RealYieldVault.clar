;; title: RealYieldVault
;; version: 1.0.0
;; summary: On-chain protocol for tokenized exposure to inflation-indexed securities and real yield instruments
;; description: This contract manages a vault that allows users to deposit assets and receive yield-bearing tokens.
;;              The vault tracks inflation-indexed returns and distributes real yield to token holders.

;; traits
;;

;; token definitions
;; SIP-010 compliant fungible token for vault shares
(define-fungible-token vault-token)

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-vault-paused (err u104))
(define-constant err-insufficient-liquidity (err u105))
(define-constant err-inflation-rate-invalid (err u106))
(define-constant err-yield-calculation-failed (err u107))

;; Scaling factor for fixed-point arithmetic (6 decimals)
(define-constant scale-factor u1000000)

;; data vars
(define-data-var vault-paused bool false)
(define-data-var total-deposits uint u0)
(define-data-var total-yield-earned uint u0)
(define-data-var inflation-index uint scale-factor) ;; starts at 1.000000
(define-data-var last-update-height uint u0)
(define-data-var base-yield-rate uint u50000) ;; 5% annual (50000/1000000)
(define-data-var inflation-adjustment-rate uint u20000) ;; 2% inflation adjustment (20000/1000000)

;; data maps
;; Track user deposits and shares
(define-map user-balances principal uint)
(define-map user-shares principal uint)
(define-map user-last-claim-height principal uint)

;; Track yield instruments
(define-map yield-instruments
  { instrument-id: uint }
  {
    name: (string-ascii 50),
    total-value: uint,
    yield-rate: uint,
    active: bool
  }
)

(define-data-var next-instrument-id uint u1)

;; public functions

;; Deposit STX and receive vault tokens
(define-public (deposit (amount uint))
  (let
    (
      (sender tx-sender)
      (current-shares (calculate-shares amount))
      (current-height burn-block-height)
    )
    (asserts! (not (var-get vault-paused)) err-vault-paused)
    (asserts! (> amount u0) err-invalid-amount)

    ;; Update state before transfer
    (unwrap-panic (update-inflation-index current-height))

    ;; Transfer STX from user to contract
    (try! (stx-transfer? amount sender (as-contract tx-sender)))

    ;; Mint vault tokens to user
    (try! (ft-mint? vault-token current-shares sender))

    ;; Update user balances
    (map-set user-balances sender
      (+ (default-to u0 (map-get? user-balances sender)) amount))
    (map-set user-shares sender
      (+ (default-to u0 (map-get? user-shares sender)) current-shares))
    (map-set user-last-claim-height sender current-height)

    ;; Update total deposits
    (var-set total-deposits (+ (var-get total-deposits) amount))

    (ok current-shares)
  )
)

;; Withdraw STX by burning vault tokens
(define-public (withdraw (shares uint))
  (let
    (
      (sender tx-sender)
      (current-height burn-block-height)
      (user-share-balance (default-to u0 (map-get? user-shares sender)))
      (withdrawal-amount (calculate-withdrawal-amount shares))
      (accrued-yield (unwrap-panic (calculate-user-yield sender current-height)))
      (total-withdrawal (+ withdrawal-amount accrued-yield))
    )
    (asserts! (not (var-get vault-paused)) err-vault-paused)
    (asserts! (>= user-share-balance shares) err-insufficient-balance)
    (asserts! (>= (stx-get-balance (as-contract tx-sender)) total-withdrawal) err-insufficient-liquidity)

    ;; Update inflation index
    (unwrap-panic (update-inflation-index current-height))

    ;; Burn vault tokens
    (try! (ft-burn? vault-token shares sender))

    ;; Transfer STX back to user
    (try! (as-contract (stx-transfer? total-withdrawal tx-sender sender)))

    ;; Update user balances
    (map-set user-shares sender (- user-share-balance shares))
    (map-set user-last-claim-height sender current-height)

    ;; Update total deposits
    (var-set total-deposits (- (var-get total-deposits) withdrawal-amount))

    (ok total-withdrawal)
  )
)

;; Claim accrued yield without withdrawing principal
(define-public (claim-yield)
  (let
    (
      (sender tx-sender)
      (current-height burn-block-height)
      (accrued-yield (unwrap-panic (calculate-user-yield sender current-height)))
    )
    (asserts! (> accrued-yield u0) err-invalid-amount)
    (asserts! (>= (stx-get-balance (as-contract tx-sender)) accrued-yield) err-insufficient-liquidity)

    ;; Update inflation index
    (unwrap-panic (update-inflation-index current-height))

    ;; Transfer yield to user
    (try! (as-contract (stx-transfer? accrued-yield tx-sender sender)))

    ;; Update user's last claim height
    (map-set user-last-claim-height sender current-height)

    ;; Update total yield earned
    (var-set total-yield-earned (+ (var-get total-yield-earned) accrued-yield))

    (ok accrued-yield)
  )
)

;; Add a new yield instrument (owner only)
(define-public (add-yield-instrument (name (string-ascii 50)) (initial-value uint) (yield-rate uint))
  (let
    (
      (instrument-id (var-get next-instrument-id))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> yield-rate u0) err-invalid-amount)

    (map-set yield-instruments
      { instrument-id: instrument-id }
      {
        name: name,
        total-value: initial-value,
        yield-rate: yield-rate,
        active: true
      }
    )

    (var-set next-instrument-id (+ instrument-id u1))
    (ok instrument-id)
  )
)

;; Update inflation adjustment rate (owner only)
(define-public (set-inflation-adjustment-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-rate u100000) err-inflation-rate-invalid) ;; Max 10%
    (var-set inflation-adjustment-rate new-rate)
    (ok true)
  )
)

;; Update base yield rate (owner only)
(define-public (set-base-yield-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-rate u200000) err-inflation-rate-invalid) ;; Max 20%
    (var-set base-yield-rate new-rate)
    (ok true)
  )
)

;; Pause/unpause the vault (owner only)
(define-public (set-vault-paused (paused bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set vault-paused paused)
    (ok true)
  )
)

;; read only functions

;; Get user's vault token balance
(define-read-only (get-user-balance (user principal))
  (ok (default-to u0 (map-get? user-balances user)))
)

;; Get user's share balance
(define-read-only (get-user-shares (user principal))
  (ok (default-to u0 (map-get? user-shares user)))
)

;; Get current inflation index
(define-read-only (get-inflation-index)
  (ok (var-get inflation-index))
)

;; Get total deposits in vault
(define-read-only (get-total-deposits)
  (ok (var-get total-deposits))
)

;; Get total yield earned
(define-read-only (get-total-yield-earned)
  (ok (var-get total-yield-earned))
)

;; Get vault status
(define-read-only (get-vault-status)
  (ok {
    paused: (var-get vault-paused),
    total-deposits: (var-get total-deposits),
    total-yield: (var-get total-yield-earned),
    inflation-index: (var-get inflation-index),
    base-yield-rate: (var-get base-yield-rate),
    inflation-adjustment: (var-get inflation-adjustment-rate)
  })
)

;; Get yield instrument details
(define-read-only (get-yield-instrument (instrument-id uint))
  (ok (map-get? yield-instruments { instrument-id: instrument-id }))
)

;; Calculate current share price
(define-read-only (get-share-price)
  (let
    (
      (total-supply (ft-get-supply vault-token))
      (total-value (var-get total-deposits))
    )
    (if (is-eq total-supply u0)
      (ok scale-factor)
      (ok (/ (* total-value scale-factor) total-supply))
    )
  )
)

;; Get user's estimated total value (principal + yield) at current height
(define-read-only (get-user-total-value (user principal))
  (let
    (
      (user-balance (default-to u0 (map-get? user-balances user)))
      (current-height burn-block-height)
      (accrued-yield (unwrap! (calculate-user-yield user current-height) err-yield-calculation-failed))
    )
    (ok (+ user-balance accrued-yield))
  )
)

;; private functions

;; Calculate shares to mint based on deposit amount
(define-private (calculate-shares (amount uint))
  (let
    (
      (total-supply (ft-get-supply vault-token))
      (total-value (var-get total-deposits))
    )
    (if (is-eq total-supply u0)
      amount ;; First deposit: 1:1 ratio
      (/ (* amount total-supply) total-value)
    )
  )
)

;; Calculate withdrawal amount based on shares
(define-private (calculate-withdrawal-amount (shares uint))
  (let
    (
      (total-supply (ft-get-supply vault-token))
      (total-value (var-get total-deposits))
    )
    (if (is-eq total-supply u0)
      u0
      (/ (* shares total-value) total-supply)
    )
  )
)

;; Calculate user's accrued yield
(define-private (calculate-user-yield (user principal) (current-height uint))
  (let
    (
      (user-balance (default-to u0 (map-get? user-balances user)))
      (last-claim (default-to current-height (map-get? user-last-claim-height user)))
      (blocks-elapsed (if (>= current-height last-claim) (- current-height last-claim) u0))
      (base-yield (var-get base-yield-rate))
      (inflation-adj (var-get inflation-adjustment-rate))
      (effective-rate (+ base-yield inflation-adj))
    )
    ;; Simplified yield calculation: balance * rate * blocks / (scale-factor * blocks-per-year)
    ;; Assuming ~52560 blocks per year (10 min block time on Bitcoin)
    (ok (/ (* (* user-balance effective-rate) blocks-elapsed) (* scale-factor u52560)))
  )
)

;; Update the inflation index based on time elapsed
(define-private (update-inflation-index (current-height uint))
  (let
    (
      (last-update (var-get last-update-height))
      (blocks-elapsed (if (>= current-height last-update) (- current-height last-update) u0))
      (current-index (var-get inflation-index))
      (inflation-rate (var-get inflation-adjustment-rate))
    )
    (begin
      (if (> blocks-elapsed u0)
        (let
          (
            (index-increase (/ (* inflation-rate blocks-elapsed) u52560))
            (new-index (+ current-index (/ (* current-index index-increase) scale-factor)))
          )
          (begin
            (var-set inflation-index new-index)
            (var-set last-update-height current-height)
            true
          )
        )
        true
      )
      (ok true)
    )
  )
)
