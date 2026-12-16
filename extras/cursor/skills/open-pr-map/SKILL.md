---
name: open-pr-map
description: >-
  Maps every open pull request in a GitHub repository: a one-line summary of
  what each PR does, the files and areas it touches, and how the PRs relate
  (stacks, file overlap, mentions, independent work). Use when the user asks
  to check, list, map, or compare open PRs, see what open pull requests
  change, or understand how open pull requests relate to each other.
---

# Open PR map

## Workflow

1. Resolve the repository. Use the current git repo unless the user names `owner/name` or a GitHub URL.
2. Run the mapper from the repo root. It prints JSON. Do not refetch PR data when the script succeeds.

```bash
python3 ~/.cursor/skills/open-pr-map/scripts/map_open_prs.py
```

With an explicit repo:

```bash
python3 ~/.cursor/skills/open-pr-map/scripts/map_open_prs.py --repo owner/name
```

3. If the script fails, report the error. Do not invent pull requests.
4. If `pullRequests` is empty, reply: "No open pull requests in `{repo}`." Stop.
5. Write the table from the JSON only. Relationships come from each PR's `related` array.

## What each field means

| `related.type` | Meaning |
| --- | --- |
| `stacked_on` | This PR's base branch is the other PR's head branch |
| `has_stacked` | Another open PR is based on this PR's head branch |
| `based_on_branch` | Base is not the default branch and no open PR owns that head |
| `overlaps` | Both PRs change the same file paths (`paths`, plus `moreCount` if truncated) |
| `area_overlap` | No shared files; both concentrate changes in the same directories (`areas`) |
| `mentions` | Title or body links the other open PR (`#N` or `pull/N`) |
| `conflicts_with_base` | GitHub reports this PR conflicts with its base |

`files` is present when the PR changes 8 paths or fewer. Wider PRs have `directories` (`path` and `count`) instead, plus `directoryMoreCount` when the directory list is capped. `filesTruncated: true` means the path list is still incomplete; say so.

## Table

Sort by PR number. One row per open PR.

| PR | What it does | What it touches | Relationship |
| --- | --- | --- | --- |
| [#12](url) | One sentence on the behavior change. | Paths or areas | How it relates to the other open PRs |

**PR column.** Link the number with `url`. Append `draft` when `isDraft` is true.

**What it does.** One sentence, present tense, about the behavior change. Use the title, the body excerpt, and the paths. Do not paste the title or body. Attribute work to the linked PR, not to a guessed person.

**What it touches.**

- When `files` is present: list those paths, comma-separated.
- When `directories` is present: list `path` (count), and if `directoryMoreCount` > 0 append `+N directories`. Name a file only when a relationship cites it.
- Include `+N / -N` only when the size changes how to read the PR (large or tiny).

**Relationship column.**

- No `related` entries, and `baseRefName` is `defaultBranch`: `Independent`.
- Otherwise one clause per related PR, in this order: stacked, file overlap, area overlap, mentions, base conflict, foreign base branch.
- File overlap names the shared paths from `paths`. If `moreCount` > 0, append `+N more`.
- Area overlap names the directories, and states there is no shared file.
- A PR may have several clauses. Join them with semicolons.

Examples of the relationship cell:

- `Independent`
- `Stacked on #12`
- `Overlaps #18 in backend/src/auth/session.ts, backend/src/auth/tokens.ts`
- `Same area as #9 (frontend/src/billing/); no shared files`
- `Mentions #7`
- `Conflicts with its base`
- `Based on feat/billing; no open PR for that branch`

## How they connect

After the table, add this section only when at least one PR is not independent.

Write the connections the table cannot show in one cell:

- **Stacks.** A chain in base order: `#12 → #18 → #21` means #18 is stacked on #12 and #21 is stacked on #18.
- **Overlap clusters.** PRs linked by `overlaps`, listing the shared paths once.
- **Mentions.** Which PR references which.

Skip any bullet that has no items. Do not add recommendations unless the user asks what to merge first.

## Guardrails

- Every relationship in the answer must appear in the JSON. Do not infer overlap from titles.
- Do not claim merge conflicts between two PRs. `conflicts_with_base` is only against that PR's base.
- Keep path lists short. The table is the deliverable, not a dump of diffs.
