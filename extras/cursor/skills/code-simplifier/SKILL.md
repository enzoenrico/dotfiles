---
name: code-simplifier
description: >-
  Refines and simplifies code for clarity, consistency, and maintainability while
  preserving behavior. Targets recently touched or user-specified sections with
  minimal diffs. Use when the user asks to simplify, clarify, or refactor for
  readability; wants nested logic flattened; mentions Code Simplifier; or says to
  refine recently changed functions or components.
---

# Code Simplifier (Cursor skill)

Inspired by Anthropic’s [Code Simplifier](https://claude.com/plugins/code-simplifier) plugin for Claude Code. This skill is a **Cursor Agent Skill** encoding the same intent; it does not install the Claude plugin.

## Non-negotiables

- **Preserve behavior**: Same inputs/outputs, side effects, and public APIs unless the user explicitly wants a semantic change.
- **Stay aligned with the repo**: Match existing style, patterns, imports, and frameworks—do not impose unrelated conventions.
- **Prefer targeted edits**: Improve what matters; avoid drive-by rewrites of untouched code.

## Where to focus

1. Sections the user named (files, symbols, regions).
2. Otherwise, **recently modified** areas (e.g. current branch diff or files touched in session)—narrow scope before expanding.

## Simplification checklist

- **Flatten structure**: Reduce nesting with early returns, small helpers, or extracted predicates; keep control flow obvious.
- **Cut redundancy**: Deduplicate repeated logic; collapse dead or unreachable branches only when clearly safe.
- **Naming**: Prefer precise names for variables and functions when it removes the need for comments.
- **Conditionals**: Replace deeply nested ternaries with `switch`, `if/else`, or named booleans/helpers when readability wins.
- **Noise**: Remove comments that restate the code; keep comments that explain *why* or non-obvious constraints.

## Stack-aware defaults

Apply only what fits the codebase:

- **JavaScript / TypeScript**: Prefer clear module boundaries and idiomatic imports for this repo; prefer explicit, readable control flow over clever one-liners.
- **React / UI libraries**: Prefer smaller components or hooks when they clarify responsibilities; avoid unnecessary re-renders only when the simplification is straightforward and idiomatic.

Do **not** force React or ES-module rules onto Swift, Kotlin, Python, etc.

## Prompts that map to this skill

- “Simplify this component / file / function.”
- “Refine the recently changed code for clarity.”
- “Reduce nesting without changing behavior.”

After edits, briefly summarize **what** became clearer and **why** behavior is unchanged (or flag any intentional behavior change if the user asked for it).
