# AGENTS.md

This file is for AI coding agents reading this repo to **install cursor-prime** (most common) or to adapt it to a different IDE/tool or OS.

## Install cursor-prime (agent procedure)

When the user says something like *"read AGENTS.md and install cursor-prime"*, do ALL of the steps below. First output a markdown plan headed `## Plan` with **Risk** `high` (it runs the installer), and wait for the literal `GO`. After `GO`, execute, verify, and finish by surfacing the ONE manual step.

1. **Confirm location.** Make sure the current directory is the cloned `cursor-prime` repo root (it contains `install.ps1` and `payload/`). If not, `cd` into it.

2. **Run the installer for the host OS.**
   - **Windows:** run with the execution policy bypassed (cloned scripts are unsigned):
     ```
     powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
     ```
     Add `-Force` if a previous install exists. Add `-WithHooks` for an optional destructive-shell guard (off by default).
   - **macOS / Linux:** there is no `.sh` shipped yet. Port `install.ps1` → `install.sh` per the "OS adaptation" section below, run it, then keep the `.ps1` files in place.

3. **Know what the installer did automatically (no user action needed):**
   - Installed global slash commands `/plan`, `/delta`, `/verify`, `/iterate`, `/handoff`, `/debug`, `/grill`, `/submission-init` as plugin skills, one entry each. Saying the same thing in plain language triggers them too.
   - Installed the local plugin `~/.cursor/plugins/local/cursor-prime/` (rules that load in every project, and one skill per command generated from the command file). The wish skill is copied from `payload/plugin/skills/wish/SKILL.md`. It is a read-only audit, not a second copy of a command.
   - Wrote `~/.gitignore_global` and set `git config --global core.excludesfile`.
   - Wrote a backup of the rule text at `~/.cursor-prime-user-rules.txt` (**Coding Behavior + Maintainability**, v0.4.3).
   - Wrote the manifest `~/.cursor-prime-manifest.json` (version 0.4.3).
   - If neither `~/.agents/skills/security-audit/SKILL.md` nor `~/.cursor/skills/security-audit/SKILL.md` existed, installed the global security-audit skill with `npx` (`--global --agent cursor --copy`). The CLI writes `~/.agents/skills/security-audit/`, which Cursor loads for every local project. A failure here fails the install. `uninstall.ps1` does not remove this skill.
   - Optional: with `-WithHooks`, merged the guard into `~/.cursor/hooks.json` (other hooks kept) and installed the guard script.

4. **Verify.** Confirm `~/.cursor/plugins/local/cursor-prime/rules/behavior.mdc`, `skills/plan/SKILL.md`, `delta`, `verify`, `iterate`, `handoff`, `debug`, `grill`, `submission-init`, and `~/.cursor-prime-manifest.json` exist. Also confirm `skills/wish/SKILL.md` exists. Confirm `~/.agents/skills/security-audit/SKILL.md` or `~/.cursor/skills/security-audit/SKILL.md` exists. Report PASS/FAIL with the real paths checked. The manifest version is **0.4.3**.

5. **Surface the ONE manual step — this is mandatory and you CANNOT do it for the user.** End your response with this as the single, highlighted action item:
   > **One manual step left.** Run **Developer: Reload Window**, then open a new chat. The window that ran the installer still has the old plugin list. A chat already open does not gain the rules. Customize → Rules → User lists the plugin rules as `behavior` and `maintainability`; leave those two. If an older cursor-prime rule is still pasted there as free text, delete that paste, or the rules load twice.

6. **(Optional) Mention submission.** `submission/` is **opt-in only** (not auto-created). User can run `/submission-init` or explicitly ask for handover/reflection/appendix docs. Default is inline why-comments.

The plugin rule is what makes Plan Gate, Least new code, and Maintainability apply to every project. Customize → Rules → User lists those plugin rules as `behavior` and `maintainability`. Leave those two. Until a leftover paste is deleted, the rules load twice.

## What this repo is

A **global Cursor settings package**. One install on a machine: a local plugin (rules that load in every project, and one skill per command so each name appears once; plain language triggers the same skill), a global gitignore, and, when missing, the Cloudflare security-audit skill. No per-project scaffold.

Canonical originals live only under `payload/`. The security-audit skill is not vendored there; `install.ps1` fetches it.

Outside sources. Keep only these parts. Do not vendor the rest.

- **Karpathy** — the base of the discipline rules: surgical changes, simplicity first, verifiable goals. Not a cloned repo.
- **[ponytail](https://github.com/DietrichGebert/ponytail)** — the least-new-code ladder in `payload/behavior.mdc` (and therefore in the plugin rule). Do **not** install its Cursor hooks or `/ponytail` commands.
- **[mattpocock/skills](https://github.com/mattpocock/skills)** — ideas only: optional `/grill`, optional `CONTEXT.md`, and a richer debug loop. Do **not** take mandatory TDD, the triage, wayfinder, or issue-tracker suites, or a full skills.sh vendor.
- **[obra/superpowers](https://github.com/obra/superpowers)** — ideas only: optional design check, workflow-scale task breakdown, systematic debugging, and `/debug`. Do **not** take mandatory TDD, default multi-hour subagent runs, or per-task git worktrees.
- **[cloudflare/security-audit-skill](https://github.com/cloudflare/security-audit-skill)** — global skill via `npx` into `~/.agents/skills/security-audit/`. `~/.cursor/skills/security-audit/SKILL.md` also counts as already installed. It runs when someone asks for a security audit. It is not in `payload/`. `uninstall.ps1` does not remove it.
- **[pstack](https://github.com/cursor/plugins/tree/main/pstack)** — six sentences now in the always-on rules: plain prose, collapse a one-caller wrapper, migrate callers and delete the old internal API in the same change, assert what a caller can observe when tests already exist (this does not turn TDD on by default), validate external input at the boundary, and say what a reported number measured. Do **not** install the pstack plugin or its slash-only skills.
- **[Rethinking Claude Code best practices](https://claude.dev/blog/rethinking-claude-code-best-practices/)** — three sentences in the always-on rules: do not edit a check in order to make it pass, do not put a secret into the reply, and stop to ask before a command that throws away work you cannot get back. The optional `-WithHooks` guard asks before the destructive forms it matches. A normal install leaves that guard off. Do **not** take Claude auto mode, the sandbox, cloud sessions, a per-repo `check.sh`, or tests-before-code as the default.
- **Boris Cherny, "This is how I use Claude Code today"** — four sentences in the always-on rules: check the change by running it when the change can be run; state the outcome and do not wait for each command after `GO`; read existing product, design, and security principle docs before changing behavior; an optimization names the target and measures the same way before and after. Do **not** take Claude Projects, Tag, auto mode, cloud sessions, scheduled routines, or Claude code review.

## How the rules reach every project

Cursor has **no reliable global rules file** (`~/.cursor/rules/` is a known, version-dependent bug). A local plugin's always-on rule does load in every project. This package uses:

| Mechanism | Path | Scope | Notes |
|---|---|---|---|
| Local plugin | `~/.cursor/plugins/local/cursor-prime/` | global | rules and skills. The guard hook stays in `~/.cursor/hooks.json`, because plugin hooks follow the third-party setting. |
| Slash commands | `~/.cursor/plugins/local/cursor-prime/skills/` | global | one skill per command, so each name appears once. Plain language triggers them too. |
| Global gitignore | `~/.gitignore_global` | global | via `core.excludesfile` |
| Security audit skill | `~/.agents/skills/security-audit/` | global | `npx` when this and `~/.cursor/skills/security-audit/SKILL.md` are both missing. Not in the manifest. |

## What you should do (retarget to another tool)

1. Detect host OS. The installers are Windows/PowerShell. For macOS/Linux, port to `install.sh` / `uninstall.sh` (see below). Keep the `.ps1` files.
2. Identify the target tool's user-level prompt path:

   | Tool        | Path                                               |
   |-------------|----------------------------------------------------|
   | Kiro        | `~/.kiro/steering/behavior.md`                     |
   | Cursor      | local plugin `~/.cursor/plugins/local/cursor-prime/` |
   | Claude Code | `~/.claude/CLAUDE.md`                              |
   | Continue    | `systemMessage` in `~/.continue/config.json`       |
   | Aider       | `~/.aider.conf.yml` `read:` entry                  |
   | Codex CLI   | `~/.codex/AGENTS.md`                               |

   If the target isn't listed, ask once for the correct path. Don't guess.
3. Update install paths so destinations match the target. Rule **content** stays in `payload/`.
4. For JSON/YAML targets (Continue, Aider), `install.ps1` must read-merge-write the field instead of copying a file. **Ask the user first** — it risks corrupting their config.
5. Rename the project display name and URLs in `README.md`; keep LICENSE and the Karpathy rules intact.
6. Verify (see below), then show a Delta Report of every file you changed.

## OS adaptation (macOS / Linux)

Port the installers to bash:
- shebang `#!/usr/bin/env bash`
- `$env:USERPROFILE` → `$HOME`
- `Copy-Item src dst -Force` → `cp -f src dst`
- `New-Item -ItemType Directory -Force` → `mkdir -p`
- `Get-Date -Format 'yyyyMMdd-HHmmss'` → `date +%Y%m%d-%H%M%S`
- `Set-Content -Encoding UTF8` → `cat > file`
- `ConvertTo-Json -Depth 6` → `jq` or `python3 -c`
- `chmod +x install.sh uninstall.sh`

Manifest stays `~/.cursor-prime-manifest.json` with the same shape. `git config --global core.excludesfile` is identical on every OS. Run the script on the host to verify end-to-end — don't declare done from theory.

## Verify

- Before every release (and after any edit), run `powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\check.ps1`. It must end with `All checks passed.` (exit 0). It checks version agreement, command lists, that the Stretch bullet in `/plan` matches the rule, that the plan is a markdown heading `## Plan` rather than a `<plan>` tag, the hook, and script syntax. It does not judge the rest of the rule wording. When you add a release step that keeps slipping, add a check here.
- Run `install.ps1`; confirm `~/.cursor/plugins/local/cursor-prime/rules/behavior.mdc` and `skills/debug/SKILL.md`, `skills/grill/SKILL.md`, `skills/submission-init/SKILL.md` exist, `~/.agents/skills/security-audit/SKILL.md` (or `~/.cursor/skills/security-audit/SKILL.md`) exists, and the manifest is version **0.4.3**. A second install skips the `npx` download when either skill file is already present.
- Confirm this repo has a single originals tree: `payload/`.
- Run **Developer: Reload Window**, open a new chat, ask for a non-trivial task, and confirm a markdown plan headed `## Plan` and a wait for `GO`. The chat that was open during install does not count.
- Confirm `/iterate`, `/handoff`, `/debug`, and `/grill` appear; `submission/` is **not** auto-created unless `/submission-init` or an explicit ask.

## What you should NOT do

- Do **not** change the discipline rules' substance. They're deliberately tool-agnostic.
- Do **not** remove the manifest mechanism — it keeps the install cleanly uninstallable.
- Do **not** add network calls, telemetry, or analytics. The one exception is `install.ps1`: when the global security-audit skill is missing from both `~/.agents/skills/` and `~/.cursor/skills/`, it runs `npx` to install that skill.
- Do **not** change licensing without an explicit request.
- Do **not** install ponytail hooks or `/ponytail` commands. The ladder is already in the plugin rule.

## Repo structure

```
payload/                    # ONLY originals (rules, commands, the plugin manifest, the wish skill, hooks, submission)
install.ps1 / uninstall.ps1
tests/check.ps1             # read-only repo consistency checks (not installed)
README.md / AGENTS.md / LICENSE
```

## Out of scope

- Auto-writing the Customize → Rules paste (no file API). The plugin loads the rules. Leave the plugin rules `behavior` and `maintainability` under Customize → Rules → User. Delete a leftover paste; do not add a new one.
- Per-project rule scaffolding.
- Web UI, telemetry, remote config.
