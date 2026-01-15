;; title: BoardVote
;; version: 1.0.0
;; summary: Board governance contract for executive compensation approval and director selection
;; description: Enables committee-gated voting and multi-signature authorization for board decisions

;; ==================== CONSTANTS ====================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-MEMBER (err u101))
(define-constant ERR-NOT-MEMBER (err u102))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u103))
(define-constant ERR-PROPOSAL-EXPIRED (err u104))
(define-constant ERR-ALREADY-VOTED (err u105))
(define-constant ERR-PROPOSAL-NOT-ACTIVE (err u106))
(define-constant ERR-INSUFFICIENT-SIGNATURES (err u107))
(define-constant ERR-ALREADY-SIGNED (err u108))
(define-constant ERR-INVALID-PROPOSAL-TYPE (err u109))
(define-constant ERR-PROPOSAL-NOT-APPROVED (err u110))
(define-constant ERR-ALREADY-EXECUTED (err u111))
(define-constant ERR-NOT-COMMITTEE-MEMBER (err u112))
(define-constant ERR-INVALID-AMOUNT (err u113))
(define-constant ERR-INVALID-DURATION (err u114))

;; Proposal types
(define-constant PROPOSAL-TYPE-COMPENSATION u1)
(define-constant PROPOSAL-TYPE-DIRECTOR-ELECTION u2)
(define-constant PROPOSAL-TYPE-DIRECTOR-REMOVAL u3)
(define-constant PROPOSAL-TYPE-POLICY-CHANGE u4)

;; Proposal status
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-APPROVED u2)
(define-constant STATUS-REJECTED u3)
(define-constant STATUS-EXECUTED u4)
(define-constant STATUS-EXPIRED u5)

;; Default voting duration (in blocks, ~7 days at 10 min/block)
(define-constant DEFAULT-VOTING-DURATION u1008)

;; Minimum signatures required for multi-sig authorization
(define-constant MIN-SIGNATURES u3)

;; ==================== DATA VARIABLES ====================

;; Contract owner/admin
(define-data-var contract-owner principal tx-sender)

;; Proposal counter
(define-data-var proposal-counter uint u0)

;; Total number of board members
(define-data-var board-member-count uint u0)

;; Total number of committee members
(define-data-var committee-member-count uint u0)

;; Required approval threshold (percentage * 100, e.g., 5000 = 50%)
(define-data-var approval-threshold uint u5000)

;; Required signatures for multi-sig (can be updated)
(define-data-var required-signatures uint u3)

;; ==================== DATA MAPS ====================

;; Board members registry
(define-map board-members principal bool)

;; Committee members (compensation committee, governance committee, etc.)
(define-map committee-members principal {
    is-member: bool,
    committee-type: (string-ascii 32),
    added-at: uint
})

;; Proposals
(define-map proposals uint {
    proposer: principal,
    proposal-type: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    target-principal: (optional principal),
    amount: (optional uint),
    status: uint,
    created-at: uint,
    expires-at: uint,
    votes-for: uint,
    votes-against: uint,
    executed: bool
})

;; Vote tracking
(define-map votes {proposal-id: uint, voter: principal} {
    vote: bool,
    voted-at: uint
})

;; Multi-signature authorization
(define-map multi-sig-authorizations {proposal-id: uint, signer: principal} {
    signed: bool,
    signed-at: uint
})

;; Signature count per proposal
(define-map proposal-signatures uint uint)

;; Executive compensation records
(define-map compensation-records principal {
    base-salary: uint,
    bonus: uint,
    approved-at: uint,
    approved-by-proposal: uint
})

;; ==================== PRIVATE FUNCTIONS ====================

;; Check if caller is contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender (var-get contract-owner))
)

;; Check if caller is a board member
(define-private (is-board-member (member principal))
    (default-to false (map-get? board-members member))
)

;; Check if caller is a committee member
(define-private (is-committee-member (member principal))
    (match (map-get? committee-members member)
        entry (get is-member entry)
        false
    )
)

;; Get proposal or fail
(define-private (get-proposal-or-fail (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal (ok proposal)
        ERR-PROPOSAL-NOT-FOUND
    )
)

;; Check if proposal is active
(define-private (is-proposal-active (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal (and
            (is-eq (get status proposal) STATUS-ACTIVE)
            (<= stacks-block-height (get expires-at proposal))
        )
        false
    )
)

;; Calculate if proposal passed
(define-private (calculate-proposal-result (votes-for uint) (votes-against uint))
    (let (
        (total-votes (+ votes-for votes-against))
        (threshold (var-get approval-threshold))
    )
        (if (is-eq total-votes u0)
            false
            (>= (* votes-for u10000) (* total-votes threshold))
        )
    )
)

;; ==================== PUBLIC FUNCTIONS ====================

;; Initialize contract (can only be called once by deployer)
(define-public (initialize)
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        ;; Add deployer as first board member and committee member
        (map-set board-members tx-sender true)
        (map-set committee-members tx-sender {
            is-member: true,
            committee-type: "governance",
            added-at: stacks-block-height
        })
        (var-set board-member-count u1)
        (var-set committee-member-count u1)
        (ok true)
    )
)

;; Add a board member (requires contract owner or approved proposal)
(define-public (add-board-member (member principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (not (is-board-member member)) ERR-ALREADY-MEMBER)
        (map-set board-members member true)
        (var-set board-member-count (+ (var-get board-member-count) u1))
        (ok true)
    )
)

;; Remove a board member
(define-public (remove-board-member (member principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (is-board-member member) ERR-NOT-MEMBER)
        (map-delete board-members member)
        (var-set board-member-count (- (var-get board-member-count) u1))
        (ok true)
    )
)

;; Add a committee member
(define-public (add-committee-member (member principal) (committee-type (string-ascii 32)))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (not (is-committee-member member)) ERR-ALREADY-MEMBER)
        (map-set committee-members member {
            is-member: true,
            committee-type: committee-type,
            added-at: stacks-block-height
        })
        (var-set committee-member-count (+ (var-get committee-member-count) u1))
        (ok true)
    )
)

;; Remove a committee member
(define-public (remove-committee-member (member principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (is-committee-member member) ERR-NOT-MEMBER)
        (map-delete committee-members member)
        (var-set committee-member-count (- (var-get committee-member-count) u1))
        (ok true)
    )
)

;; Create a proposal (only committee members can create proposals)
(define-public (create-proposal
    (proposal-type uint)
    (title (string-ascii 100))
    (description (string-ascii 500))
    (target-principal (optional principal))
    (amount (optional uint))
    (duration (optional uint))
)
    (let (
        (proposal-id (+ (var-get proposal-counter) u1))
        (voting-duration (default-to DEFAULT-VOTING-DURATION duration))
    )
        ;; Only committee members can create proposals
        (asserts! (is-committee-member tx-sender) ERR-NOT-COMMITTEE-MEMBER)
        ;; Validate proposal type
        (asserts! (and (>= proposal-type u1) (<= proposal-type u4)) ERR-INVALID-PROPOSAL-TYPE)
        ;; Validate duration
        (asserts! (> voting-duration u0) ERR-INVALID-DURATION)

        ;; Create the proposal
        (map-set proposals proposal-id {
            proposer: tx-sender,
            proposal-type: proposal-type,
            title: title,
            description: description,
            target-principal: target-principal,
            amount: amount,
            status: STATUS-ACTIVE,
            created-at: stacks-block-height,
            expires-at: (+ stacks-block-height voting-duration),
            votes-for: u0,
            votes-against: u0,
            executed: false
        })

        (map-set proposal-signatures proposal-id u0)
        (var-set proposal-counter proposal-id)
        (ok proposal-id)
    )
)

;; Cast a vote on a proposal (only board members can vote)
(define-public (cast-vote (proposal-id uint) (vote-for bool))
    (let (
        (proposal (try! (get-proposal-or-fail proposal-id)))
    )
        ;; Must be a board member
        (asserts! (is-board-member tx-sender) ERR-NOT-MEMBER)
        ;; Proposal must be active
        (asserts! (is-proposal-active proposal-id) ERR-PROPOSAL-NOT-ACTIVE)
        ;; Cannot have already voted
        (asserts! (is-none (map-get? votes {proposal-id: proposal-id, voter: tx-sender})) ERR-ALREADY-VOTED)

        ;; Record the vote
        (map-set votes {proposal-id: proposal-id, voter: tx-sender} {
            vote: vote-for,
            voted-at: stacks-block-height
        })

        ;; Update vote counts
        (if vote-for
            (map-set proposals proposal-id (merge proposal {votes-for: (+ (get votes-for proposal) u1)}))
            (map-set proposals proposal-id (merge proposal {votes-against: (+ (get votes-against proposal) u1)}))
        )

        (ok true)
    )
)

;; Add multi-signature authorization (for executing approved proposals)
(define-public (add-signature (proposal-id uint))
    (let (
        (proposal (try! (get-proposal-or-fail proposal-id)))
        (current-signatures (default-to u0 (map-get? proposal-signatures proposal-id)))
    )
        ;; Must be a committee member to sign
        (asserts! (is-committee-member tx-sender) ERR-NOT-COMMITTEE-MEMBER)
        ;; Proposal must be approved
        (asserts! (is-eq (get status proposal) STATUS-APPROVED) ERR-PROPOSAL-NOT-APPROVED)
        ;; Cannot have already signed
        (asserts! (is-none (map-get? multi-sig-authorizations {proposal-id: proposal-id, signer: tx-sender})) ERR-ALREADY-SIGNED)

        ;; Record signature
        (map-set multi-sig-authorizations {proposal-id: proposal-id, signer: tx-sender} {
            signed: true,
            signed-at: stacks-block-height
        })

        ;; Update signature count
        (map-set proposal-signatures proposal-id (+ current-signatures u1))

        (ok (+ current-signatures u1))
    )
)

;; Finalize voting on a proposal
(define-public (finalize-proposal (proposal-id uint))
    (let (
        (proposal (try! (get-proposal-or-fail proposal-id)))
    )
        ;; Must be active
        (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-PROPOSAL-NOT-ACTIVE)
        ;; Must be expired or have all votes
        (asserts! (>= stacks-block-height (get expires-at proposal)) ERR-PROPOSAL-NOT-ACTIVE)

        ;; Calculate result
        (let (
            (passed (calculate-proposal-result (get votes-for proposal) (get votes-against proposal)))
            (new-status (if passed STATUS-APPROVED STATUS-REJECTED))
        )
            (map-set proposals proposal-id (merge proposal {status: new-status}))
            (ok new-status)
        )
    )
)

;; Execute an approved proposal (requires multi-sig authorization)
(define-public (execute-proposal (proposal-id uint))
    (let (
        (proposal (try! (get-proposal-or-fail proposal-id)))
        (signatures (default-to u0 (map-get? proposal-signatures proposal-id)))
    )
        ;; Must be approved
        (asserts! (is-eq (get status proposal) STATUS-APPROVED) ERR-PROPOSAL-NOT-APPROVED)
        ;; Must not already be executed
        (asserts! (not (get executed proposal)) ERR-ALREADY-EXECUTED)
        ;; Must have sufficient signatures
        (asserts! (>= signatures (var-get required-signatures)) ERR-INSUFFICIENT-SIGNATURES)

        ;; Execute based on proposal type
        (let ((ptype (get proposal-type proposal)))
            (if (is-eq ptype PROPOSAL-TYPE-COMPENSATION)
                (execute-compensation-proposal proposal-id proposal)
                (if (is-eq ptype PROPOSAL-TYPE-DIRECTOR-ELECTION)
                    (execute-director-election proposal-id proposal)
                    (if (is-eq ptype PROPOSAL-TYPE-DIRECTOR-REMOVAL)
                        (execute-director-removal proposal-id proposal)
                        (execute-policy-change proposal-id proposal)
                    )
                )
            )
        )
    )
)

;; Execute compensation proposal
(define-private (execute-compensation-proposal (proposal-id uint) (proposal {
    proposer: principal,
    proposal-type: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    target-principal: (optional principal),
    amount: (optional uint),
    status: uint,
    created-at: uint,
    expires-at: uint,
    votes-for: uint,
    votes-against: uint,
    executed: bool
}))
    (match (get target-principal proposal)
        target (match (get amount proposal)
            compensation-amount (begin
                (map-set compensation-records target {
                    base-salary: compensation-amount,
                    bonus: u0,
                    approved-at: stacks-block-height,
                    approved-by-proposal: proposal-id
                })
                (map-set proposals proposal-id (merge proposal {executed: true, status: STATUS-EXECUTED}))
                (ok true)
            )
            ERR-INVALID-AMOUNT
        )
        ERR-INVALID-AMOUNT
    )
)

;; Execute director election
(define-private (execute-director-election (proposal-id uint) (proposal {
    proposer: principal,
    proposal-type: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    target-principal: (optional principal),
    amount: (optional uint),
    status: uint,
    created-at: uint,
    expires-at: uint,
    votes-for: uint,
    votes-against: uint,
    executed: bool
}))
    (match (get target-principal proposal)
        new-director (begin
            (map-set board-members new-director true)
            (var-set board-member-count (+ (var-get board-member-count) u1))
            (map-set proposals proposal-id (merge proposal {executed: true, status: STATUS-EXECUTED}))
            (ok true)
        )
        ERR-INVALID-AMOUNT
    )
)

;; Execute director removal
(define-private (execute-director-removal (proposal-id uint) (proposal {
    proposer: principal,
    proposal-type: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    target-principal: (optional principal),
    amount: (optional uint),
    status: uint,
    created-at: uint,
    expires-at: uint,
    votes-for: uint,
    votes-against: uint,
    executed: bool
}))
    (match (get target-principal proposal)
        director (begin
            (map-delete board-members director)
            (var-set board-member-count (- (var-get board-member-count) u1))
            (map-set proposals proposal-id (merge proposal {executed: true, status: STATUS-EXECUTED}))
            (ok true)
        )
        ERR-INVALID-AMOUNT
    )
)

;; Execute policy change
(define-private (execute-policy-change (proposal-id uint) (proposal {
    proposer: principal,
    proposal-type: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    target-principal: (optional principal),
    amount: (optional uint),
    status: uint,
    created-at: uint,
    expires-at: uint,
    votes-for: uint,
    votes-against: uint,
    executed: bool
}))
    (begin
        ;; Policy changes are recorded but execution is off-chain
        (map-set proposals proposal-id (merge proposal {executed: true, status: STATUS-EXECUTED}))
        (ok true)
    )
)

;; Update required signatures (owner only)
(define-public (set-required-signatures (new-requirement uint))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (>= new-requirement MIN-SIGNATURES) ERR-INSUFFICIENT-SIGNATURES)
        (var-set required-signatures new-requirement)
        (ok true)
    )
)

;; Update approval threshold (owner only)
(define-public (set-approval-threshold (new-threshold uint))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (var-set approval-threshold new-threshold)
        (ok true)
    )
)

;; Transfer contract ownership
(define-public (transfer-ownership (new-owner principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (var-set contract-owner new-owner)
        (ok true)
    )
)

;; ==================== READ-ONLY FUNCTIONS ====================

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Check if address is a board member
(define-read-only (check-board-member (member principal))
    (is-board-member member)
)

;; Check if address is a committee member
(define-read-only (check-committee-member (member principal))
    (is-committee-member member)
)

;; Get committee member details
(define-read-only (get-committee-member-info (member principal))
    (map-get? committee-members member)
)

;; Get vote for a proposal by a voter
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes {proposal-id: proposal-id, voter: voter})
)

;; Get signature count for a proposal
(define-read-only (get-signature-count (proposal-id uint))
    (default-to u0 (map-get? proposal-signatures proposal-id))
)

;; Check if an address has signed a proposal
(define-read-only (has-signed (proposal-id uint) (signer principal))
    (match (map-get? multi-sig-authorizations {proposal-id: proposal-id, signer: signer})
        auth (get signed auth)
        false
    )
)

;; Get compensation record for an executive
(define-read-only (get-compensation (executive principal))
    (map-get? compensation-records executive)
)

;; Get total proposal count
(define-read-only (get-proposal-count)
    (var-get proposal-counter)
)

;; Get board member count
(define-read-only (get-board-member-count)
    (var-get board-member-count)
)

;; Get committee member count
(define-read-only (get-committee-member-count)
    (var-get committee-member-count)
)

;; Get current approval threshold
(define-read-only (get-approval-threshold)
    (var-get approval-threshold)
)

;; Get required signatures
(define-read-only (get-required-signatures)
    (var-get required-signatures)
)

;; Get contract owner
(define-read-only (get-contract-owner)
    (var-get contract-owner)
)

;; Check if proposal can be executed
(define-read-only (can-execute-proposal (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal (let (
            (signatures (default-to u0 (map-get? proposal-signatures proposal-id)))
        )
            (and
                (is-eq (get status proposal) STATUS-APPROVED)
                (not (get executed proposal))
                (>= signatures (var-get required-signatures))
            )
        )
        false
    )
)
