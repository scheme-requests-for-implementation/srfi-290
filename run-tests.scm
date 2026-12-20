;; SPDX-FileCopyrightText: 2026 Julián Herrera
;; SPDX-License-Identifier: MIT

(import (scheme process-context) (scheme write))
(import (scheme base) (srfi 290) (srfi 64)
        (only (srfi 18) current-thread make-mutex mutex-lock! mutex-unlock!
                        make-thread thread-start! thread-join!
                        current-time time->seconds seconds->time))

(test-begin "portable futures")
(define runner (test-runner-current))

(include "test-futures.scm")

(test-end "portable futures")
(display "Passed: ")
(write (test-runner-pass-count runner))
(newline)
(display "Failed: ")
(write (test-runner-fail-count runner))
(newline)
(exit (and (= (test-runner-pass-count runner) 117)
           (= (test-runner-fail-count runner) 0)))
