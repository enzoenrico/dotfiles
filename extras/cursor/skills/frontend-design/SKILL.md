---
name: frontend-design
description: >-
  Produces distinctive, production-grade web UI (components, pages, apps) with
  bold aesthetic direction, refined typography, motion, and layout. Use when
  building or redesigning HTML/CSS/JS, React, Vue, or other frontend
  interfaces, landing pages, dashboards, or when the user asks for
  high-quality, non-generic visual design, motion, or theming.
---

# Frontend design (Anthropic / Cursor)

Adapted from [claude-code `plugins/frontend-design`](https://github.com/anthropics/claude-code/tree/main/plugins/frontend-design). For deeper prompt patterns, see the [Frontend Aesthetics Cookbook](https://github.com/anthropics/claude-cookbooks/blob/main/coding/prompting_for_frontend_aesthetics.ipynb).

This skill guides creation of distinctive, production-grade **web** frontends that avoid generic “AI slop” aesthetics. Implement real working code with strong attention to aesthetic details and creative choices. If a project also defines stack-specific skills (e.g. SwiftUI), align tokens and components with the repo in addition to the guidance below.

The user may specify a component, page, app, or interface, plus purpose, audience, or technical constraints.

## Design thinking

Before coding, understand the context and commit to a **bold** aesthetic direction:

- **Purpose**: What problem does this interface solve? Who uses it?
- **Tone**: Pick a clear direction: brutally minimal, maximalist chaos, retro-futuristic, organic/natural, luxury/refined, playful/toy-like, editorial/magazine, brutalist/raw, art deco/geometric, soft/pastel, industrial/utilitarian, etc. Use these as inspiration, then commit to one coherent direction.
- **Constraints**: Framework, performance, accessibility, browser targets.
- **Differentiation**: What makes the result **unforgettable**? What is the one thing someone will remember?

**Critical**: Choose a clear conceptual direction and execute it with intention. Both bold maximalism and refined minimalism work; the key is intentionality, not intensity.

Then implement working code (HTML/CSS/JS, React, Vue, etc.) that is:

- Production-grade and functional
- Visually striking and memorable
- Cohesive with a clear aesthetic point of view
- Refined in typography, color, motion, and layout

## Frontend aesthetics guidelines

Focus on:

- **Typography**: Prefer beautiful, unique, characterful type. Avoid overused “safe” web stacks as the whole solution; pair a distinctive display or headline face with a refined body font when appropriate.
- **Color and theme**: Commit to a cohesive palette. Use CSS variables (or the project’s theming) for consistency. Dominant colors with sharp accents often beat timid, evenly distributed palettes.
- **Motion**: Use animation for feedback and story. Prefer CSS-only where it keeps bundles small; use a motion library (e.g. Motion for React) when the stack already includes it. Favor a few high-impact moments—e.g. one orchestrated page load with staggered `animation-delay`—over random micro-motions everywhere. Use scroll- and hover-driven surprises where they support the idea.
- **Spatial composition**: Unexpected layouts, asymmetry, overlap, diagonal flow, grid-breaking elements, generous negative space **or** controlled density—match the chosen tone.
- **Backgrounds and details**: Add atmosphere, not flat defaults where the design calls for it: gradient meshes, noise, patterns, layered transparency, strong shadows, borders, custom cursors, grain—**when** they fit the direction.

**Avoid** converging on the same “default AI UI” look: interchangeable sans fonts only, purple-on-white gradient clichés, cookie-cutter cards and hero patterns, and designs that could belong to any product. Vary light/dark, type, and layout between tasks; do not reuse the same trendy font across unrelated requests.

**Important**: Match implementation depth to the vision. Maximalist designs need richer structure, animation, and effects. Minimalist or editorial designs need restraint, spacing, and typographic precision.

The agent is capable of strong creative work here—commit to a single distinctive vision and carry it through.
