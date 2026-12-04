# Submission templates

Copy this folder into a project as **`submission/`**, then fill the three files in order. Filenames keep the `1.` / `2.` / `3.` prefix so readers see reading order in the tree.

| # | File | Role |
|---|------|------|
| 1 | `1. Handover.md` | Newcomer map — run, architecture, **What We Changed**, where to edit, verify |
| 2 | `2. Reflection.md` | Judgment — thought process, hard/easy, **abandoned approaches**, Iteration Log |
| 3 | `3. Appendix.md` | Process — workflow notes and the changed-files list |

Auto-created: **no** (opt-in only). Use `/submission-init` or explicitly ask for submission/handover docs.

## Copy steps

```powershell
# from the project root
$Prime = (Get-Content "$env:USERPROFILE\.cursor-prime-manifest.json" -Raw | ConvertFrom-Json).repo
# If $Prime is empty (install older than v0.3.9) or missing, ask the user where the clone lives. Do not guess a machine-specific path.
New-Item -ItemType Directory -Force submission | Out-Null
Copy-Item "$Prime\payload\submission\1. Handover.md" "submission\"
Copy-Item "$Prime\payload\submission\2. Reflection.md" "submission\"
Copy-Item "$Prime\payload\submission\3. Appendix.md" "submission\"
```

You can copy `submission/` later when the agent scaffolds it.

## Language

- Chat with you: **Chinese**  
- `submission/*.md`, code, comments: **English**  
- Section headings: **Title Case**

## Grow as you work

All three files grow during the task. Keep Reflection **Iteration Log** (v1 MVP → later waves) updated after every verified wave. Log rejected approaches as soon as you switch. Security: deliver if the task requires it; otherwise note “considered” in §8.1. Performance: think always; ship small proven opts; defer big speculative work to §8.2. Changed files: list only what changed, and state **what specifically changed** (not the path alone). Keep inline why-comments.
