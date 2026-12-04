# Grill (alignment)

Run a short **grilling** session on the request that follows (or the active design in this conversation). Goal: close the communication gap before coding — not to write code yet.

Inspired by composable “grill” practice; keep it light and under credit guard. Does **not** replace Plan Gate.

## Loop

Skip when the user already gave a concrete approach or a file-level brief, or says to skip.

1. Ask focused questions about open decisions (prefer one cluster at a time).
2. Challenge assumptions, edge cases, and “what done looks like.”
3. Present the design in **short chunks** the user can accept or correct.
4. Stop when important forks are resolved, or the user says skip / enough.
5. Output a short alignment summary:
   - **Aligned** — bullets the human confirmed
   - **Open** — anything still unresolved (or `none`)
   - **Terms** — any new domain words worth remembering

## Then

- If implementation is next: output a normal markdown plan headed `## Plan` with `Design notes: grilled: <one-line>` and wait for literal `GO`.
- If the user only wanted alignment: stop after the summary (no edits).
- Optional docs: if new terms matter and the user agrees (or the project already uses it), plan an update to root `CONTEXT.md` — list it on the pre-flight file list. Do not create `CONTEXT.md` by default for a one-off task; greenfield domain language that would otherwise stay undocumented is the exception.
- `CONTEXT.md` holds domain terms and pointers to hard decisions (short ADR links or bullets). Layout, conventions, and verify steps belong in `AGENTS.md`; stack and commands in `@project`. Keep them separate.

## Do not

- Turn every tiny typo fix into a grill.
- Mandatory TDD, issue-tracker triage, or multi-hour autonomy.
- Edit files during the grill itself unless the user already sent `GO` on a plan that includes `CONTEXT.md` / ADR notes.
