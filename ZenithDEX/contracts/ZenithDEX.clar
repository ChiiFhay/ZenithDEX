;; ZenithDEX - Decentralized Exchange Protocol
;; Constant-product AMM on Stacks with Bitcoin finality

;; Constants
(define-constant protocol-deployer tx-sender)
(define-constant err-unauthorized (err u300))
(define-constant err-paused (err u301))
(define-constant err-insufficient-liquidity (err u302))
(define-constant err-invalid-value (err u303))
(define-constant err-slippage-exceeded (err u304))
(define-constant err-zero-amount (err u305))
(define-constant err-vault-exists (err u306))
(define-constant err-vault-not-found (err u307))
(define-constant err-insufficient-balance (err u308))

(define-constant scale-factor u1000)
(define-constant fee-rate u3) ;; 0.3% fee per swap

;; State Variables
(define-data-var vault-counter uint u0)

;; Storage Maps
(define-map zenith-vaults
  { vault-id: uint }
  {
    coin-left: principal,
    coin-right: principal,
    balance-left: uint,
    balance-right: uint,
    zenith-supply: uint
  }
)

(define-map zenith-stakes
  { vault-id: uint, investor: principal }
  { zenith-amount: uint }
)

(define-map vault-catalog
  { creator: principal, coin-left: principal, coin-right: principal }
  { vault-id: uint }
)

;; Read-only Functions

(define-read-only (get-vault (vault-id uint))
  (map-get? zenith-vaults { vault-id: vault-id })
)

(define-read-only (get-zenith-stake (vault-id uint) (investor principal))
  (default-to
    { zenith-amount: u0 }
    (map-get? zenith-stakes { vault-id: vault-id, investor: investor })
  )
)

(define-read-only (find-vault (coin-left principal) (coin-right principal))
  (map-get? vault-catalog { creator: protocol-deployer, coin-left: coin-left, coin-right: coin-right })
)

(define-read-only (derive-output (amount-in uint) (balance-in uint) (balance-out uint))
  (let
    (
      (amount-in-with-fee (- (* amount-in (- scale-factor fee-rate)) u0))
      (numerator (* amount-in-with-fee balance-out))
      (denominator (+ (* balance-in scale-factor) amount-in-with-fee))
    )
    (ok (/ numerator denominator))
  )
)

(define-read-only (forecast-swap (vault-id uint) (coin-in principal) (amount-in uint))
  (let
    (
      (vault (unwrap! (get-vault vault-id) err-vault-not-found))
      (coin-left (get coin-left vault))
      (coin-right (get coin-right vault))
      (balance-left (get balance-left vault))
      (balance-right (get balance-right vault))
    )
    (if (is-eq coin-in coin-left)
      (derive-output amount-in balance-left balance-right)
      (if (is-eq coin-in coin-right)
        (derive-output amount-in balance-right balance-left)
        err-vault-not-found
      )
    )
  )
)

;; Helper Functions

(define-private (min-of (x uint) (y uint))
  (if (< x y) x y)
)

;; Public Functions

(define-public (create-vault (coin-left principal) (coin-right principal) (seed-left uint) (seed-right uint))
  (let
    (
      (vault-id (var-get vault-counter))
      (initial-zenith (sqrti (* seed-left seed-right)))
    )
    (asserts! (> seed-left u0) err-zero-amount)
    (asserts! (> seed-right u0) err-zero-amount)
    (asserts! (is-none (find-vault coin-left coin-right)) err-vault-exists)

    ;; Store vault state
    (map-set zenith-vaults
      { vault-id: vault-id }
      {
        coin-left: coin-left,
        coin-right: coin-right,
        balance-left: seed-left,
        balance-right: seed-right,
        zenith-supply: initial-zenith
      }
    )

    ;; Register vault
    (map-set vault-catalog
      { creator: protocol-deployer, coin-left: coin-left, coin-right: coin-right }
      { vault-id: vault-id }
    )

    ;; Credit initial zenith tokens
    (map-set zenith-stakes
      { vault-id: vault-id, investor: tx-sender }
      { zenith-amount: initial-zenith }
    )

    ;; Advance counter
    (var-set vault-counter (+ vault-id u1))

    (ok vault-id)
  )
)

(define-public (fund-vault (vault-id uint) (amount-left uint) (amount-right uint) (min-zenith uint))
  (let
    (
      (vault (unwrap! (get-vault vault-id) err-vault-not-found))
      (balance-left (get balance-left vault))
      (balance-right (get balance-right vault))
      (zenith-supply (get zenith-supply vault))
      (zenith-minted (min-of
        (/ (* amount-left zenith-supply) balance-left)
        (/ (* amount-right zenith-supply) balance-right)
      ))
      (current-zenith (get zenith-amount (get-zenith-stake vault-id tx-sender)))
    )
    (asserts! (> amount-left u0) err-zero-amount)
    (asserts! (> amount-right u0) err-zero-amount)
    (asserts! (>= zenith-minted min-zenith) err-slippage-exceeded)

    ;; Update balances
    (map-set zenith-vaults
      { vault-id: vault-id }
      (merge vault {
        balance-left: (+ balance-left amount-left),
        balance-right: (+ balance-right amount-right),
        zenith-supply: (+ zenith-supply zenith-minted)
      })
    )

    ;; Update zenith stake
    (map-set zenith-stakes
      { vault-id: vault-id, investor: tx-sender }
      { zenith-amount: (+ current-zenith zenith-minted) }
    )

    (ok zenith-minted)
  )
)

(define-public (drain-vault (vault-id uint) (zenith-burned uint) (min-left uint) (min-right uint))
  (let
    (
      (vault (unwrap! (get-vault vault-id) err-vault-not-found))
      (balance-left (get balance-left vault))
      (balance-right (get balance-right vault))
      (zenith-supply (get zenith-supply vault))
      (current-zenith (get zenith-amount (get-zenith-stake vault-id tx-sender)))
      (out-left (/ (* zenith-burned balance-left) zenith-supply))
      (out-right (/ (* zenith-burned balance-right) zenith-supply))
    )
    (asserts! (> zenith-burned u0) err-zero-amount)
    (asserts! (>= current-zenith zenith-burned) err-insufficient-balance)
    (asserts! (>= out-left min-left) err-slippage-exceeded)
    (asserts! (>= out-right min-right) err-slippage-exceeded)

    ;; Update balances
    (map-set zenith-vaults
      { vault-id: vault-id }
      (merge vault {
        balance-left: (- balance-left out-left),
        balance-right: (- balance-right out-right),
        zenith-supply: (- zenith-supply zenith-burned)
      })
    )

    ;; Update zenith stake
    (map-set zenith-stakes
      { vault-id: vault-id, investor: tx-sender }
      { zenith-amount: (- current-zenith zenith-burned) }
    )

    (ok { out-left: out-left, out-right: out-right })
  )
)

(define-public (swap-left-for-right (vault-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (vault (unwrap! (get-vault vault-id) err-vault-not-found))
      (balance-left (get balance-left vault))
      (balance-right (get balance-right vault))
      (amount-out (unwrap! (derive-output amount-in balance-left balance-right) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update balances
    (map-set zenith-vaults
      { vault-id: vault-id }
      (merge vault {
        balance-left: (+ balance-left amount-in),
        balance-right: (- balance-right amount-out)
      })
    )

    (ok amount-out)
  )
)

(define-public (swap-right-for-left (vault-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (vault (unwrap! (get-vault vault-id) err-vault-not-found))
      (balance-left (get balance-left vault))
      (balance-right (get balance-right vault))
      (amount-out (unwrap! (derive-output amount-in balance-right balance-left) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update balances
    (map-set zenith-vaults
      { vault-id: vault-id }
      (merge vault {
        balance-left: (- balance-left amount-out),
        balance-right: (+ balance-right amount-in)
      })
    )

    (ok amount-out)
  )
)