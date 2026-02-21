;; title: construction_worker_safety_certification
;; version: 1.0.0
;; summary: Smart contract for Construction Worker Safety Certification

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-ALREADY-EXISTS u409)
(define-constant ERR-EXPIRED u410)
(define-constant ERR-INVALID-DATA u422)

(define-map workers { worker-id: principal } { name: (string-ascii 100), email: (string-ascii 100), certified: bool, certification-date: uint, expiration-date: uint })

(define-map certifications { cert-id: uint } { worker: principal, cert-type: (string-ascii 50), issued-by: principal, issued-at: uint, expires-at: uint, status: (string-ascii 20) })

(define-map trainers { trainer-id: principal } { name: (string-ascii 100), authorized: bool, specialties: (string-ascii 200) })

(define-data-var next-cert-id uint u1)
(define-data-var contract-owner principal tx-sender)

(define-public (register-worker (worker-principal principal) (worker-name (string-ascii 100)) (worker-email (string-ascii 100)))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
    (asserts! (is-none (map-get? workers { worker-id: worker-principal })) (err ERR-ALREADY-EXISTS))
    (map-set workers { worker-id: worker-principal } { name: worker-name, email: worker-email, certified: false, certification-date: u0, expiration-date: u0 })
    (ok true)
  )
)

(define-public (issue-certification (worker-principal principal) (cert-type (string-ascii 50)) (valid-days uint))
  (let ((cert-id (var-get next-cert-id)) (expiration (+ burn-block-height (* valid-days u144))))
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
    (asserts! (is-some (map-get? workers { worker-id: worker-principal })) (err ERR-NOT-FOUND))
    (map-set certifications { cert-id: cert-id } { worker: worker-principal, cert-type: cert-type, issued-by: tx-sender, issued-at: burn-block-height, expires-at: expiration, status: "active" })
    (map-set workers { worker-id: worker-principal } { name: (unwrap-panic (get name (map-get? workers { worker-id: worker-principal }))), email: (unwrap-panic (get email (map-get? workers { worker-id: worker-principal }))), certified: true, certification-date: burn-block-height, expiration-date: expiration })
    (var-set next-cert-id (+ cert-id u1))
    (ok cert-id)
  )
)

(define-public (revoke-certification (cert-id uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
    (asserts! (is-some (map-get? certifications { cert-id: cert-id })) (err ERR-NOT-FOUND))
    (let ((cert (unwrap-panic (map-get? certifications { cert-id: cert-id }))))
      (map-set certifications { cert-id: cert-id } { worker: (get worker cert), cert-type: (get cert-type cert), issued-by: (get issued-by cert), issued-at: (get issued-at cert), expires-at: (get expires-at cert), status: "revoked" })
      (ok true)
    )
  )
)

(define-public (authorize-trainer (trainer-principal principal) (trainer-name (string-ascii 100)) (specialties (string-ascii 200)))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
    (map-set trainers { trainer-id: trainer-principal } { name: trainer-name, authorized: true, specialties: specialties })
    (ok true)
  )
)

(define-read-only (get-worker-certification (worker-principal principal))
  (let ((worker (map-get? workers { worker-id: worker-principal })))
    (if (is-some worker)
      (ok (unwrap-panic worker))
      (err ERR-NOT-FOUND)
    )
  )
)

(define-read-only (get-certification-status (cert-id uint))
  (let ((cert (map-get? certifications { cert-id: cert-id })))
    (if (is-some cert)
      (ok (unwrap-panic cert))
      (err ERR-NOT-FOUND)
    )
  )
)

(define-read-only (is-certification-valid (cert-id uint))
  (let ((cert (map-get? certifications { cert-id: cert-id })))
    (if (is-some cert)
      (let ((cert-data (unwrap-panic cert)))
        (and (is-eq (get status cert-data) "active") (> (get expires-at cert-data) burn-block-height))
      )
      false
    )
  )
)
