;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u1100))
(define-constant err-not-found (err u1101))
(define-constant err-already-whitelisted (err u1102))
(define-constant err-not-whitelisted (err u1103))
(define-constant err-quota-exceeded (err u1104))
(define-constant err-tier-full (err u1105))
(define-constant err-invalid-tier (err u1106))
(define-constant err-pending-approval (err u1107))
(define-constant err-already-used (err u1108))

;; Data Variables
(define-data-var total-whitelisted uint u0)
(define-data-var application-nonce uint u0)

;; Tier Levels
(define-constant tier-bronze u1)
(define-constant tier-silver u2)
(define-constant tier-gold u3)
(define-constant tier-platinum u4)

;; Status
(define-constant status-pending u1)
(define-constant status-approved u2)
(define-constant status-rejected u3)
(define-constant status-revoked u4)

;; Data Maps
(define-map whitelist-members
    principal
    {
        tier: uint,
        approved-at: uint,
        approved-by: principal,
        quota-used: uint,
        quota-limit: uint,
        referrer: (optional principal),
        is-active: bool
    }
)

(define-map tier-config
    uint
    {
        name: (string-ascii 16),
        max-capacity: uint,
        current-count: uint,
        quota-limit: uint,
        requires-approval: bool
    }
)

(define-map applications
    uint
    {
        applicant: principal,
        requested-tier: uint,
        applied-at: uint,
        status: uint,
        processed-by: (optional principal),
        referrer: (optional principal)
    }
)

(define-map user-applications
    principal
    (list 10 uint)
)

(define-map tier-members
    uint
    (list 1000 principal)
)

;; Initialize tier configurations
(map-set tier-config tier-bronze
    { name: "Bronze", max-capacity: u1000, current-count: u0, quota-limit: u10, requires-approval: false }
)

(map-set tier-config tier-silver
    { name: "Silver", max-capacity: u500, current-count: u0, quota-limit: u25, requires-approval: false }
)

(map-set tier-config tier-gold
    { name: "Gold", max-capacity: u100, current-count: u0, quota-limit: u50, requires-approval: true }
)

(map-set tier-config tier-platinum
    { name: "Platinum", max-capacity: u20, current-count: u0, quota-limit: u100, requires-approval: true }
)

;; Private Functions
(define-private (is-valid-tier (tier uint))
    (and (>= tier tier-bronze) (<= tier tier-platinum))
)

;; Public Functions
(define-public (apply-for-whitelist (tier uint) (referrer (optional principal)))
    (let
        (
            (application-id (var-get application-nonce))
            (tier-info (unwrap! (map-get? tier-config tier) err-invalid-tier))
            (user-apps (default-to (list) (map-get? user-applications tx-sender)))
        )
        (asserts! (is-none (map-get? whitelist-members tx-sender)) err-already-whitelisted)
        (asserts! (is-valid-tier tier) err-invalid-tier)
        (asserts! (< (get current-count tier-info) (get max-capacity tier-info)) err-tier-full)
        
        (map-set applications application-id
            {
                applicant: tx-sender,
                requested-tier: tier,
                applied-at: stacks-block-height,
                status: status-pending,
                processed-by: none,
                referrer: referrer
            }
        )
        
        (if (not (get requires-approval tier-info))
            (try! (auto-approve application-id))
            true
        )
        
        (map-set user-applications tx-sender (unwrap-panic (as-max-len? (append user-apps application-id) u10)))
        (var-set application-nonce (+ application-id u1))
        (ok application-id)
    )
)

(define-public (approve-application (application-id uint))
    (let
        (
            (application (unwrap! (map-get? applications application-id) err-not-found))
            (tier-info (unwrap! (map-get? tier-config (get requested-tier application)) err-not-found))
            (tier-member-list (default-to (list) (map-get? tier-members (get requested-tier application))))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-eq (get status application) status-pending) err-already-used)
        
        (map-set whitelist-members (get applicant application)
            {
                tier: (get requested-tier application),
                approved-at: stacks-block-height,
                approved-by: tx-sender,
                quota-used: u0,
                quota-limit: (get quota-limit tier-info),
                referrer: (get referrer application),
                is-active: true
            }
        )
        
        (map-set applications application-id (merge application { status: status-approved, processed-by: (some tx-sender) }))
        (map-set tier-config (get requested-tier application) 
            (merge tier-info { current-count: (+ (get current-count tier-info) u1) })
        )
        (map-set tier-members (get requested-tier application) 
            (unwrap-panic (as-max-len? (append tier-member-list (get applicant application)) u1000))
        )
        (var-set total-whitelisted (+ (var-get total-whitelisted) u1))
        (ok true)
    )
)

(define-private (auto-approve (application-id uint))
    (let
        (
            (application (unwrap! (map-get? applications application-id) err-not-found))
            (tier-info (unwrap! (map-get? tier-config (get requested-tier application)) err-not-found))
            (tier-member-list (default-to (list) (map-get? tier-members (get requested-tier application))))
        )
        (map-set whitelist-members (get applicant application)
            {
                tier: (get requested-tier application),
                approved-at: stacks-block-height,
                approved-by: contract-owner,
                quota-used: u0,
                quota-limit: (get quota-limit tier-info),
                referrer: (get referrer application),
                is-active: true
            }
        )
        
        (map-set applications application-id (merge application { status: status-approved, processed-by: (some contract-owner) }))
        (map-set tier-config (get requested-tier application) 
            (merge tier-info { current-count: (+ (get current-count tier-info) u1) })
        )
        (map-set tier-members (get requested-tier application) 
            (unwrap-panic (as-max-len? (append tier-member-list (get applicant application)) u1000))
        )
        (var-set total-whitelisted (+ (var-get total-whitelisted) u1))
        (ok true)
    )
)

(define-public (use-quota (amount uint))
    (let
        (
            (member (unwrap! (map-get? whitelist-members tx-sender) err-not-whitelisted))
        )
        (asserts! (get is-active member) err-not-whitelisted)
        (asserts! (<= (+ (get quota-used member) amount) (get quota-limit member)) err-quota-exceeded)
        
        (map-set whitelist-members tx-sender (merge member { quota-used: (+ (get quota-used member) amount) }))
        (ok true)
    )
)

(define-public (revoke-whitelist (user principal))
    (let
        (
            (member (unwrap! (map-get? whitelist-members user) err-not-whitelisted))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set whitelist-members user (merge member { is-active: false }))
        (ok true)
    )
)

(define-public (upgrade-tier (user principal) (new-tier uint))
    (let
        (
            (member (unwrap! (map-get? whitelist-members user) err-not-whitelisted))
            (new-tier-info (unwrap! (map-get? tier-config new-tier) err-invalid-tier))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> new-tier (get tier member)) err-invalid-tier)
        
        (map-set whitelist-members user 
            (merge member { tier: new-tier, quota-limit: (get quota-limit new-tier-info) })
        )
        (ok true)
    )
)

;; Read-only Functions
(define-read-only (get-member-info (user principal))
    (map-get? whitelist-members user)
)

(define-read-only (get-tier-info (tier uint))
    (map-get? tier-config tier)
)

(define-read-only (get-application-info (application-id uint))
    (map-get? applications application-id)
)

(define-read-only (get-user-applications (user principal))
    (map-get? user-applications user)
)

(define-read-only (is-whitelisted (user principal))
    (match (map-get? whitelist-members user)
        member (ok (get is-active member))
        (ok false)
    )
)

(define-read-only (get-quota-remaining (user principal))
    (match (map-get? whitelist-members user)
        member (ok (- (get quota-limit member) (get quota-used member)))
        (err err-not-whitelisted)
    )
)

(define-read-only (get-tier-members (tier uint))
    (map-get? tier-members tier)
)

(define-read-only (get-total-whitelisted)
    (ok (var-get total-whitelisted))
)
