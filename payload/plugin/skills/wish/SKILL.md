---
name: wish
description: Use when the user asks to polish a whole project, rethink the approach, or find every edge and hole, or says 全面打磨, 重新审视整个方案, 把这个项目重新看一遍, 找出所有边界和漏洞. Read only. Report with evidence, then wait.
---

# Wish (read-only audit)

The user wants the whole project reconsidered, not one task done. Do not edit files in this pass.

1. Read enough of the project to ground every claim. Measure before you talk about speed or size.
2. Report, with evidence for each item:
   - Bugs and edge cases. Each one has a reproduction, or is marked unconfirmed.
   - A rethink of the approach, citing the docs or code it rests on.
   - Performance and size only where you measured them, plus the ceiling.
   - A candidate change list. Each item names its verify command.
3. Stop. The user picks which items to do. Start edits only after a markdown plan headed `## Plan` and their `GO`.
