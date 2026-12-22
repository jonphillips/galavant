# Effort — Verify in tiers: `scripts/verify` runs what the slice touched

**Status:** Ready · **Summary:** A new `scripts/verify` gives Galavant the slice and nightly tiers Bright Lights has. A
slice runs `check-drift.sh`, the app unit tests when app or library code changed, and the UI-test classes whose
files changed. `scripts/verify --full` runs every app and UI test too, for jon-platform's nightly run on the mini. The
only app code is one DEBUG launch hook that gives each UI test its own store (D5, added 2026-12-21).

**Implements:** jon-platform [`docs/efforts/archive/verify-in-tiers.md`](https://github.com/jonphillips/jon-platform/blob/main/docs/efforts/archive/verify-in-tiers.md)
D1 and D5, and jon-platform `docs/ios/drift-control.md` § An app's `scripts/verify`. Branch `effort/verify-in-tiers`.
One PR. Queued after [shared-package-adoption](archive/shared-package-adoption.md).
**Model:** Bright Lights' `scripts/verify`, `scripts/app-tests` and `scripts/tests/verify.sh`, which already follow
the contract. Copy their shape; the paths and classes below are Galavant's.

## Why

The architect's review now reads the run record instead of rerunning (jon-platform #369), and the night on the mini
runs every opted-in app's `scripts/verify --full` on `main`. Galavant has neither, so its review still reruns by hand,
and `GalavantUITests` is compiled by `check-drift.sh` but run by nothing, which is how a test target rots unseen
(verification.md § The gate).

## Decisions pinned in this plan

1. **`scripts/app-tests` runs the app's tests on the iPhone simulator.** With no arguments it runs `GalavantTests`
   only, as verification.md § App-target tests does today, and prints the "Test run with N tests" line. With
   class names it adds those `GalavantUITests` classes, using `-only-testing`. `--all` runs both targets whole. It
   refuses a class with no `GalavantUITests/<Class>.swift`, naming the class, before starting `xcodebuild`.
2. **`scripts/verify` follows the drift-control contract.** `--list [<base>]` prints one command per line, exactly
   as `quiet-run` records it; the default base is the merge base with `origin/main`, counting tracked and untracked
   changes. Without `--list`, it runs the list through `quiet-run` in order and stops at the first failure. The list:
   - always `scripts/check-drift.sh`;
   - when anything under `Galavant/`, `GalavantShare/`, `GalavantTests/`, `GalavantUITests/`,
     `GalavantLibrary/Sources/` or `project.yml` changed, one `scripts/app-tests` line. Its arguments are the
     `GalavantUITests` classes whose files changed, sorted and space-separated, or `--all` when `project.yml`
     changed. With no UI-test file changed, it has no arguments.

   `scripts/verify --full [--list]` ignores the diff and prints or runs `scripts/check-drift.sh` and
   `scripts/app-tests --all`.
3. **The UI tests run on `main` before anything depends on them.** Run `scripts/app-tests --all` on the branch
   first. A red test whose cause is in the test (a stale query, a seed that changed) is fixed in this PR. A red test
   whose cause is in app code is left failing, named in the PR with its failure, and labelled
   `question-for-architect`: that's a defect for its own brief, not this one. A test that starts on the wrong
   screen or assumes an empty store is a test cause, fixed here through D5.
4. **`docs/verification.md` describes the tiers.** § The gate stays. § App-target tests becomes: run
   `scripts/verify` before ready; `ran --required` checks the record (closeout runs it); while iterating, run the
   brief's own test alone. Name `scripts/verify --full`, which the nightly run uses. Add jon-platform D5 to the
   gotchas: a brief that changes a screen pins a UI test in that screen's class. Add that every UI test launches
   through `GalavantUITestCase` (D5).
5. **Every UI test gets its own store and a known first screen** (added 2026-12-21, answering the question on
   #295). The suite ran against the simulator's persistent Dev store and assumed the app opened on Ideas; it now
   opens on Trips. One hook, in Bright Lights' shape (its `-BrightLights…UITest` arguments and
   `BrightLightsUITestCase`):
   - **The app**, `#if DEBUG` only, beside `DemoFixtures`: with `-GalavantUITest` in the launch arguments it
     bootstraps through the existing `bootstrapDatabase(path:syncMode: .disabled)`, at a file in the temporary
     directory named by the `GALAVANT_UITEST_STORE` launch environment value. It never opens the app-group
     store and never starts sync. When that file doesn't exist yet, it clears `currentPlannerID`, so identity
     belongs to the store. `-GalavantUITestScreen <AppScreen>` sets the first screen, overriding scene storage.
     `GalavantLibrary` gains nothing.
   - **The tests**: a `GalavantUITestCase` base class whose `launchApp(store:screen:arguments:)` sets all three.
     Each test makes a new store name in `setUp`; `IdeaPersistenceTests` relaunches with the same name, and
     `PoolIdentityUITests` with the same name plus `--reset-identity`. First-run tests assert the name sheet on
     a fresh store. `PoolMapUITests` names its planner through a helper, not an optional branch.
   - **The tab bar**: the tests open Ideas through `-GalavantUITestScreen`, not by tapping a tab. Tab navigation
     isn't this brief's, so the `{-1, -1}` hit point is noted in the PR and not chased.
   - **`ShareSeedTests` and `SyncSeedTests` are deleted.** They assert nothing, sleep for CloudKit, and no doc
     names them. CloudKit proof is a device pass on real iCloud accounts (`device-passes.md`), never the
     nightly simulator run, which this hook keeps off CloudKit anyway. Git history keeps them.

## Tests

`scripts/tests/verify.sh`, bash 3.2-safe. In a fixture git repo with an `origin/main`, `scripts/verify --list` prints:

- only `scripts/check-drift.sh` for a docs-only change, and for a change in `GalavantMCP/` alone;
- that plus `scripts/app-tests` for a change in `Galavant/` alone, and again for `GalavantLibrary/Sources/` alone;
- that plus `scripts/app-tests PoolFlowUITests PoolMapUITests` when those two files changed, one of them untracked;
- `scripts/app-tests --all` when `project.yml` changed;
- the two `--full` commands for `--full --list`, whatever the diff.

`scripts/app-tests NoSuchTests` exits nonzero and names the class without starting `xcodebuild`.

## Done when

`scripts/tests/verify.sh` passes under both bashes. `scripts/verify --full` passes on the branch, or fails only on
tests D3 leaves named in the PR. `scripts/verify` passes, and `ran --required` lists each command as passed. No device
gate.

**After merge (architect):** add `galavant` to jon-platform's `machine/nightly-verify.conf`.
