# Humanize text

Read the skill at ~/.cursor/skills/humanizer/SKILL.md and follow it exactly.

The user will provide text inline, reference a file, or highlight text in the editor. If nothing is provided, ask them to paste the text or point to a file.

Default mode: rewrite. Default voice: infer from the text's register.

Supported options the user may specify:
- `--mode detect` — scan and report AI patterns without rewriting
- `--mode edit` — apply targeted in-place edits to a file
- `--voice casual|professional|technical|warm|blunt` — set voice profile
- `--aggressive` — heavier rewrite, shorter sentences, more personality
