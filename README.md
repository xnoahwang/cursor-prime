# cursor-prime

Most AI coding assistants start by editing files. On a non-trivial task, this package starts with a plan, waits for a literal `GO`, and finishes with a Delta Report that shows what changed.

It is a **global Cursor settings package**: a Plan Gate, coding rules, slash commands, and a global `.gitignore`. Install once on a machine, paste User Rules once, and every project follows them. The installer does not turn the rules on by itself. The paste does.

The coding rules start from Andrej Karpathy's LLM coding guidance. Later versions kept only the pieces that fit from other skill repos. When the Cloudflare security-audit skill is missing, `install.ps1` installs it. It runs only when you ask for a security audit, and uninstall leaves it in place. See [Karpathy is the starting point](#karpathy-is-the-starting-point).

## Quickstart

1. On Windows, clone this repo and run `.\install.ps1`.
2. Paste User Rules once (clipboard, or `~/.cursor-prime-user-rules.txt`).
3. Open a new chat. Plan Gate means the agent prints a `<plan>` and waits for `GO`.
4. Use `/plan`, `/verify`, and `/iterate` when you want them.

## Why use this?

- **Save credits.** The agent plans before it codes, so you catch wrong directions *before* tokens are spent on wrong implementations.
- **Honest reporting, not blind trust.** Every non-trivial task ends with a Delta Report (files changed, anything outside plan, verify output) so you can spot drift without reading every diff.
- **Handoff-ready by default.** User Rules include maintainability standards so new code is documented for the next human and the next AI — tiered so one-line fixes stay cheap.
- **Light loop discipline.** After `GO`, fix-and-retry with a hard verifier (test/lint/build), iteration cap, and `/iterate` — session-only, not overnight automation.
- **Surgical changes, not drive-by refactors.** Simplicity first, verifiable goals, terse output. No "Great! Let me also refactor this for you" sprawl.
- **One machine setup.** Clone → `install.ps1` → paste into Customize → Rules → User. Every project uses that paste.
- **Submission-ready (opt-in).** Templates for Handover / Reflection / Appendix live under `payload/submission/`. **Not** auto-created; use `/submission-init` or ask explicitly. Day-to-day: prefer **inline why-comments**.
- **Uninstall.** `uninstall.ps1` removes the files it listed in the manifest and restores `core.excludesfile`. Clear the User Rules paste yourself for a full rules reset. The Cloudflare security-audit skill stays; it is not in the manifest.

## Repository layout (settings package)

```
cursor-prime/
├── install.ps1 / uninstall.ps1
├── payload/                         # ONLY originals
│   ├── behavior.mdc / maintainability.mdc
│   ├── gitignore_global
│   ├── commands/                    # global slash commands
│   ├── hooks/                       # optional -WithHooks
│   └── submission/                  # Handover, Reflection, Appendix
├── tests/check.ps1                  # repo consistency checks (not installed)
├── README.md / AGENTS.md / LICENSE
```

**Deploy:** `git clone` → `install.ps1`. The plugin loads the rules in every project. If you pasted them before, delete that paste.

## How the rules reach every project

Cursor has **no reliable global rules file** — that's a [known limitation](https://forum.cursor.com/t/how-do-i-configure-a-global-rules-file-that-gets-picked-up-by-agent-mode/157335/3). A local plugin's always-on rule does load in every project. cursor-prime uses:

| Mechanism | Scope | Set by | Reliability |
|---|---|---|---|
| Local plugin `~/.cursor/plugins/local/cursor-prime/` | global | `install.ps1` | ✅ rules load in every project |
| Slash commands, one skill each | global | `install.ps1` | ✅ the skill is also the `/command` |
| `~/.gitignore_global` | global | `install.ps1` | ✅ reliable |
| Security audit skill `~/.agents/skills/security-audit/` | global | `install.ps1` via `npx` when missing | ✅ on demand (does not run an audit by itself) |

**Recommended setup:** `git clone` → run `install.ps1` once → reload the window. If a cursor-prime rule is still pasted under **Customize → Rules → User**, delete it, or the rules load twice. The installer also ensures the global security-audit skill. Optional: say you want the Handover / Reflection / Appendix trio.

## What it does

After setup you get:

**Discipline (what the AI is told not to do):**
- **Plan Gate** — the agent outputs a `<plan>` and waits for your `GO` before writing code on non-trivial tasks. The plan includes up to 3 Stretch lines; anything tagged `offered` waits for you to name it.
- **Plain language** — saying 交接, 查一下为什么, or 全面打磨 runs that workflow. Slash commands still work.
- **Design check (optional)** — for fuzzy / greenfield / large work, refine design in short chunks (optional grill) before the implementation plan.
- **Shared language (optional)** — long-lived repos may keep `CONTEXT.md` for domain jargon; `AGENTS.md` / `@project` stay layout and stack.
- **Task class** — trivial tasks skip ceremony; workflow-scale tasks need a bite-sized task breakdown with per-step verify.
- **Explore cheap** — search-first, read-minimal; after `GO`, the pre-flight file list bounds reads and writes.
- **Surgical Changes** — don't touch adjacent code, comments, or formatting; every changed line traces to the request.
- **Simplicity / least new code** — from [ponytail](https://github.com/DietrichGebert/ponytail), the ladder only: reuse this codebase, then the platform, then an installed dependency, then one readable line, then the minimum that works. Do not cut trust-boundary validation, data-loss handling, security, accessibility, or anything asked for. A small test only when the project already has tests. Ponytail's hooks and `/ponytail` commands are not installed.
- **Systematic debugging** — reproduce → minimise → hypothesize → evidence → fix → regression check (also `/debug`).

**Honest reporting (what the AI is told to produce):**
- **Pre-flight File List** — every file the plan will touch is named; touching anything else mid-task forces a stop.
- **Verify Receipt** — exact command and exact output, not "tested and works".
- **Hard verifier** — run plan verify commands before declaring done; no self-grade when test/lint/build exists.
- **Loop discipline (light loop)** — after `GO`, iterate fix → verify until PASS or max iterations (default 8); credit guard; loop-worthiness check on workflow-scale tasks.
- **Edge Case Checklist** — empty / malformed / large input behavior for every public function or CLI.
- **Delta Report** — at the end of every non-trivial task.
- **Session handoff** — `progress.md` Handoff and Loop State when pausing mid-task or mid-loop.

**Cursor extras:**
- **`/plan`** — force the Plan Gate on the current request.
- **`/verify`** — on-demand audit against the plan and pre-flight list.
- **`/iterate`** — after `GO`, fix-and-retry until verify passes or iteration cap. The same failure twice becomes a check (test, lint, or types) before another reminder.
- **`/debug`** — systematic debugging: reproduce → minimise → evidence → fix → regression check.
- **`/grill`** — alignment grilling before planning; optional `CONTEXT.md` terms.
- **`/handoff`** — raise the bar to tier D: public API docs, module headers, truthful `AGENTS.md` / `README` / `@project`.
- **`/delta`** — produce a Delta Report for work just done.
- **`/submission-init`** — **opt-in** scaffold for `submission/` Handover / Reflection / Appendix (off by default).
- **Security audit skill** — from [cloudflare/security-audit-skill](https://github.com/cloudflare/security-audit-skill). `install.ps1` runs `npx` when both `~/.agents/skills/security-audit/SKILL.md` and `~/.cursor/skills/security-audit/SKILL.md` are missing. The CLI writes the first path; Cursor loads it for every local project. Ask for a security audit to run it. The installer does not audit the repo, and `payload/` does not contain the skill.
- **Optional hooks** — `-WithHooks` on install asks before destructive shell commands (off by default). The guard is merged into an existing `~/.cursor/hooks.json`, so other tools' hooks stay. When it matches, Cursor shows its normal run approval; the guard's message text is not displayed.
- **Global gitignore** — `__pycache__`, `node_modules`, `.venv`, IDE/OS noise, Cursor caches.

## Karpathy is the starting point

The base is Andrej Karpathy's LLM coding guidance: surgical changes, simplicity first, and verifiable goals. Later versions screened other skill repos and kept only what fit. Those repos were not vendored. The [changelog](#changelog) records each version.

**Kept**

- [ponytail](https://github.com/DietrichGebert/ponytail) — the least-new-code ladder only.
- [mattpocock/skills](https://github.com/mattpocock/skills) — ideas only: optional `/grill`, optional `CONTEXT.md`, and a richer debug loop.
- [obra/superpowers](https://github.com/obra/superpowers) — ideas only: optional design check, workflow-scale task breakdown, systematic debugging, and `/debug`.
- [cloudflare/security-audit-skill](https://github.com/cloudflare/security-audit-skill) — `npx` install when the skill is missing. It runs only when you ask. Uninstall leaves it.

**Left out**

- ponytail hooks and `/ponytail` commands.
- mandatory TDD, the triage, wayfinder, and issue-tracker suites, and full skills.sh vendoring.
- default multi-hour subagent runs and per-task git worktrees.

## Requirements

- Windows 10 / 11
- PowerShell 5.1+ (built-in)
- Git
- Node.js with `npx` on PATH (the installer fails if it cannot install the security-audit skill)
- Cursor installed
- macOS / Linux: no installer is shipped yet (`install.ps1` is Windows-only; see [AGENTS.md](AGENTS.md) to port it)

## Install

### Option 1 — Ask your AI agent (recommended)

Clone the repo, open it in Cursor (or any AI IDE/agent), and paste this prompt:

```
Read AGENTS.md in this repo and install cursor-prime by following its
"Install cursor-prime (agent procedure)" section. Do everything automatically,
verify it, then tell me the single manual step I need to do.
```

### Option 2 — Manual (PowerShell)

```powershell
git clone https://github.com/xnoahwang/cursor-prime.git $env:USERPROFILE\cursor-prime
cd $env:USERPROFILE\cursor-prime
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

This installs the local plugin (rules, commands, and skills), the global slash commands, and the global gitignore. A backup of the rule text stays at `~/.cursor-prime-user-rules.txt`. If the security-audit skill is missing, the installer adds it. The skill runs only when you ask for a security audit, and uninstall leaves it in place.

Reinstall: `.\install.ps1 -Force`  
Optional hooks: `.\install.ps1 -Force -WithHooks`

> **The single manual step:** if you pasted a cursor-prime rule before, open Customize → Rules → User and delete it. The plugin loads the rules, so a pasted copy would load them twice. Then reload the window.

## Testing

Repo checks (read-only, no install): `powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\check.ps1`. Pass ends with `All checks passed.`

After install + User Rules paste, start a **new chat**.

### Plan Gate (non-trivial task)

Ask for something that clearly needs code. **Pass:** `<plan>` then wait for `GO`. Reply `GO` → implement + Delta Report.

### Trivial task

Ask a read-only question. **Pass:** direct answer, no wait for `GO`.

### Troubleshooting

| Symptom | Likely cause |
|---|---|
| Code before `GO` on non-trivial tasks | User Rules not pasted, or old chat — open a new one |
| Rules seem ignored | Re-paste from `~/.cursor-prime-user-rules.txt`; new chat |

## What it changes on your machine

| Path | Source |
|------|--------|
| `~/.cursor/plugins/local/cursor-prime/` | `payload/` rules, commands, and generated skills |
| `~/.cursor/plugins/local/cursor-prime/skills/*/SKILL.md` | generated from `payload/commands/*.md` |
| `~/.cursor/hooks.json` (entry merged in; uninstall removes only that entry) + hooks script | `payload/hooks/*` (only with `-WithHooks`) |
| `~/.gitignore_global` | `payload/gitignore_global` |
| `~/.cursor-prime-user-rules.txt` | generated from `payload/behavior.mdc` + `maintainability.mdc` |
| `~/.agents/skills/security-audit/` | `npx` when neither this nor `~/.cursor/skills/security-audit/SKILL.md` exists (not removed by uninstall) |
| `git config --global core.excludesfile` | set to `~/.gitignore_global` |

Manifest: `~/.cursor-prime-manifest.json`.

## Customize

Edit files under `payload/`, then `.\install.ps1 -Force` and re-paste User Rules.

## Update

```powershell
cd $env:USERPROFILE\cursor-prime
git pull
.\install.ps1 -Force
```

The plugin rule replaces the paste as of **v0.3.11**. Delete the pasted User Rule under Customize → Rules → User so the rules are not loaded twice.

## Uninstall

```powershell
cd $env:USERPROFILE\cursor-prime
.\uninstall.ps1
```

Removes manifest-listed files and restores `core.excludesfile`. It leaves `~/.agents/skills/security-audit/` in place. Clear the User rule under Customize → Rules manually if desired. `-RestoreBackups` restores install-time backups.

## Safety

- `install.ps1` backs up existing files as `<file>.bak.<timestamp>`.
- `uninstall.ps1` touches only files listed in the manifest.
- Scripts are short. Read them before running.

## Adapt for other tools / OSes

See [AGENTS.md](AGENTS.md).

## Changelog

### v0.3.11
- **Local plugin.** `install.ps1` installs `~/.cursor/plugins/local/cursor-prime`: the rules, which load in every project, the slash commands, and one skill per command. A skill's text is generated from its command file, so there is no second copy. Saying 交接 or 全面打磨 triggers the skill without a slash command.
- **Stretch.** Every non-trivial plan adds up to 3 lines: an approach an order of magnitude better, whether the task can delete code instead of adding it, and what you would choose with no time limit. Each line is `in Goal` or `offered`. An `offered` line stays out of scope unless you name it before `GO`. Before the Delta Report the agent reviews its own diff.
- **Wish.** Asking to 全面打磨 or 重新审视整个方案 runs a read-only audit and waits for you to pick items.
- **Delete the pasted User Rule.** The plugin replaces it. Leaving the paste loads the rules twice. Reload the window once.

### v0.3.10
- **Reinstall keeps your originals.** A reinstall no longer records cursor-prime's own `core.excludesfile` as "previous", so uninstall restores the value you had before the first install. Files an earlier install placed keep that install's backup, so `-RestoreBackups` brings back your original, not an older cursor-prime copy. A file you edited since gets a fresh backup; untouched files get none, so `.bak` files stop piling up.
- **Upgrade from v0.2.6-v0.3.7 hooks.** `-WithHooks` replaces the old guard entry (`./hooks/guard-destructive.ps1`) instead of running the guard twice.
- **No half installs.** The security-audit skill (`npx`) is installed first; without Node.js the installer stops before changing anything.
- **Guard.** Asks for flags in any order (`Remove-Item -Force -Recurse`, `rm -fr`, `rm -r -f`), `rd /s`, `del /s`, `git push ... -f`, `git clean` with `-f`, `git checkout -- .`, `git restore` without `--staged`, `git branch -D`, and `git stash drop|clear`. `tests/check.ps1` holds 22 must-ask and 10 must-allow commands.
- **No `~/.cursor/rules/behavior.mdc`.** The editor does not load it, so the installer stops writing it and a `-Force` reinstall removes the old copy.
- **Re-install** (`install.ps1 -Force`, with `-WithHooks` if you use the guard). No re-paste: the User Rules text is unchanged.

### v0.3.9
- **Rules reach their details.** User Rules say where each command lives (`/plan` is `~/.cursor/commands/plan.md`) and tell the agent to read that file when a rule points to a command the user did not invoke. Debugging, design check, and submission keep a short rule; their steps live in `/debug`, `/grill`, and `/submission-init`.
- **Conflicts resolved.** After `GO`, a failing verify is retried the `/iterate` way (up to 8 passes) without asking; `progress.md` Loop State is written only at the cap or when pausing, and is now one of its sections. `/debug` plans use the full `/plan` fields. "State-changing" covers commits, pushes, installs, and anything sent off the machine. The read boundary applies after `GO`. Unattended runs and the Out of scope exclusions yield when the user asks or a workflow skill needs them.
- **Duplicates removed.** One place each for naming and conventions, submission's off-by-default, and `@project`. Rules refer to "the Maintainability section", not a `maintainability.mdc` file the paste does not create. The user-rules text is about a fifth shorter.
- **`/submission-init`** reads the clone path from `repo` in `~/.cursor-prime-manifest.json`, so a clone outside `%USERPROFILE%\cursor-prime` works.
- **Repo checks** also confirm every `/command` and `~/.cursor/commands/*.md` the rules name exists.
- **Re-install + re-paste User Rules** required (`install.ps1 -Force`).

### v0.3.8
- **Plans.** A duration in the request or the model's estimate is inherited from human typing speed. The plan names the real constraint, the inherited step, and the missing check. Goal stays what was asked. A wider outcome is one line under Out of scope.
- **Review.** Every plan states Risk (`low` / `medium` / `high`) from the change. Verify names what the check would still miss. `GO` stays required. The same approach failing twice changes the approach. A repeated comment becomes a test, a lint, or one line in `AGENTS.md`. At the loop cap, `progress.md` records the task, what was asked, and the check that failed.
- **Fresh review.** A `high`-risk plan ends with one review in a fresh context (a subagent given only the Goal and the diff), plus a security review when auth, secrets, or trust-boundary input change. A re-review covers only the new diff.
- **Repo checks.** `tests/check.ps1` checks version agreement, command lists, the hook, script syntax, and an install / reinstall / uninstall round trip against a temp profile. Run it before a release.
- **`/loop` is now `/iterate`.** Cursor ships a built-in `/loop` skill (repeat on an interval). `install.ps1 -Force` removes the old `loop.md`.
- **Hooks merge.** `-WithHooks` merges the guard into an existing `~/.cursor/hooks.json` instead of overwriting it, and uninstall removes only that entry. A JSON file it cannot parse stops the install unchanged.
- **Workflow skills.** Invoking a workflow skill such as pstack `/poteto-mode` gets one `<plan>` + `GO` at the start; then it runs its own process inside that scope. Overnight runs only when asked.
- **Hooks.** `hooks.json` starts the guard through `powershell -ExecutionPolicy Bypass -File`, so Windows runs it instead of opening it. The guard no longer assigns to PowerShell's automatic `$input`.
- **Re-install + re-paste User Rules** required (`install.ps1 -Force`). Copy from the clipboard or `~/.cursor-prime-user-rules.txt`.

### v0.3.7
- **README.** The opening says a non-trivial task starts with a plan, waits for `GO`, and ends with a Delta Report, and that the User Rules paste is what turns the rules on. "Karpathy is the starting point" lists what later versions kept and left out.
- **Paste path.** README, AGENTS.md, `install.ps1`, `uninstall.ps1`, and the persistence line in `behavior.mdc` now say Customize → Rules → User (+ New). The handoff tier is `/handoff` or an explicit hand-off.
- **Docs.** Installer and agent instructions describe only the files this package ships. Submission templates are a handover, a reflection, and process notes.
- **Re-install + re-paste User Rules** required (`install.ps1 -Force`). Copy from the clipboard or `~/.cursor-prime-user-rules.txt`.

### v0.3.6
- **User Rules wording.** The paste no longer says the rules are “always on for this project,” and it no longer says cursor-prime scaffolds projects. Submission templates are read from `$env:USERPROFILE\cursor-prime`. If that path is missing, the agent asks where the clone lives.
- **Re-install + re-paste User Rules** required (`install.ps1 -Force`). Copy from the clipboard or `~/.cursor-prime-user-rules.txt`.

### v0.3.5
- **Light install of [cloudflare/security-audit-skill](https://github.com/cloudflare/security-audit-skill)** — `install.ps1` runs `npx --yes skills add https://github.com/cloudflare/security-audit-skill --skill security-audit --global --agent cursor --yes --copy` when the skill is missing. The CLI writes `~/.agents/skills/security-audit/`; `~/.cursor/skills/security-audit/SKILL.md` also counts as present. It does not run an audit, and the skill is not copied into `payload/`. `uninstall.ps1` does not remove it. `npx` failure fails the install.
- **Re-install** required (`install.ps1 -Force`). User Rules text is unchanged from v0.3.4, so no re-paste.

### v0.3.4
- **Light absorb from [ponytail](https://github.com/DietrichGebert/ponytail)** (the ladder only, in User Rules): reuse existing code, the platform, or an installed dependency before writing new code. Never cut trust-boundary validation, data-loss handling, security, or accessibility to shorten a diff. When the project already has tests, that new logic leaves one small test.
- Still **not** installed: ponytail hooks and `/ponytail` commands. Those inject a second always-on ruleset.
- **Re-install + re-paste User Rules** required (`install.ps1 -Force`).

### v0.3.3
- **Submission is opt-in only** — no auto-bootstrap on non-trivial tasks; prefer inline why-comments. Enable via `/submission-init` or an explicit ask for submission/handover docs.
- **Re-install + re-paste User Rules** required (`install.ps1 -Force`).

### v0.3.2
- **Light absorb from [mattpocock/skills](https://github.com/mattpocock/skills)** (ideas only): optional `/grill` alignment, optional `CONTEXT.md` shared language, richer debug loop (minimise / instrument / regression).
- Still **not** absorbed: mandatory TDD, triage/wayfinder/issue-tracker suites, full skills.sh vendoring.
- **Re-install + re-paste User Rules** required after upgrade (`install.ps1 -Force`).
- **History note:** v0.3.2 was not a separate commit. Grill and `CONTEXT.md` shipped in the v0.3.3 commit.

### v0.3.1
- **Light absorb from [superpowers](https://github.com/obra/superpowers)-style process** (ideas only — not a fork): optional design check, workflow-scale task breakdown + step self-check, systematic debugging, `/debug`.
- Still **not** absorbed: mandatory TDD-always, default multi-hour subagent runs, per-task git worktrees.
- **Re-install + re-paste User Rules** required after upgrade (`install.ps1 -Force`).

### v0.3.0
- **Major: global Cursor settings package** — single `payload/` originals tree.
- Deploy story only: clone → `install.ps1` → paste User Rules (all projects on the machine).
- **Submission + Maintainability** cover interview write-ups.

### v0.2.5
- **User Rules merge** — Coding Behavior + Maintainability in one paste.
- **Submission auto-bootstrap** + `/submission-init`.

### v0.2.4
- **Submission trio** for assessments.

### v0.2.3
- **Maintainability** + `/handoff`; greenfield pattern grounding.

### v0.2.2
- **Light loop** + `/loop` + hard verifier.

### v0.2.1
- **Stricter task class** — any file edit is non-trivial.

### v0.2.0
- Discipline loop, `/verify`, enhanced `/plan`, optional hooks.

## License

MIT — see [LICENSE](LICENSE).
