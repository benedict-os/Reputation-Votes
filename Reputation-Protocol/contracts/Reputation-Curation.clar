;; Decentralized Content Curation Protocol
;; Community-driven content discovery platform with reputation-based voting, curator assignments, and automated reward distribution for quality content submission and curation

(define-constant contract-owner tx-sender)

(define-constant ERR-UNAUTHORIZED-ACCESS (err u401))
(define-constant ERR-INSUFFICIENT-FUNDS (err u402))
(define-constant ERR-INVALID-CURATOR (err u403))
(define-constant ERR-CONTENT-NOT-FOUND (err u404))
(define-constant ERR-DUPLICATE-VOTE (err u409))
(define-constant ERR-CONTENT-ALREADY-EXISTS (err u410))
(define-constant ERR-VOTING-CLOSED (err u411))
(define-constant ERR-INACTIVE-CONTENT (err u412))
(define-constant ERR-INVALID-PARAMETER (err u413))
(define-constant ERR-EMPTY-STRING-VALUE (err u414))
(define-constant ERR-INVALID-CATEGORY (err u415))
(define-constant ERR-INVALID-INPUT-VALUE (err u400))

(define-constant voting-period-blocks u144)
(define-constant minimum-curator-reputation-threshold u10)
(define-constant content-submission-fee-microstx u1000000)
(define-constant curator-reward-share-percent u20)
(define-constant author-reward-share-percent u60)
(define-constant voter-reward-pool-percent u20)
(define-constant maximum-category-weight-value u1000)
(define-constant maximum-reputation-score u10000)

(define-constant content-status-pending u0)
(define-constant content-status-approved u1)
(define-constant content-status-rejected u2)
(define-constant content-status-flagged u3)

(define-data-var next-content-identifier uint u0)
(define-data-var accumulated-rewards-pool uint u0)
(define-data-var platform-fee-rate-percent uint u5)

(define-data-var approved-category-list (list 20 (string-ascii 50)) 
    (list "technology" "science" "art" "entertainment" "news" "education" "health" "sports" "business" "politics"))

(define-map submitted-content-registry 
    uint 
    {
        content-author: principal,
        content-title: (string-ascii 100),
        content-description: (string-ascii 500),
        ipfs-content-hash: (string-ascii 64),
        content-category: (string-ascii 50),
        submission-block-height: uint,
        voting-deadline-block: uint,
        curation-status: uint,
        positive-vote-count: uint,
        negative-vote-count: uint,
        distributed-rewards-total: uint,
        assigned-curator: (optional principal)
    }
)

(define-map user-reputation-scores principal uint)

(define-map content-vote-records {content-identifier: uint, voting-user: principal} {is-upvote: bool, vote-weight-value: uint, vote-timestamp: uint})

(define-map curator-content-assignments principal (list 50 uint))

(define-map category-scoring-weights (string-ascii 50) uint)

(define-map user-reward-balances principal uint)

(define-map content-metadata-tags uint (list 10 (string-ascii 20)))

(define-map user-curation-preferences principal {preferred-categories: (list 10 (string-ascii 50)), minimum-reputation-filter: uint})

(map-set category-scoring-weights "technology" u100)
(map-set category-scoring-weights "science" u100)
(map-set category-scoring-weights "art" u80)
(map-set category-scoring-weights "entertainment" u60)
(map-set category-scoring-weights "news" u90)
(map-set category-scoring-weights "education" u100)
(map-set category-scoring-weights "health" u95)
(map-set category-scoring-weights "sports" u70)
(map-set category-scoring-weights "business" u85)
(map-set category-scoring-weights "politics" u75)

(define-private (validate-non-empty-string (input-string (string-ascii 500)))
    (> (len input-string) u0)
)

(define-private (validate-title-format (title-string (string-ascii 100)))
    (and 
        (> (len title-string) u0)
        (<= (len title-string) u100)
    )
)

(define-private (validate-description-format (description-string (string-ascii 500)))
    (and 
        (> (len description-string) u0)
        (<= (len description-string) u500)
    )
)

(define-private (validate-ipfs-hash-format (hash-string (string-ascii 64)))
    (and 
        (> (len hash-string) u40)
        (<= (len hash-string) u64)
    )
)

(define-private (validate-category-exists (category-name (string-ascii 50)))
    (is-some (index-of (var-get approved-category-list) category-name))
)

(define-private (check-tag-invalid (tag-string (string-ascii 20)))
    (or 
        (is-eq (len tag-string) u0)
        (> (len tag-string) u20)
    )
)

(define-private (validate-tag-list (tag-collection (list 10 (string-ascii 20))))
    (and 
        (<= (len tag-collection) u10)
        (is-eq (len (filter check-tag-invalid tag-collection)) u0)
    )
)

(define-private (validate-amount-range (amount-value uint))
    (and 
        (> amount-value u0)
        (<= amount-value u1000000000000)
    )
)

(define-private (validate-weight-bounds (weight-value uint))
    (<= weight-value maximum-category-weight-value)
)

(define-private (validate-reputation-bounds (reputation-value uint))
    (<= reputation-value maximum-reputation-score)
)

(define-private (validate-content-exists (content-identifier uint))
    (and 
        (> content-identifier u0)
        (<= content-identifier (var-get next-content-identifier))
        (is-some (map-get? submitted-content-registry content-identifier))
    )
)

(define-private (check-category-invalid (category-name (string-ascii 50)))
    (not (validate-category-exists category-name))
)

(define-private (validate-category-list (category-collection (list 10 (string-ascii 50))))
    (and 
        (<= (len category-collection) u10)
        (is-eq (len (filter check-category-invalid category-collection)) u0)
    )
)

(define-private (get-blockchain-height) 
    stacks-block-height
)

(define-private (compute-vote-weight-by-reputation (voter-principal principal))
    (let ((user-reputation-value (default-to u1 (map-get? user-reputation-scores voter-principal))))
        (if (>= user-reputation-value u100)
            u10
            (if (>= user-reputation-value u50)
                u5
                (if (>= user-reputation-value u20)
                    u3
                    u1
                )
            )
        )
    )
)

(define-private (retrieve-user-reputation (user-principal principal))
    (default-to u0 (map-get? user-reputation-scores user-principal))
)

(define-private (adjust-user-reputation (user-principal principal) (reputation-delta int))
    (let ((current-reputation-score (retrieve-user-reputation user-principal)))
        (if (< reputation-delta 0)
            (if (>= current-reputation-score (to-uint (- reputation-delta)))
                (map-set user-reputation-scores user-principal (- current-reputation-score (to-uint (- reputation-delta))))
                (map-set user-reputation-scores user-principal u0)
            )
            (let ((updated-reputation-score (+ current-reputation-score (to-uint reputation-delta))))
                (map-set user-reputation-scores user-principal (if (> updated-reputation-score maximum-reputation-score) maximum-reputation-score updated-reputation-score))
            )
        )
    )
)

(define-private (check-curator-authorization (user-principal principal))
    (>= (retrieve-user-reputation user-principal) minimum-curator-reputation-threshold)
)

(define-private (compute-weighted-content-score (content-identifier uint))
    (match (map-get? submitted-content-registry content-identifier)
        content-record 
        (let ((category-weight-multiplier (default-to u50 (map-get? category-scoring-weights (get content-category content-record))))
              (upvote-total (get positive-vote-count content-record))
              (downvote-total (get negative-vote-count content-record))
              (net-vote-difference (if (> upvote-total downvote-total) (- upvote-total downvote-total) u0)))
            (* net-vote-difference category-weight-multiplier)
        )
        u0
    )
)

(define-private (increment-user-balance (user-principal principal) (reward-amount uint))
    (let ((existing-balance (default-to u0 (map-get? user-reward-balances user-principal))))
        (map-set user-reward-balances user-principal (+ existing-balance reward-amount))
        true
    )
)

(define-private (process-reward-distribution (content-identifier uint))
    (match (map-get? submitted-content-registry content-identifier)
        content-record
        (let ((weighted-score (compute-weighted-content-score content-identifier))
              (base-reward-calculation (* weighted-score u1000)))
            (map-set submitted-content-registry content-identifier (merge content-record {distributed-rewards-total: base-reward-calculation}))
            (let ((author-payment (/ (* base-reward-calculation author-reward-share-percent) u100))
                  (curator-payment (/ (* base-reward-calculation curator-reward-share-percent) u100))
                  (voter-pool-allocation (/ (* base-reward-calculation voter-reward-pool-percent) u100)))
                (increment-user-balance (get content-author content-record) author-payment)
                (match (get assigned-curator content-record)
                    curator-principal (increment-user-balance curator-principal curator-payment)
                    true
                )
                (adjust-user-reputation (get content-author content-record) 10)
                (match (get assigned-curator content-record)
                    curator-principal (adjust-user-reputation curator-principal 5)
                    true
                )
                true
            )
        )
        false
    )
)

(define-public (submit-content 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (content-hash (string-ascii 64))
    (category (string-ascii 50))
    (tags (list 10 (string-ascii 20))))
    (begin
        (asserts! (validate-title-format title) ERR-EMPTY-STRING-VALUE)
        (asserts! (validate-description-format description) ERR-EMPTY-STRING-VALUE)
        (asserts! (validate-ipfs-hash-format content-hash) ERR-INVALID-PARAMETER)
        (asserts! (validate-category-exists category) ERR-INVALID-CATEGORY)
        (asserts! (validate-tag-list tags) ERR-INVALID-PARAMETER)
        (let ((new-content-identifier (+ (var-get next-content-identifier) u1))
              (current-block-height (get-blockchain-height)))
            (try! (stx-transfer? content-submission-fee-microstx tx-sender (as-contract tx-sender)))
            (map-set submitted-content-registry new-content-identifier {
                content-author: tx-sender,
                content-title: title,
                content-description: description,
                ipfs-content-hash: content-hash,
                content-category: category,
                submission-block-height: current-block-height,
                voting-deadline-block: (+ current-block-height voting-period-blocks),
                curation-status: content-status-pending,
                positive-vote-count: u0,
                negative-vote-count: u0,
                distributed-rewards-total: u0,
                assigned-curator: none
            })
            (map-set content-metadata-tags new-content-identifier tags)
            (var-set next-content-identifier new-content-identifier)
            (var-set accumulated-rewards-pool (+ (var-get accumulated-rewards-pool) content-submission-fee-microstx))
            (adjust-user-reputation tx-sender 1)
            (ok new-content-identifier)
        )
    )
)

(define-public (assign-curator (content-identifier uint) (curator-principal principal))
    (begin
        (asserts! (validate-content-exists content-identifier) ERR-CONTENT-NOT-FOUND)
        (let ((content-record (unwrap! (map-get? submitted-content-registry content-identifier) ERR-CONTENT-NOT-FOUND))
              (existing-assignments (default-to (list) (map-get? curator-content-assignments curator-principal))))
            (asserts! (or (is-eq tx-sender contract-owner) (check-curator-authorization tx-sender)) ERR-UNAUTHORIZED-ACCESS)
            (asserts! (check-curator-authorization curator-principal) ERR-INVALID-CURATOR)
            (asserts! (is-eq (get curation-status content-record) content-status-pending) ERR-INACTIVE-CONTENT)
            (map-set submitted-content-registry content-identifier (merge content-record {assigned-curator: (some curator-principal)}))
            (map-set curator-content-assignments curator-principal (unwrap-panic (as-max-len? (append existing-assignments content-identifier) u50)))
            (ok true)
        )
    )
)

(define-public (vote-on-content (content-identifier uint) (is-positive-vote bool))
    (begin
        (asserts! (validate-content-exists content-identifier) ERR-CONTENT-NOT-FOUND)
        (let ((content-record (unwrap! (map-get? submitted-content-registry content-identifier) ERR-CONTENT-NOT-FOUND))
              (calculated-vote-weight (compute-vote-weight-by-reputation tx-sender))
              (current-block-height (get-blockchain-height)))
            (asserts! (is-eq (get curation-status content-record) content-status-pending) ERR-INACTIVE-CONTENT)
            (asserts! (< current-block-height (get voting-deadline-block content-record)) ERR-VOTING-CLOSED)
            (asserts! (is-none (map-get? content-vote-records {content-identifier: content-identifier, voting-user: tx-sender})) ERR-DUPLICATE-VOTE)
            (map-set content-vote-records {content-identifier: content-identifier, voting-user: tx-sender} {
                is-upvote: is-positive-vote,
                vote-weight-value: calculated-vote-weight,
                vote-timestamp: current-block-height
            })
            (if is-positive-vote
                (map-set submitted-content-registry content-identifier (merge content-record {positive-vote-count: (+ (get positive-vote-count content-record) calculated-vote-weight)}))
                (map-set submitted-content-registry content-identifier (merge content-record {negative-vote-count: (+ (get negative-vote-count content-record) calculated-vote-weight)}))
            )
            (adjust-user-reputation tx-sender 1)
            (ok true)
        )
    )
)

(define-public (finalize-content (content-identifier uint))
    (begin
        (asserts! (validate-content-exists content-identifier) ERR-CONTENT-NOT-FOUND)
        (let ((content-record (unwrap! (map-get? submitted-content-registry content-identifier) ERR-CONTENT-NOT-FOUND))
              (current-block-height (get-blockchain-height)))
            (asserts! (>= current-block-height (get voting-deadline-block content-record)) ERR-VOTING-CLOSED)
            (asserts! (is-eq (get curation-status content-record) content-status-pending) ERR-INACTIVE-CONTENT)
            (let ((upvote-total (get positive-vote-count content-record))
                  (downvote-total (get negative-vote-count content-record))
                  (final-status (if (> upvote-total downvote-total) content-status-approved content-status-rejected)))
                (map-set submitted-content-registry content-identifier (merge content-record {curation-status: final-status}))
                (if (is-eq final-status content-status-approved)
                    (process-reward-distribution content-identifier)
                    true
                )
                (ok true)
            )
        )
    )
)

(define-public (flag-content (content-identifier uint) (flag-reason (string-ascii 200)))
    (begin
        (asserts! (validate-content-exists content-identifier) ERR-CONTENT-NOT-FOUND)
        (asserts! (validate-non-empty-string flag-reason) ERR-EMPTY-STRING-VALUE)
        (let ((content-record (unwrap! (map-get? submitted-content-registry content-identifier) ERR-CONTENT-NOT-FOUND)))
            (asserts! (or (is-eq tx-sender contract-owner) (check-curator-authorization tx-sender)) ERR-UNAUTHORIZED-ACCESS)
            (map-set submitted-content-registry content-identifier (merge content-record {curation-status: content-status-flagged}))
            (adjust-user-reputation (get content-author content-record) -5)
            (ok true)
        )
    )
)

(define-public (set-user-preferences 
    (preferred-categories (list 10 (string-ascii 50)))
    (minimum-reputation uint))
    (begin
        (asserts! (validate-category-list preferred-categories) ERR-INVALID-CATEGORY)
        (asserts! (validate-reputation-bounds minimum-reputation) ERR-INVALID-INPUT-VALUE)
        (map-set user-curation-preferences tx-sender {
            preferred-categories: preferred-categories,
            minimum-reputation-filter: minimum-reputation
        })
        (ok true)
    )
)

(define-public (withdraw-balance (withdrawal-amount uint))
    (begin
        (asserts! (validate-amount-range withdrawal-amount) ERR-INVALID-INPUT-VALUE)
        (let ((current-user-balance (default-to u0 (map-get? user-reward-balances tx-sender))))
            (asserts! (>= current-user-balance withdrawal-amount) ERR-INSUFFICIENT-FUNDS)
            (map-set user-reward-balances tx-sender (- current-user-balance withdrawal-amount))
            (as-contract (stx-transfer? withdrawal-amount tx-sender tx-sender))
        )
    )
)

(define-public (update-category-weight (category-name (string-ascii 50)) (new-weight uint))
    (begin
        (asserts! (validate-category-exists category-name) ERR-INVALID-CATEGORY)
        (asserts! (validate-weight-bounds new-weight) ERR-INVALID-INPUT-VALUE)
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (map-set category-scoring-weights category-name new-weight)
        (ok true)
    )
)

(define-public (update-platform-fee (new-fee-percentage uint))
    (begin
        (asserts! (<= new-fee-percentage u50) ERR-INVALID-INPUT-VALUE)
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (var-set platform-fee-rate-percent new-fee-percentage)
        (ok true)
    )
)

(define-public (add-approved-category (new-category (string-ascii 50)))
    (begin
        (asserts! (> (len new-category) u0) ERR-EMPTY-STRING-VALUE)
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (let ((current-category-list (var-get approved-category-list)))
            (asserts! (is-none (index-of current-category-list new-category)) ERR-CONTENT-ALREADY-EXISTS)
            (var-set approved-category-list (unwrap-panic (as-max-len? (append current-category-list new-category) u20)))
            (map-set category-scoring-weights new-category u50)
            (ok true)
        )
    )
)

(define-read-only (get-content (content-identifier uint))
    (map-get? submitted-content-registry content-identifier)
)

(define-read-only (get-reputation (user-principal principal))
    (retrieve-user-reputation user-principal)
)

(define-read-only (get-balance (user-principal principal))
    (default-to u0 (map-get? user-reward-balances user-principal))
)

(define-read-only (get-vote (content-identifier uint) (voter-principal principal))
    (map-get? content-vote-records {content-identifier: content-identifier, voting-user: voter-principal})
)

(define-read-only (get-content-tags (content-identifier uint))
    (default-to (list) (map-get? content-metadata-tags content-identifier))
)

(define-read-only (get-category-weight (category-name (string-ascii 50)))
    (default-to u50 (map-get? category-scoring-weights category-name))
)

(define-read-only (get-user-preferences (user-principal principal))
    (map-get? user-curation-preferences user-principal)
)

(define-read-only (get-curator-assignments (curator-principal principal))
    (default-to (list) (map-get? curator-content-assignments curator-principal))
)

(define-read-only (get-content-score (content-identifier uint))
    (compute-weighted-content-score content-identifier)
)

(define-read-only (get-current-content-id)
    (var-get next-content-identifier)
)

(define-read-only (get-rewards-pool)
    (var-get accumulated-rewards-pool)
)

(define-read-only (get-approved-categories)
    (var-get approved-category-list)
)

(define-read-only (can-user-vote (content-identifier uint) (user-principal principal))
    (let ((content-record (map-get? submitted-content-registry content-identifier))
          (user-reputation-value (retrieve-user-reputation user-principal))
          (current-block-height (get-blockchain-height)))
        (match content-record
            content-data
            (and 
                (>= user-reputation-value u1)
                (is-eq (get curation-status content-data) content-status-pending)
                (< current-block-height (get voting-deadline-block content-data))
                (is-none (map-get? content-vote-records {content-identifier: content-identifier, voting-user: user-principal}))
            )
            false
        )
    )
)

(define-read-only (is-content-status (content-identifier uint) (status-value uint))
    (match (map-get? submitted-content-registry content-identifier)
        content-record (is-eq (get curation-status content-record) status-value)
        false
    )
)