;; title: PayoutGov
;; version: 1.0.0
;; summary: Shareholder voting protocol for dividend policy decisions
;; description: A governance protocol for capital distribution strategies featuring
;;              oracle-fed yield optimization and automated payout mechanisms

;; ==========================================
;; TRAITS
;; ==========================================

;; ==========================================
;; TOKEN DEFINITIONS
;; ==========================================

;; Governance token representing shareholder stakes
(define-fungible-token payout-shares)

;; ==========================================
;; CONSTANTS
;; ==========================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-INITIALIZED (err u101))
(define-constant ERR-NOT-INITIALIZED (err u102))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u103))
(define-constant ERR-PROPOSAL-EXPIRED (err u104))
(define-constant ERR-PROPOSAL-ACTIVE (err u105))
(define-constant ERR-ALREADY-VOTED (err u106))
(define-constant ERR-INSUFFICIENT-SHARES (err u107))
(define-constant ERR-INVALID-AMOUNT (err u108))
(define-constant ERR-PAYOUT-NOT-READY (err u109))
(define-constant ERR-NO-CLAIMABLE-AMOUNT (err u110))
(define-constant ERR-ORACLE-NOT-SET (err u111))
(define-constant ERR-INVALID-YIELD-RATE (err u112))
(define-constant ERR-COOLDOWN-ACTIVE (err u113))
(define-constant ERR-TRANSFER-FAILED (err u114))
(define-constant ERR-PROPOSAL-NOT-PASSED (err u115))

;; Protocol constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant VOTING-PERIOD u1440) ;; ~10 days in blocks
(define-constant QUORUM-PERCENTAGE u20) ;; 20% of total shares needed for quorum
(define-constant APPROVAL-THRESHOLD u51) ;; 51% approval needed to pass
(define-constant PAYOUT-COOLDOWN u144) ;; ~1 day cooldown between payouts
(define-constant MAX-YIELD-RATE u10000) ;; Maximum yield rate (100% in basis points)
(define-constant BASIS-POINTS u10000) ;; 100% = 10000 basis points

;; Proposal types
(define-constant PROPOSAL-TYPE-DIVIDEND u1)
(define-constant PROPOSAL-TYPE-YIELD-STRATEGY u2)
(define-constant PROPOSAL-TYPE-PARAMETER-CHANGE u3)

;; ==========================================
;; DATA VARIABLES
;; ==========================================

;; Protocol state
(define-data-var contract-initialized bool false)
(define-data-var total-shares-supply uint u0)
(define-data-var treasury-balance uint u0)
(define-data-var proposal-counter uint u0)
(define-data-var last-payout-block uint u0)

;; Oracle data
(define-data-var oracle-address (optional principal) none)
(define-data-var current-yield-rate uint u500) ;; Default 5% yield rate (500 basis points)
(define-data-var yield-last-updated uint u0)

;; Payout state
(define-data-var current-payout-epoch uint u0)
(define-data-var pending-payout-amount uint u0)
(define-data-var payout-per-share uint u0)

;; ==========================================
;; DATA MAPS
;; ==========================================

;; Shareholder information
(define-map shareholders principal {
    shares: uint,
    last-claimed-epoch: uint,
    total-claimed: uint
})

;; Proposal storage
(define-map proposals uint {
    proposer: principal,
    proposal-type: uint,
    title: (string-ascii 64),
    description: (string-ascii 256),
    amount: uint,
    target-yield-rate: uint,
    start-block: uint,
    end-block: uint,
    votes-for: uint,
    votes-against: uint,
    executed: bool,
    passed: bool
})

;; Vote tracking
(define-map votes {proposal-id: uint, voter: principal} {
    amount: uint,
    support: bool
})

;; Claim tracking per epoch
(define-map epoch-claims {epoch: uint, shareholder: principal} bool)

;; ==========================================
;; PRIVATE FUNCTIONS
;; ==========================================

;; Check if caller is contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT-OWNER))

;; Check if caller is oracle
(define-private (is-oracle)
    (match (var-get oracle-address)
        oracle (is-eq tx-sender oracle)
        false))

;; Calculate payout for a shareholder
(define-private (calculate-shareholder-payout (shareholder principal))
    (let (
        (holder-data (default-to {shares: u0, last-claimed-epoch: u0, total-claimed: u0}
                                 (map-get? shareholders shareholder)))
        (shares (get shares holder-data))
        (payout-rate (var-get payout-per-share))
    )
    (/ (* shares payout-rate) BASIS-POINTS)))

;; Check if proposal has reached quorum
(define-private (has-quorum (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (let (
            (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
            (total-supply (var-get total-shares-supply))
            (quorum-needed (/ (* total-supply QUORUM-PERCENTAGE) u100))
        )
        (>= total-votes quorum-needed))
        false))

;; Check if proposal has passed
(define-private (has-passed (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (let (
            (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
            (approval-percentage (if (> total-votes u0)
                                    (/ (* (get votes-for proposal) u100) total-votes)
                                    u0))
        )
        (and (has-quorum proposal-id)
             (>= approval-percentage APPROVAL-THRESHOLD)))
        false))

;; ==========================================
;; PUBLIC FUNCTIONS
;; ==========================================

;; Initialize the contract
(define-public (initialize (initial-treasury uint))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (not (var-get contract-initialized)) ERR-ALREADY-INITIALIZED)
        (var-set contract-initialized true)
        (var-set treasury-balance initial-treasury)
        (var-set last-payout-block stacks-block-height)
        (ok true)))

;; Issue shares to a shareholder
(define-public (issue-shares (recipient principal) (amount uint))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (var-get contract-initialized) ERR-NOT-INITIALIZED)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (let (
            (current-holder (default-to {shares: u0, last-claimed-epoch: u0, total-claimed: u0}
                                        (map-get? shareholders recipient)))
            (new-shares (+ (get shares current-holder) amount))
        )
        (try! (ft-mint? payout-shares amount recipient))
        (map-set shareholders recipient (merge current-holder {shares: new-shares}))
        (var-set total-shares-supply (+ (var-get total-shares-supply) amount))
        (ok new-shares))))

;; Transfer shares between shareholders
(define-public (transfer-shares (amount uint) (sender principal) (recipient principal))
    (begin
        (asserts! (is-eq tx-sender sender) ERR-NOT-AUTHORIZED)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (let (
            (sender-data (default-to {shares: u0, last-claimed-epoch: u0, total-claimed: u0}
                                     (map-get? shareholders sender)))
            (recipient-data (default-to {shares: u0, last-claimed-epoch: u0, total-claimed: u0}
                                        (map-get? shareholders recipient)))
        )
        (asserts! (>= (get shares sender-data) amount) ERR-INSUFFICIENT-SHARES)
        (try! (ft-transfer? payout-shares amount sender recipient))
        (map-set shareholders sender (merge sender-data {shares: (- (get shares sender-data) amount)}))
        (map-set shareholders recipient (merge recipient-data {shares: (+ (get shares recipient-data) amount)}))
        (ok true))))

;; Set oracle address (owner only)
(define-public (set-oracle (oracle principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (var-set oracle-address (some oracle))
        (ok true)))

;; Oracle updates yield rate
(define-public (update-yield-rate (new-rate uint))
    (begin
        (asserts! (is-oracle) ERR-NOT-AUTHORIZED)
        (asserts! (<= new-rate MAX-YIELD-RATE) ERR-INVALID-YIELD-RATE)
        (var-set current-yield-rate new-rate)
        (var-set yield-last-updated stacks-block-height)
        (ok new-rate)))

;; Create a dividend proposal
(define-public (create-dividend-proposal (title (string-ascii 64))
                                         (description (string-ascii 256))
                                         (payout-amount uint))
    (begin
        (asserts! (var-get contract-initialized) ERR-NOT-INITIALIZED)
        (let (
            (proposer-data (default-to {shares: u0, last-claimed-epoch: u0, total-claimed: u0}
                                       (map-get? shareholders tx-sender)))
            (proposal-id (+ (var-get proposal-counter) u1))
        )
        (asserts! (> (get shares proposer-data) u0) ERR-INSUFFICIENT-SHARES)
        (asserts! (<= payout-amount (var-get treasury-balance)) ERR-INVALID-AMOUNT)
        (map-set proposals proposal-id {
            proposer: tx-sender,
            proposal-type: PROPOSAL-TYPE-DIVIDEND,
            title: title,
            description: description,
            amount: payout-amount,
            target-yield-rate: u0,
            start-block: stacks-block-height,
            end-block: (+ stacks-block-height VOTING-PERIOD),
            votes-for: u0,
            votes-against: u0,
            executed: false,
            passed: false
        })
        (var-set proposal-counter proposal-id)
        (ok proposal-id))))

;; Create a yield strategy proposal
(define-public (create-yield-strategy-proposal (title (string-ascii 64))
                                               (description (string-ascii 256))
                                               (target-yield uint))
    (begin
        (asserts! (var-get contract-initialized) ERR-NOT-INITIALIZED)
        (let (
            (proposer-data (default-to {shares: u0, last-claimed-epoch: u0, total-claimed: u0}
                                       (map-get? shareholders tx-sender)))
            (proposal-id (+ (var-get proposal-counter) u1))
        )
        (asserts! (> (get shares proposer-data) u0) ERR-INSUFFICIENT-SHARES)
        (asserts! (<= target-yield MAX-YIELD-RATE) ERR-INVALID-YIELD-RATE)
        (map-set proposals proposal-id {
            proposer: tx-sender,
            proposal-type: PROPOSAL-TYPE-YIELD-STRATEGY,
            title: title,
            description: description,
            amount: u0,
            target-yield-rate: target-yield,
            start-block: stacks-block-height,
            end-block: (+ stacks-block-height VOTING-PERIOD),
            votes-for: u0,
            votes-against: u0,
            executed: false,
            passed: false
        })
        (var-set proposal-counter proposal-id)
        (ok proposal-id))))

;; Vote on a proposal
(define-public (vote (proposal-id uint) (support bool))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        (voter-data (default-to {shares: u0, last-claimed-epoch: u0, total-claimed: u0}
                                (map-get? shareholders tx-sender)))
        (voter-shares (get shares voter-data))
    )
    (asserts! (> voter-shares u0) ERR-INSUFFICIENT-SHARES)
    (asserts! (<= stacks-block-height (get end-block proposal)) ERR-PROPOSAL-EXPIRED)
    (asserts! (is-none (map-get? votes {proposal-id: proposal-id, voter: tx-sender})) ERR-ALREADY-VOTED)

    ;; Record vote
    (map-set votes {proposal-id: proposal-id, voter: tx-sender} {
        amount: voter-shares,
        support: support
    })

    ;; Update proposal vote counts
    (if support
        (map-set proposals proposal-id (merge proposal {votes-for: (+ (get votes-for proposal) voter-shares)}))
        (map-set proposals proposal-id (merge proposal {votes-against: (+ (get votes-against proposal) voter-shares)})))

    (ok true)))

;; Execute a passed dividend proposal
(define-public (execute-dividend-proposal (proposal-id uint))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
    )
    (asserts! (> stacks-block-height (get end-block proposal)) ERR-PROPOSAL-ACTIVE)
    (asserts! (not (get executed proposal)) ERR-ALREADY-INITIALIZED)
    (asserts! (is-eq (get proposal-type proposal) PROPOSAL-TYPE-DIVIDEND) ERR-NOT-AUTHORIZED)
    (asserts! (has-passed proposal-id) ERR-PROPOSAL-NOT-PASSED)
    (asserts! (>= (- stacks-block-height (var-get last-payout-block)) PAYOUT-COOLDOWN) ERR-COOLDOWN-ACTIVE)

    (let (
        (payout-amount (get amount proposal))
        (total-supply (var-get total-shares-supply))
        (per-share-payout (/ (* payout-amount BASIS-POINTS) total-supply))
        (new-epoch (+ (var-get current-payout-epoch) u1))
    )
    ;; Update payout state
    (var-set current-payout-epoch new-epoch)
    (var-set pending-payout-amount payout-amount)
    (var-set payout-per-share per-share-payout)
    (var-set treasury-balance (- (var-get treasury-balance) payout-amount))
    (var-set last-payout-block stacks-block-height)

    ;; Mark proposal as executed
    (map-set proposals proposal-id (merge proposal {executed: true, passed: true}))

    (ok new-epoch))))

;; Execute a passed yield strategy proposal
(define-public (execute-yield-strategy-proposal (proposal-id uint))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
    )
    (asserts! (> stacks-block-height (get end-block proposal)) ERR-PROPOSAL-ACTIVE)
    (asserts! (not (get executed proposal)) ERR-ALREADY-INITIALIZED)
    (asserts! (is-eq (get proposal-type proposal) PROPOSAL-TYPE-YIELD-STRATEGY) ERR-NOT-AUTHORIZED)
    (asserts! (has-passed proposal-id) ERR-PROPOSAL-NOT-PASSED)

    ;; Update yield rate based on governance decision
    (var-set current-yield-rate (get target-yield-rate proposal))

    ;; Mark proposal as executed
    (map-set proposals proposal-id (merge proposal {executed: true, passed: true}))

    (ok true)))

;; Claim dividend payout
(define-public (claim-dividend)
    (let (
        (current-epoch (var-get current-payout-epoch))
        (holder-data (default-to {shares: u0, last-claimed-epoch: u0, total-claimed: u0}
                                 (map-get? shareholders tx-sender)))
    )
    (asserts! (> current-epoch u0) ERR-PAYOUT-NOT-READY)
    (asserts! (> (get shares holder-data) u0) ERR-INSUFFICIENT-SHARES)
    (asserts! (is-none (map-get? epoch-claims {epoch: current-epoch, shareholder: tx-sender})) ERR-NO-CLAIMABLE-AMOUNT)

    (let (
        (claimable-amount (calculate-shareholder-payout tx-sender))
    )
    (asserts! (> claimable-amount u0) ERR-NO-CLAIMABLE-AMOUNT)

    ;; Mark as claimed for this epoch
    (map-set epoch-claims {epoch: current-epoch, shareholder: tx-sender} true)

    ;; Update shareholder data
    (map-set shareholders tx-sender (merge holder-data {
        last-claimed-epoch: current-epoch,
        total-claimed: (+ (get total-claimed holder-data) claimable-amount)
    }))

    ;; Transfer STX to shareholder
    (try! (stx-transfer? claimable-amount (as-contract tx-sender) tx-sender))

    (ok claimable-amount))))

;; Deposit to treasury
(define-public (deposit-to-treasury (amount uint))
    (begin
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set treasury-balance (+ (var-get treasury-balance) amount))
        (ok (var-get treasury-balance))))

;; ==========================================
;; READ-ONLY FUNCTIONS
;; ==========================================

;; Get protocol status
(define-read-only (get-protocol-status)
    {
        initialized: (var-get contract-initialized),
        total-shares: (var-get total-shares-supply),
        treasury-balance: (var-get treasury-balance),
        current-yield-rate: (var-get current-yield-rate),
        current-epoch: (var-get current-payout-epoch),
        proposal-count: (var-get proposal-counter)
    })

;; Get shareholder info
(define-read-only (get-shareholder-info (shareholder principal))
    (map-get? shareholders shareholder))

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id))

;; Get proposal status
(define-read-only (get-proposal-status (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (ok {
            is-active: (<= stacks-block-height (get end-block proposal)),
            has-quorum: (has-quorum proposal-id),
            has-passed: (has-passed proposal-id),
            is-executed: (get executed proposal),
            votes-for: (get votes-for proposal),
            votes-against: (get votes-against proposal),
            blocks-remaining: (if (<= stacks-block-height (get end-block proposal))
                                (- (get end-block proposal) stacks-block-height)
                                u0)
        })
        ERR-PROPOSAL-NOT-FOUND))

;; Get vote info
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes {proposal-id: proposal-id, voter: voter}))

;; Get claimable dividend amount
(define-read-only (get-claimable-amount (shareholder principal))
    (let (
        (current-epoch (var-get current-payout-epoch))
        (already-claimed (is-some (map-get? epoch-claims {epoch: current-epoch, shareholder: shareholder})))
    )
    (if already-claimed
        u0
        (calculate-shareholder-payout shareholder))))

;; Get oracle info
(define-read-only (get-oracle-info)
    {
        oracle-address: (var-get oracle-address),
        current-yield-rate: (var-get current-yield-rate),
        last-updated: (var-get yield-last-updated)
    })

;; Get current payout info
(define-read-only (get-payout-info)
    {
        current-epoch: (var-get current-payout-epoch),
        pending-amount: (var-get pending-payout-amount),
        per-share-rate: (var-get payout-per-share),
        last-payout-block: (var-get last-payout-block),
        cooldown-remaining: (if (>= (- stacks-block-height (var-get last-payout-block)) PAYOUT-COOLDOWN)
                               u0
                               (- PAYOUT-COOLDOWN (- stacks-block-height (var-get last-payout-block))))
    })

;; Check if address has claimed current epoch
(define-read-only (has-claimed-epoch (shareholder principal) (epoch uint))
    (is-some (map-get? epoch-claims {epoch: epoch, shareholder: shareholder})))

;; Get share balance
(define-read-only (get-share-balance (shareholder principal))
    (ft-get-balance payout-shares shareholder))

;; Get total shares supply
(define-read-only (get-total-shares)
    (var-get total-shares-supply))
