(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-access-point-inactive (err u105))
(define-constant err-user-not-registered (err u106))
(define-constant err-invalid-session (err u107))
(define-constant err-session-expired (err u108))

(define-fungible-token wifi-reward-token)

(define-map access-points
    principal
    {
        location: (string-ascii 100),
        bandwidth: uint,
        is-active: bool,
        reward-rate: uint,
        total-sessions: uint,
        owner-earnings: uint,
    }
)

(define-map user-profiles
    principal
    {
        reputation-score: uint,
        total-shared: uint,
        total-earned: uint,
        sessions-hosted: uint,
        sessions-used: uint,
        is-verified: bool,
    }
)

(define-map wifi-sessions
    uint
    {
        host: principal,
        user: principal,
        access-point: principal,
        start-block: uint,
        end-block: uint,
        data-used: uint,
        reward-amount: uint,
        is-active: bool,
        session-rating: uint,
    }
)

(define-map session-counter
    uint
    uint
)
(define-data-var next-session-id uint u1)
(define-data-var total-reward-pool uint u0)
(define-data-var platform-fee-rate uint u5)
(define-data-var min-session-duration uint u10)
(define-data-var max-session-duration uint u1000)

(define-read-only (get-access-point (owner principal))
    (map-get? access-points owner)
)

(define-read-only (get-user-profile (user principal))
    (map-get? user-profiles user)
)

(define-read-only (get-wifi-session (session-id uint))
    (map-get? wifi-sessions session-id)
)

(define-read-only (get-next-session-id)
    (var-get next-session-id)
)

(define-read-only (get-total-reward-pool)
    (var-get total-reward-pool)
)

(define-read-only (get-platform-fee-rate)
    (var-get platform-fee-rate)
)

(define-read-only (calculate-reward
        (data-used uint)
        (reward-rate uint)
    )
    (* data-used reward-rate)
)

(define-read-only (get-user-balance (user principal))
    (ft-get-balance wifi-reward-token user)
)

(define-public (register-access-point
        (location (string-ascii 100))
        (bandwidth uint)
        (reward-rate uint)
    )
    (let ((existing-ap (get-access-point tx-sender)))
        (asserts! (is-none existing-ap) err-already-exists)
        (asserts! (> bandwidth u0) err-invalid-amount)
        (asserts! (> reward-rate u0) err-invalid-amount)
        (map-set access-points tx-sender {
            location: location,
            bandwidth: bandwidth,
            is-active: true,
            reward-rate: reward-rate,
            total-sessions: u0,
            owner-earnings: u0,
        })
        (ok true)
    )
)

(define-public (register-user)
    (let ((existing-user (get-user-profile tx-sender)))
        (asserts! (is-none existing-user) err-already-exists)
        (map-set user-profiles tx-sender {
            reputation-score: u100,
            total-shared: u0,
            total-earned: u0,
            sessions-hosted: u0,
            sessions-used: u0,
            is-verified: false,
        })
        (ok true)
    )
)

(define-public (toggle-access-point-status)
    (let ((ap (unwrap! (get-access-point tx-sender) err-not-found)))
        (map-set access-points tx-sender
            (merge ap { is-active: (not (get is-active ap)) })
        )
        (ok (not (get is-active ap)))
    )
)

(define-public (start-wifi-session
        (host principal)
        (estimated-data uint)
    )
    (let (
            (session-id (var-get next-session-id))
            (ap (unwrap! (get-access-point host) err-not-found))
            (user (unwrap! (get-user-profile tx-sender) err-user-not-registered))
            (current-block stacks-block-height)
        )
        (asserts! (get is-active ap) err-access-point-inactive)
        (asserts! (> estimated-data u0) err-invalid-amount)
        (map-set wifi-sessions session-id {
            host: host,
            user: tx-sender,
            access-point: host,
            start-block: current-block,
            end-block: u0,
            data-used: u0,
            reward-amount: u0,
            is-active: true,
            session-rating: u0,
        })
        (var-set next-session-id (+ session-id u1))
        (ok session-id)
    )
)

(define-public (end-wifi-session
        (session-id uint)
        (data-used uint)
    )
    (let (
            (session (unwrap! (get-wifi-session session-id) err-not-found))
            (current-block stacks-block-height)
            (session-duration (- current-block (get start-block session)))
            (ap (unwrap! (get-access-point (get host session)) err-not-found))
            (reward-amount (calculate-reward data-used (get reward-rate ap)))
            (platform-fee (/ (* reward-amount (var-get platform-fee-rate)) u100))
            (host-reward (- reward-amount platform-fee))
        )
        (asserts! (is-eq tx-sender (get user session)) err-owner-only)
        (asserts! (get is-active session) err-invalid-session)
        (asserts! (>= session-duration (var-get min-session-duration))
            err-invalid-session
        )
        (asserts! (<= session-duration (var-get max-session-duration))
            err-session-expired
        )
        (asserts! (> data-used u0) err-invalid-amount)

        (try! (ft-mint? wifi-reward-token reward-amount (get host session)))

        (map-set wifi-sessions session-id
            (merge session {
                end-block: current-block,
                data-used: data-used,
                reward-amount: reward-amount,
                is-active: false,
            })
        )

        (let (
                (updated-ap (merge ap {
                    total-sessions: (+ (get total-sessions ap) u1),
                    owner-earnings: (+ (get owner-earnings ap) host-reward),
                }))
                (host-profile (default-to {
                    reputation-score: u100,
                    total-shared: u0,
                    total-earned: u0,
                    sessions-hosted: u0,
                    sessions-used: u0,
                    is-verified: false,
                }
                    (get-user-profile (get host session))
                ))
                (user-profile (unwrap! (get-user-profile tx-sender) err-user-not-registered))
            )
            (map-set access-points (get host session) updated-ap)
            (map-set user-profiles (get host session)
                (merge host-profile {
                    sessions-hosted: (+ (get sessions-hosted host-profile) u1),
                    total-earned: (+ (get total-earned host-profile) host-reward),
                    reputation-score: (+ (get reputation-score host-profile) u10),
                })
            )
            (map-set user-profiles tx-sender
                (merge user-profile {
                    sessions-used: (+ (get sessions-used user-profile) u1),
                    total-shared: (+ (get total-shared user-profile) data-used),
                })
            )
        )

        (var-set total-reward-pool (+ (var-get total-reward-pool) reward-amount))
        (ok reward-amount)
    )
)

(define-public (rate-session
        (session-id uint)
        (rating uint)
    )
    (let ((session (unwrap! (get-wifi-session session-id) err-not-found)))
        (asserts! (is-eq tx-sender (get user session)) err-owner-only)
        (asserts! (not (get is-active session)) err-invalid-session)
        (asserts! (<= rating u5) err-invalid-amount)
        (asserts! (> rating u0) err-invalid-amount)

        (map-set wifi-sessions session-id
            (merge session { session-rating: rating })
        )

        (let (
                (host-profile (default-to {
                    reputation-score: u100,
                    total-shared: u0,
                    total-earned: u0,
                    sessions-hosted: u0,
                    sessions-used: u0,
                    is-verified: false,
                }
                    (get-user-profile (get host session))
                ))
                (reputation-adjustment (if (>= rating u4)
                    u5
                    (if (>= rating u3)
                        u0
                        u5
                    )
                ))
            )
            (map-set user-profiles (get host session)
                (merge host-profile { reputation-score: (if (>= rating u3)
                    (+ (get reputation-score host-profile) reputation-adjustment)
                    (- (get reputation-score host-profile) reputation-adjustment)
                ) }
                ))
        )
        (ok true)
    )
)

(define-public (verify-user (user principal))
    (let ((user-profile (unwrap! (get-user-profile user) err-not-found)))
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set user-profiles user (merge user-profile { is-verified: true }))
        (ok true)
    )
)

(define-public (update-platform-fee (new-rate uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-rate u20) err-invalid-amount)
        (var-set platform-fee-rate new-rate)
        (ok new-rate)
    )
)

(define-public (withdraw-rewards (amount uint))
    (let ((user-balance (ft-get-balance wifi-reward-token tx-sender)))
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (>= user-balance amount) err-insufficient-funds)
        (try! (ft-burn? wifi-reward-token amount tx-sender))
        (ok amount)
    )
)

(define-public (transfer-tokens
        (amount uint)
        (recipient principal)
    )
    (let ((sender-balance (ft-get-balance wifi-reward-token tx-sender)))
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (>= sender-balance amount) err-insufficient-funds)
        (try! (ft-transfer? wifi-reward-token amount tx-sender recipient))
        (ok amount)
    )
)

(define-public (emergency-pause)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok true)
    )
)
