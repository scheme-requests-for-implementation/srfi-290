<!-- SPDX-FileCopyrightText: 2026 Julián Herrera
     SPDX-License-Identifier: MIT -->
# SRFI 290 — Futures

The [working draft](srfi-290.html) incorporates the
[constructor and timeout discussion](https://srfi-email.schemers.org/srfi-290/msg/45823341/)
and the [completion notification proposal](https://srfi-email.schemers.org/srfi-290/msg/45868864/).

## Running the tests

The [sample](srfi/290.sld) requires R7RS-small and SRFI 18.
The [runner](run-tests.scm) includes [the test groups](test-futures.scm)
and requires SRFI 64.

Run either command from the repository root with a threaded Scheme implementation.

```sh
chibi-scheme -I . run-tests.scm
gosh -r7 -I . run-tests.scm
```

The runner expects 117 passing assertions. The worker identity checks
are specific to the sample's use of SRFI 18 threads.

## Provenance and validation

The implementation and tests adapt
[Ocotillo 0.14.8](https://github.com/vidjuheffex/ocotillo/tree/c568d9a8b4f385effa1741932938aba858137dd8).
The sample replaces Ocotillo's runtime hooks with a mutex, a condition
variable, and a list of pending registrations. No Python runtime is required.

The suite passed with the sample on
[Chibi-Scheme 27edc3c](https://github.com/ashinn/chibi-scheme/commit/27edc3c8b45aa6b575bee7e83cf984a5e08b79f8)
and Ocotillo 0.14.8. It also passed with Ocotillo's built-in library.
For the standalone Ocotillo run, the library declaration and test imports
used `(sample futures)` to avoid selecting the built-in `(srfi 290)`.

The [first draft's validation run](https://github.com/vidjuheffex/ocotillo/actions/runs/48874498894)
recorded four parameter inheritance failures on Chibi-Scheme 0.12.
[Independent SRFI 18 probes](https://github.com/vidjuheffex/ocotillo/actions/runs/48868135428)
reproduced the issue. The Chibi revision used above includes the fix.
