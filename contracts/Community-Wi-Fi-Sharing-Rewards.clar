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
(define-constant err-referral-not-found (err u109))
(define-constant err-self-referral (err u110))
(define-constant err-already-claimed (err u111))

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
(define-data-var referral-bonus uint u50)

(define-map referrals
    principal
    {
        referred-by: principal,
        referral-count: uint,
        total-referral-rewards: uint,
    }
)

(define-map referral-claims
    {
        referrer: principal,
        referee: principal,
    }
    bool
)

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

(define-read-only (get-referral-info (user principal))
    (map-get? referrals user)
)

(define-read-only (get-referral-bonus)
    (var-get referral-bonus)
)

(define-read-only (has-claimed-referral
        (referrer principal)
        (referee principal)
    )
    (default-to false
        (map-get? referral-claims {
            referrer: referrer,
            referee: referee,
        })
    )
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

(define-public (register-user-with-referral (referrer principal))
    (let ((existing-user (get-user-profile tx-sender)))
        (asserts! (is-none existing-user) err-already-exists)
        (asserts! (not (is-eq tx-sender referrer)) err-self-referral)
        (asserts! (is-some (get-user-profile referrer)) err-user-not-registered)
        (map-set user-profiles tx-sender {
            reputation-score: u100,
            total-shared: u0,
            total-earned: u0,
            sessions-hosted: u0,
            sessions-used: u0,
            is-verified: false,
        })
        (map-set referrals tx-sender {
            referred-by: referrer,
            referral-count: u0,
            total-referral-rewards: u0,
        })
        (let ((referrer-info (default-to {
                referred-by: tx-sender,
                referral-count: u0,
                total-referral-rewards: u0,
            }
                (get-referral-info referrer)
            )))
            (map-set referrals referrer
                (merge referrer-info { referral-count: (+ (get referral-count referrer-info) u1) })
            )
        )
        (ok true)
    )
)

(define-public (claim-referral-reward (referee principal))
    (let (
            (referee-info (unwrap! (get-referral-info referee) err-referral-not-found))
            (referrer-info (default-to {
                referred-by: tx-sender,
                referral-count: u0,
                total-referral-rewards: u0,
            }
                (get-referral-info tx-sender)
            ))
            (bonus-amount (var-get referral-bonus))
        )
        (asserts! (is-eq tx-sender (get referred-by referee-info)) err-owner-only)
        (asserts! (not (has-claimed-referral tx-sender referee))
            err-already-claimed
        )
        (asserts! (is-some (get-user-profile referee)) err-user-not-registered)
        (try! (ft-mint? wifi-reward-token bonus-amount tx-sender))
        (map-set referral-claims {
            referrer: tx-sender,
            referee: referee,
        }
            true
        )
        (map-set referrals tx-sender
            (merge referrer-info { total-referral-rewards: (+ (get total-referral-rewards referrer-info) bonus-amount) })
        )
        (ok bonus-amount)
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

(define-public (update-referral-bonus (new-bonus uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> new-bonus u0) err-invalid-amount)
        (var-set referral-bonus new-bonus)
        (ok new-bonus)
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

(define-constant err-invalid-rating (err u400))
(define-data-var feedback-next-id uint u1)

(define-map feedbacks
    uint
    {
        user: principal,
        rating: uint,
        note: (string-ascii 80),
        block: uint,
    }
)

(define-map user-feedback-stats
    principal
    {
        count: uint,
        sum: uint,
    }
)

(define-read-only (get-feedback (id uint))
    (map-get? feedbacks id)
)

(define-read-only (get-user-feedback-stats (user principal))
    (default-to {
        count: u0,
        sum: u0,
    }
        (map-get? user-feedback-stats user)
    )
)

(define-read-only (get-user-average-rating (user principal))
    (let ((stats (default-to {
            count: u0,
            sum: u0,
        }
            (map-get? user-feedback-stats user)
        )))
        (if (> (get count stats) u0)
            (some (/ (get sum stats) (get count stats)))
            none
        )
    )
)

(define-public (submit-feedback
        (rating uint)
        (note (string-ascii 80))
    )
    (let (
            (rid (var-get feedback-next-id))
            (blk stacks-block-height)
            (existing (map-get? user-feedback-stats tx-sender))
            (cur (default-to {
                count: u0,
                sum: u0,
            }
                existing
            ))
        )
        (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
        (map-set feedbacks rid {
            user: tx-sender,
            rating: rating,
            note: note,
            block: blk,
        })
        (map-set user-feedback-stats tx-sender {
            count: (+ (get count cur) u1),
            sum: (+ (get sum cur) rating),
        })
        (var-set feedback-next-id (+ rid u1))
        (ok rid)
    )
)
