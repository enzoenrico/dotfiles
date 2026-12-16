---
name: where
description: >-
  Show where something is implemented (files, symbols, and line ranges) and
  visualize how that code relates to the rest of the system. Use when the user
  asks where something is implemented, which file or lines do it, how a flow
  connects, or runs /where.
disable-model-invocation: true
---

# Where

show where something is implemented and create a /visualize of how it relates to the system

## Locate

Search the code that actually performs the behavior. Lead with those files and line ranges.

- Cite the function or block that does the work, plus the entry that reaches it (route, screen, job, handler).
- Name symbols and paths as they exist. Quote a short region only when the lines are the answer.
- Say when a path the question assumes does not exist (no email, no job, no write) only if the search shows that.

## Relate

Trace only edges the code has: caller, data in, data out, and the next system (UI, API, store, external service). Stop at the boundary. Do not invent steps.

## Visualize

Read and follow `~/.cursor/skills-cursor/visualize/SKILL.md`, including every reference it requires for the chosen route.

The diagram answers how this implementation relates to the system. Use the real entry, the implementing symbol, and the downstream systems found above. Prefer Mermaid for that static path. Use inline HTML only when the visualize skill routes there.