<!-- SPDX-FileCopyrightText: 2026 Julián Herrera
     SPDX-License-Identifier: MIT -->
# Futures — SRFI proposal

Read `srfi.html` first. This proposal has no assigned SRFI number yet.

## Files

- `srfi.html`: normative proposal.
- `concurrency/futures.sld`: standalone sample implementation from Ocotillo v0.5.12.
- `test-futures.scm`: the 99 assertions from the same release.
- `run-tests.scm`: the assertions with an SRFI 64 outer group and exit status.
- `LICENSE` and `LICENSES/MIT.txt`: MIT license.

The provisional library name is `(concurrency futures)`. After assignment, it can be changed to `(srfi N)`. The sample requires R7RS-small and SRFI 18; tests also require SRFI 64. No Python runtime is needed.

From the extracted directory:

```sh
gosh -r7 -I . run-tests.scm
```

For Chibi-Scheme built with threads:

```sh
chibi-scheme -I . run-tests.scm
```

## Provenance and validation

The sample and assertions are extracted from [Ocotillo v0.5.12](https://github.com/vidjuheffex/ocotillo/tree/418c95c537dda1435611a0317767845a7b1701d2). SPDX copyright and license comments have been added to the submitted copies, without changing executable code. Original Git blob identities before adding comments:

- `concurrency/futures.sld`: `8081bfe8eb6a6becfbb5fdb992bc00780c0ccc4c`
- `test-futures.scm`: `9c0368f2c366ed3d221f68e06740c2187357cdc5`
- `run-tests.scm`: `d56905d401a10d5555aa64318e8aea415aaca43e` (generated standalone runner)

The [standalone verification run](https://github.com/vidjuheffex/ocotillo/actions/runs/48874498894) checked SHA-256 checksums of the files before the SPDX comments were added, then ran the same 99 assertions on Gauche (99 passed, zero failed) and Chibi 0.12 (95 passed, four failed). The four failures are creation-time parameter binding inheritance failures; an [independent SRFI 18 probe](https://github.com/vidjuheffex/ocotillo/actions/runs/48868135428) reproduces them without this library. Ocotillo's [exception-handler isolation CI](https://github.com/vidjuheffex/ocotillo/actions/runs/48872394349) passed and the fix is included in v0.5.12.

The sample uses SRFI 18 worker threads; worker identity checks test that strategy, not a requirement that other implementations use one thread per future.
