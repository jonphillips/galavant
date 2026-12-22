# Verification

The standing pattern for every dispatch (jon-platform ADR-0005). Compile and test, then hand off:
Jon reviews on his own device, so **no simulator walkthroughs, installs, screenshots, or taps**.
Name any device-only risk in the PR as unverified and stop. That rule is about looking at the app.
The headless app-target test run below is not a walkthrough, and it is never exempt (see that section).

## The gate

`scripts/check-drift.sh` is the single entry point: `xcodegen generate`, SwiftLint, `swift test
--package-path GalavantLibrary`, a `build-for-testing` pass that compiles and links `GalavantUITests`, and the
shared `check-handoff` document-shape hygiene (warn-only). Each noisy stage runs through
jon-platform's `quiet-run`, so only errors and verdicts print and the full logs stay on disk. It never
boots a simulator.

The `build-for-testing` stage exists because `GalavantUITests` is compiled by nothing else here and
run by nothing in CI. The full tier runs it on the nightly runner. `GALAVANT_SKIP_TEST_BUILD=1`
skips it and says so loudly.

Start with the narrowest check (`swift test --package-path GalavantLibrary --filter …`), and run the
full gate once before marking a PR ready.

## Verification tiers

Run `scripts/verify` before marking a PR ready. It runs the drift gate and selects app and UI tests
from the changed paths. `~/code/jon-platform/scripts/ran --required` checks that each required command
passed on the current tree; closeout runs this check. While iterating, run the brief's own test alone.
`scripts/verify --full` runs all app and UI tests as well as the drift gate; the nightly runner uses it.
Use `scripts/verify --list` to see the commands without running them.

App tests run headless on the iPhone simulator. Check the “Test run with N tests” line, not just the
exit code: see the XcodeGen trap below. A brief that changes a screen pins a UI test in that
screen's UI-test class. Every UI test launches through `GalavantUITestCase` with its own store.
These automated test runs are allowed under compile-only: they are not a simulator walkthrough. If a
sandbox refuses the simulator, request escalation; a skipped required run is not green.

## XcodeGen: the project is generated and never committed

- `project.yml` is the source. `Galavant.xcodeproj` is ignored except its project-level
  `project.xcworkspace/xcshareddata/swiftpm/Package.resolved`, which pins the remote packages
  (jon-platform `docs/ios/drift-control.md`). Edit `project.yml`, run `xcodegen generate`, and commit
  `project.yml`, plus `Package.resolved` if the resolve changed it. Never hand-edit the pbxproj: the
  next regenerate discards the edit.
- With `git config core.hooksPath .githooks` set, the hooks regenerate after checkout, merge and
  rebase. A worktree with hooks disabled runs `xcodegen generate` itself before building, and
  `scripts/check-drift.sh` always does.
- A fresh clone can't generate until `Config/Secrets.xcconfig` exists: `project.yml` names it as the
  app target's config file, and XcodeGen stops on a missing one. Copy
  `Config/Secrets.xcconfig.example` to it first (an empty key builds; Unsplash photos stay off).
- Every SPM product a target imports must be declared in that target's `dependencies:`, or the next
  regenerate drops the link and the build fails with `Undefined symbols`.
- A new file in `GalavantTests/` needs a regenerate. Otherwise the run reports *passed* having executed
  none of the new tests.
- A `Package.resolved` merge conflict is never hand-merged: take either side, then run
  `xcodebuild -resolvePackageDependencies` and commit the result.
