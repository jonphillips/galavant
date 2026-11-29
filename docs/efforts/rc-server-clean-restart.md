# Effort — Remote Control servers come back cleanly after a restart

Status: Ready
Summary: After the mini restarts, `rc-server run` waits out the boot and the network so each server starts once, every launch gets fresh logs, `rc-server status` prints each server's live environment link, and `tunnel-health` reports a server blocked by "already served" instead of calling it healthy.

## Why

The mini restarted at 15:07:26 on 2026-11-29. Jon then saw the mini offline in the Claude app, although every
Remote Control server was running. jon-platform `docs/always-on-mac.md` § Starting sessions now records why:
each start of `claude remote-control` registers a new environment, so the one the app last used goes offline.
Claude Code 2.1.332 has no flag that keeps an environment across starts, so that part stays. The rest of the
restart can be made cleaner, and this brief does that. jon-platform has no queue of its own; Galavant hosts the
dispatch, as it hosted `release-on-request`, and the scripts serve every repo.

What the logs showed (`~/Library/Logs/rc-server/`, `~/Library/Logs/tunnel-health/health.log`):

- fit-happens and urbane started at 15:08:16 and were Ready on their first run.
- The other six (jon-platform, vinyl-fever, cockpit, yes-chef, galavant, bright-lights) each failed two or three
  runs with `Error: This folder is already served by a terminal claude remote-control on this device. Stop it
  first.`, then `Exiting in about N seconds` (45–75 s), exit 69. launchd restarted them, and the last came up at
  15:10:49. The two that came up first are the two repos with no desktop-app sessions on the mini, so the cause is
  probably the desktop app reopening its sessions at login. That's unconfirmed.
- `tunnel-health` ran at 15:08:33 and reported `all healthy`, because a process waiting out that error lives
  longer than its 15-second stable check. A conflict that didn't clear would also read as healthy.
- `rc-server status` still shows fit-happens' and urbane's "Enable Remote Control?" errors from 2026-11-27,
  because the err logs span every run since install.
- Each log's environment link changes on every start (jon-platform: `env_01LuUETD…`, then `env_011eZVtS…`), and
  nothing shows which one is live without reading the log.

## Dispatch 1 — Build

One jon-platform PR, S1 to S3 in order. Change `scripts/rc-server` and `scripts/tunnel-health`. Keep their
conventions (labels, `LABEL_PREFIX`, log paths, `-n` dry runs, zsh).

**S1 — `rc-server run` starts once, with fresh logs.**
- **Per-launch logs.** `run` rotates before it execs: `<name>.out.log` → `<name>.out.log.1` and
  `<name>.err.log` → `<name>.err.log.1`, replacing any older `.1`. Then it execs `claude` with stdout and stderr
  redirected to fresh `<name>.out.log` and `<name>.err.log`. `install` stops pointing `StandardOutPath` and
  `StandardErrorPath` at those files, because launchd's open descriptors would survive the rotation. Point both
  at `<name>.launchd.log` instead, which catches anything the wrapper prints before the exec. `tunnel-health`'s
  `trim_logs` already covers `rc-server/*.log`, so it trims the new file too.
- **Boot settle.** If the Mac has been up less than `RC_SERVER_BOOT_SETTLE` seconds (default 180, from
  `sysctl -n kern.boottime`), `run` sleeps for the rest, after writing one line to the err log first:
  `rc-server: waiting Ns after boot before starting`. The default covers the 2026-11-29 conflicts, which were all
  cleared by 3 minutes 23 seconds after boot.
- **Network wait.** Then `run` polls `/usr/bin/curl -sS -o /dev/null --max-time 5 https://api.anthropic.com/`
  every 5 seconds. Any HTTP response counts as reachable. It gives up after `RC_SERVER_NET_WAIT` seconds (default
  300), logs one line either way, and starts anyway, because `claude` handles an outage itself.
- Both waits apply to every start, not only the first after boot. Past the settle window the boot wait is zero,
  and with the network up the network wait is one request.

**S2 — `rc-server status` shows the live link.**
- For each server, after the state line, print `  link: https://claude.ai/code?environment=env_…` from the
  last `environment=env_…` in the current `<name>.out.log`, and `  last seen: <state>` from the last status
  line (`·✔︎· Ready · <name>`, `·|· Connecting · <name> · main` today). Strip the ANSI redraw escapes before
  matching. Fall back to `link: none yet` when the log has none.
- Recent errors keep coming from the current `<name>.err.log`, which now holds only this run's errors (S1).
- Build the parser against a copy of a real log. The executor can read `~/Library/Logs/rc-server/` on the mini;
  trim the fixture to a few blocks, since the logs are megabytes.

**S3 — `tunnel-health` sees "already served".**
- In `check_rc_server`, a server whose current `<name>.err.log` holds `already served by a terminal` isn't up,
  however long its process has lived. Don't kickstart it, because a restart can't free the folder. Report it as
  needing Jon, once per change like the other `human` lines:
  `rc-server <name>: another claude remote-control is serving <repo>; stop it (ps -axo pid,command | grep remote-control)`.
  Once the line is gone from a later run's log, report `fixed` as the other recoveries do.
- Leave parking and the crash-loop path as they are.

**Tests.**
- `scripts/tests/rc-server.sh`, with its existing stubs and a fake `sysctl`, `curl`, and `sleep` (record the
  seconds asked for; never really sleep):
  - `run` rotates both logs, replaces an old `.1`, and execs with the redirects (dry run or stubbed `claude`);
  - uptime 30 s with the default settle sleeps 150 s and logs the line; uptime past the settle sleeps 0;
  - an unreachable network polls until `RC_SERVER_NET_WAIT`, logs the give-up, and still execs; a reachable one
    makes one request;
  - `install` writes a plist that passes `plutil -lint`, with both std paths on `<name>.launchd.log`;
  - `status` prints the last link and state from the fixture, and `link: none yet` for an empty log.
- `tunnel-health`'s existing tests (`scripts/tests/tunnel-health.sh`): a long-lived server whose err log holds
  the conflict is reported to Jon, not restarted (no `kickstart` call recorded); with the line gone it's `ok`.

**Docs.**
- `docs/always-on-mac.md` § Starting sessions: rewrite the "`already served` … clears by itself" bullet. Now
  `rc-server run` waits out the first 3 minutes after boot, and if the conflict still shows, `tunnel-health`
  messages Jon. Add one line under `rc-server status` that it prints each server's live link.
- `scripts/README.md`: the `rc-server` and `tunnel-health` lines mention the new behavior in a clause each.

**S4 — The app's records.** The companion Galavant PR has no code. Closeout (ADR-0005 D16) adds the
`DONE-LOG.md` entry naming both branches and the jon-platform PR, appends the gate below, archives this brief,
and advances `NEXT_UP.md`.

**Done when:**
- The jon-platform PR is merged. It lists `scripts/tests/rc-server.sh` and `scripts/tests/tunnel-health.sh`
  passing under `/bin/bash` and `bash`, and `zsh -n` on both scripts.
- Reinstalling the agents on the mini isn't the executor's to do. The PR says so.
- S4 is merged, with closeout. The gate, on the mini: rerun the `rc-server install` loop in
  `always-on-mac.md` § Starting sessions so every plist picks up the new log paths, then restart the Mac.
  Within 5 minutes `rc-server status` shows all eight servers running with a link and `last seen: Ready`, each
  err log holds no `already served` line, and the next `tunnel-health` run reports `all healthy`. Then open
  one server's link from the iPad and start a session there.

**Notes.** Don't change what `claude remote-control` is run with (`server_args`), the permission-mode rules,
or the parking logic. If `kern.boottime` or the status lines don't parse as described on the mini, stop and ask
in the PR (`question-for-architect`) rather than guessing a format.
