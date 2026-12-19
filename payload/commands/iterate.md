# Iterate (fix until verify passes)

Run a **light loop** in this session: EXECUTE → VERIFY → ITERATE until the plan's hard gate passes or max iterations is reached.

Requires an active plan with verify command(s) and user `GO` already given. If not, say so and run `/plan` first.

Do NOT start unattended automation, cron, or overnight runs unless the user says so in that request.

## Protocol

Read **Max iterations** from the plan (default **8**). Count iterations in chat; write `progress.md` **Loop State** only at the cap or before pausing mid-task.

Each iteration:

1. **EXECUTE** — fix the **single highest-impact** failure from the last verify (smallest surgical change).
2. **VERIFY** — run **all** verify commands from the plan; paste full transcript per Verify Receipt.
3. **DECIDE** —
   - All PASS → print `LOOP DONE`, proceed to Delta Report.
   - Any FAIL and iteration < max → print `ITERATING (n/max)`, go to step 1.
   - Any FAIL and iteration ≥ max → print `LOOP CAP`, summarize changes, remaining failures, suggest re-plan or manual fix. In `progress.md` Loop State record the task, what was asked, and the check that failed.

## Rules

- One failure per iteration unless the plan explicitly allows batch fixes.
- A failing check is fixed in the work, not by editing the check so it passes. If the check looks wrong, stop and say so.
- If the **same failure** shows up again, add a check that would have caught it (test, lint, types, or one line in `AGENTS.md`) before another chat reminder. Change structure when that makes the wrong path harder. First occurrence: still the smallest fix, then re-verify.
- The same approach failing a second time means the next pass changes the approach and names the class of failure. Do not patch that approach again.
- On a later pass, re-run every verify command and review only the diff since the previous pass. Do not re-report a finding already accepted or rejected. The Delta Report still covers the whole change.
- A pre-existing issue this change did not introduce is not a failure of this change.
- Do not expand pre-flight file list without STOP and explain.
- No soft self-grade (1–10 rubrics) as sole proof when a hard gate exists.
- Credit guard: context grows each pass — stay surgical.

## Loop worthiness

If the plan marked loop worthiness FAIL on any of the four checks, iterate only when the user sent `/iterate`. Otherwise report the first failing verify and stop.
