---
name: ats-evaluator
description: Evaluate resume PDFs with the interviewstreet/hiring-agent scoring pipeline and summarize ATS-style strengths, risks, evidence, and improvement steps. Use when the user asks to score, evaluate, audit, or improve a resume for ATS, hiring-agent, recruiter screening, or job application readiness.
---

# ATS Evaluator

## Purpose

Use `interviewstreet/hiring-agent` as the primary evaluation program for resume scoring. The tool parses a resume PDF, enriches GitHub signals when available, and produces category scores, evidence, bonuses, deductions, and explanations.

Treat the output as an explainable screening signal, not a final hiring decision.

## Inputs

Before running an evaluation, confirm:

- Resume path, preferably a PDF. The program expects `*.pdf`.
- Optional job description or target role. The program does not accept a job description directly, so use it only for your supplemental analysis.
- Preferred LLM provider if not already configured: `ollama` for local evaluation, or `gemini` when the user has an API key.

If the resume is not a PDF, ask for a PDF or get explicit approval before converting it.

## Setup

Use a local tool clone outside the project unless the user asks otherwise:

```bash
mkdir -p ~/.cache/cursor
cd ~/.cache/cursor
git clone https://github.com/interviewstreet/hiring-agent.git
cd hiring-agent
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
```

Configure one provider:

```bash
# Local
LLM_PROVIDER=ollama
DEFAULT_MODEL=gemma3:4b

For Ollama, ensure the model is available:

```bash
ollama pull gemma3:4b
```

`GITHUB_TOKEN` is optional and improves GitHub API rate limits. Never print or expose API keys or tokens.

## Evaluation Workflow

1. Check whether `~/.cache/cursor/hiring-agent` already exists. If it does, reuse it and pull updates only with user approval.
2. Activate the virtual environment.
3. Ensure `.env` has a usable provider configuration. If credentials or local models are missing, stop and ask the user.
4. Run:

```bash
python score.py /absolute/path/to/resume.pdf
```

5. Capture stdout. If `DEVELOPMENT_MODE=True`, also inspect `resume_evaluations.csv` for the appended row when useful.
6. Do not copy caches, CSVs, or cloned tool files into the user's project unless asked.

## Reporting Format

Report in concise sections:

```markdown
## ATS Evaluation

Overall: [score or verdict from hiring-agent]

Key strengths:
- [evidence-backed strength]

Risks and deductions:
- [issue, evidence, likely impact]

Recommended edits:
- [specific resume change]

Notes:
- [tool/provider limitations, missing GitHub data, parsing caveats]
```

When a job description is provided, add a short "Target Role Fit" section using your own analysis, clearly separate from the hiring-agent score.

## Quality Rules

- Ground every claim in tool output, resume text, or the supplied job description.
- Prefer specific edit suggestions over generic resume advice.
- Call out parsing failures, missing sections, missing GitHub profile, or provider errors.
- Avoid protected-class assumptions or demographic inference.
- Do not present the score as an official ATS result unless the user supplied the actual ATS criteria.
