;; SPDX-FileCopyrightText: 2026 Julián Herrera
;; SPDX-License-Identifier: MIT

;;> SRFI 290 futures using SRFI 18 threads. Eager and lazy futures
;;> differ in when the worker becomes eligible to run. Both capture
;;> the parameter bindings at creation. Timed retrieval raises on expiry
;;> unless a timeout thunk is supplied.
;;>
;;> \codeblock{
;;> (import (scheme base) (srfi 290))
;;> (define job (make-lazy-future (lambda () (* 6 7))))
;;> (future-ready? job) ; => #f
;;> (touch job 0 (lambda () 'pending)) ; => pending or 42
;;> (await job) ; => 42
;;> }
(define-library (srfi 290)
  (export make-eager-future make-lazy-future touch async spawn await
          await-all future? future-ready? future-on-ready!)
  (import (scheme base)
          (only (scheme inexact) finite?)
          (only (srfi 18) make-thread thread-start!
                          make-mutex mutex-lock! mutex-unlock!
                          make-condition-variable condition-variable-broadcast!
                          time? time->seconds current-time))
  (begin
    (define-record-type <future>
      (new-future lock ready worker outcome pending)
      future?
      (lock future-lock)
      (ready future-ready-condition)
      (worker future-worker set-future-worker!)
      (outcome future-outcome set-future-outcome!)
      (pending future-pending set-future-pending!))

    (define (with-lock f thunk)
      (let ((lock (future-lock f)))
        (dynamic-wind (lambda () (mutex-lock! lock))
                      thunk
                      (lambda () (mutex-unlock! lock)))))

    ;; Only an unstarted worker is retained by the future.
    (define (ensure-started! f)
      (with-lock f
        (lambda ()
          (let ((worker (future-worker f)))
            (when worker
              (thread-start! worker)
              (set-future-worker! f #f))))))

    ;; A procedure represents every completed outcome, including #f,
    ;; zero values, and raised objects. Only a pending outcome is #f.
    (define (run thunk)
      (guard (reason (else (lambda () (raise reason))))
        (call-with-values thunk
          (lambda results (lambda () (apply values results))))))

    (define (notify f proc)
      (guard (reason (else #f)) (proc f) #t))

    ;; Claim registrations and wake waiters in one critical section.
    ;; Callbacks can retrieve this outcome before the worker terminates.
    (define (publish! f outcome)
      (let ((pending
             (with-lock f
               (lambda ()
                 (let ((entries (future-pending f)))
                   (set-future-outcome! f outcome)
                   (set-future-pending! f '())
                   (condition-variable-broadcast! (future-ready-condition f))
                   entries)))))
        (for-each (lambda (entry) (notify f (cdr entry))) pending)))

    ;;> Create the worker now to inherit the creator's parameter bindings.
    (define (make-lazy-future thunk)
      (unless (procedure? thunk) (error "expected a future thunk" thunk))
      (let ((f (new-future (make-mutex) (make-condition-variable) #f #f '())))
        (set-future-worker! f (make-thread (lambda () (publish! f (run thunk)))))
        f))

    ;;> Create a future and start its worker before returning.
    (define (make-eager-future thunk)
      (let ((f (make-lazy-future thunk)))
        (ensure-started! f)
        f))

    ;;> Alias of \code{make-eager-future}.
    (define spawn make-eager-future)

    ;;> Evaluate a body asynchronously and return an eager future.
    (define-syntax async
      (syntax-rules ()
        ((_ first rest ...) (make-eager-future (lambda () first rest ...)))))

    ;;> Test whether a future has completed (successfully or exceptionally)
    ;;> without waiting. An unstarted lazy future returns #f and is not started.
    (define (future-ready? f)
      (with-lock f (lambda () (procedure? (future-outcome f)))))

    ;; Remove only the matching registration, even for duplicate procedures.
    (define (withdraw! f key)
      (with-lock f
        (lambda ()
          (let loop ((entries (future-pending f)) (previous #f))
            (unless (null? entries)
              (cond ((not (eq? key (caar entries))) (loop (cdr entries) entries))
                    (previous (set-cdr! previous (cdr entries)))
                    (else (set-future-pending! f (cdr entries)))))))))

    ;;> Register without demanding f. A late notification runs immediately.
    (define (future-on-ready! f proc)
      (unless (and (future? f) (procedure? proc))
        (error "future-on-ready! expects a future and a procedure"))
      (let ((key (list 'registration)))
        (if (with-lock f
              (lambda ()
                (or (future-outcome f)
                    (begin
                      (set-future-pending! f
                        (cons (cons key proc) (future-pending f)))
                      #f))))
            (begin (notify f proc) (lambda () #f))
            (lambda () (withdraw! f key)))))

    (define (wait-timeout value)
      (cond ((eq? value #f) #f)
            ((time? value) value)
            ((and (real? value) (finite? value) (>= value 0))
             (inexact value))
            (else (error "invalid future timeout" value))))

    ;; SRFI 18 releases the mutex while waiting and returns with it
    ;; unlocked. Check the outcome again after every wakeup, including
    ;; expiration. Keep the same deadline across all wakeups.
    (define (wait-outcome f timeout)
      (define (now) (time->seconds (current-time)))
      (let ((lock (future-lock f))
            (deadline (cond ((not timeout) #f)
                            ((time? timeout) (time->seconds timeout))
                            (else (+ (now) timeout)))))
        (let loop ()
          (mutex-lock! lock)
          (let ((outcome (future-outcome f))
                (remaining (and deadline (- deadline (now)))))
            (if (or outcome (and remaining (<= remaining 0)))
                (begin (mutex-unlock! lock) outcome)
                (begin
                  (mutex-unlock! lock (future-ready-condition f) remaining)
                  (loop)))))))

    ;;> Wait for a future and return its values, or raise its exception.
    ;;> The optional timeout is a nonnegative finite interval in seconds,
    ;;> an absolute SRFI 18 time, or #f for an unlimited wait. On timeout,
    ;;> tail-call the supplied timeout thunk in the caller or raise by default.
    ;;> Even a zero timeout demands a lazy future. Poll with future-ready?
    ;;> to leave it dormant.
    (define (touch f . options)
      (when (and (pair? options) (pair? (cdr options))
                 (pair? (cddr options)))
        (error "touch expects at most two optional arguments" options))
      (let ((timeout (wait-timeout (if (null? options) #f (car options))))
            (on-timeout (if (and (pair? options) (pair? (cdr options)))
                            (cadr options)
                            (lambda () (error "future wait timed out" f)))))
        (unless (procedure? on-timeout)
          (error "expected a timeout thunk" on-timeout))
        (ensure-started! f)
        (let ((outcome (wait-outcome f timeout)))
          (if outcome (outcome) (on-timeout)))))

    ;;> Alias of \code{touch}, including its optional timeout thunk.
    (define await touch)

    ;;> Start all lazy futures in a proper list, then collect the results in
    ;;> list order. Each future must yield one value. A failed future raises
    ;;> its exception when reached; the other futures are not cancelled.
    (define (await-all tasks)
      (unless (list? tasks) (error "await-all expects a proper list"))
      (for-each (lambda (task)
                  (unless (future? task)
                    (error "await-all expects futures" task)))
                tasks)
      (for-each ensure-started! tasks)
      (let loop ((remaining tasks) (results '()))
        (if (null? remaining)
            (reverse results)
            ;; R7RS does not require an arity-mismatch error from
            ;; let-values. Validate the result count explicitly.
            (let ((returned (call-with-values
                                (lambda () (await (car remaining)))
                              list)))
              (unless (and (pair? returned) (null? (cdr returned)))
                (error "await-all expects one value per future" (car remaining)))
              (loop (cdr remaining) (cons (car returned) results))))))))
