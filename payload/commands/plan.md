# Plan Gate

Treat the request that follows (or the most recent request if none is given) as a non-trivial task and enter the Plan Gate.

**Non-trivial includes any file edit** — code, docs, README, markdown, config, or multi-line comment changes. Only read-only Q&A or a single-line typo in one known location is trivial.

Do NOT call Write, StrReplace, Delete, or any state-changing tool yet. Instead output one markdown plan. Start with the heading `## Plan`. Put each field in its own paragraph or bullet, with a blank line between fields. Do not wrap it in `<plan>` or any other HTML/XML tag. Chat renders that tag as HTML and collapses the markdown inside it. The plan contains:

- **Goal** — the task restated as one verifiable outcome. State the outcome, not a step list. Do not shrink it because a duration sounds long. Do not widen it. A wider outcome stays under **Out of scope** unless the user pulls it in before `GO`.
- **Risk** — `low` | `medium` | `high`, set by the change, not by who asked. High: auth, billing, CI, an installer, or architecture other code will copy. `GO` is still required. `high` also means one fresh-context review of the diff before the Delta Report (see Coding Behavior → Fresh review).
- **Design notes** — optional: `skipped` | `grilled: <one-line>` | short design-check summary. Use when the request was ambiguous, greenfield, workflow-scale, or after `/grill`. When a duration appears, one line: the real external constraint, the inherited step to drop, and the missing check. If the request contradicts a decision already recorded in the repo, say so here and wait.
- **Approach** — the check path and the files it touches. Minimal. Not a line-by-line implementation script.
- **Out of scope** — what you will explicitly NOT do (even if related or "nice to have"). If a wider outcome is obvious, one line naming it. Explicitly keep out, unless the user asks or invoked a workflow skill whose process uses them: mandatory TDD-always, default multi-hour subagent runs, per-task git worktrees, issue-tracker triage / wayfinder suites, and vendoring whole third-party skill packs.
- **Done when** — the verifiable stop condition; the task is incomplete until this is met. Must bind to executable verify command(s) when a hard gate exists (test, lint, build, typecheck). If the task adds new files or public APIs, also bind to Maintainability → Done when (tier C). If the user asked for handoff-quality delivery or ran `/handoff`, use tier D.
- **Max iterations** — default `8`: after `GO`, a failing verify is fixed the `/iterate` way up to this many passes. Lower it if the task is small or credit-sensitive.
- **Scale** — `trivial` | `single-context` | `workflow-scale` (if workflow-scale, include the Task breakdown and note token/credit cost).
- **Task breakdown** — **required when Scale is `workflow-scale`**: ordered list of small steps; each step lists target paths and a verify / Done-when check. Optional for smaller scales when it helps.
- **Pre-flight file list** — every file you will create, modify, delete, or **read in full** (full paths). If you later need a file not listed here, STOP and explain. Include `AGENTS.md` / `README.md` / `@project` when greenfield or when conventions/entry points will change.
- **Pattern grounding** — before finalizing the plan, search the codebase for conventions to mirror (one example each with path): naming, error handling, test location/style. **If conventions exist**, mirror them and cite paths. **If none exist (greenfield)**, say so, then state the conventions you will establish and which file will record them (`AGENTS.md` and/or `@project`) — do not invent an undocumented one-off style.
- **Verify** — the exact command(s) you will run to prove PASS/FAIL (prefer commands from `@project` when defined), plus what that check would still miss. If no command exists, write `no executable check`. These are **hard gates** — run them before declaring done; no self-grade without a transcript. For an optimization, name the measurement. When the change can be run, name the end-to-end check.
- **Undo** — one line when undo is not reverting the diff. Omit it when reverting the files is enough.
- **Stretch** — at most 3 lines, each tagged `in Goal` or `offered`: an approach an order of magnitude better in speed, size, or steps (`none seen` if there isn't one); whether this task can delete existing code instead of adding any; and what you would choose with no time limit, plus why Approach is the one for now. An `offered` line goes under **Out of scope** and enters **Goal** only if the user names it before `GO`.
- **Loop worthiness** — for `workflow-scale` only: PASS/FAIL on all four — (1) repeats weekly+, (2) hard gate exists, (3) agent end-to-end, (4) done is objective. If any FAIL, stop at the first failing verify and report instead of fixing and retrying, unless the user later sends `/iterate`.
- **Edge cases** — empty/missing, malformed, and large-scale input behavior for any new function, CLI, or endpoint (one line each).
- **Maintainability tier** — `A` | `B` | `C` | `D` per Maintainability → Intensity tiers (default C when creating new surfaces).

Then STOP and wait for the user to reply with the literal word `GO`. Do not proceed without it.
