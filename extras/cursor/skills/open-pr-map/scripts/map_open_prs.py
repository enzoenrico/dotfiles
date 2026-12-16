#!/usr/bin/env python3
"""Fetch open PRs and compute stacks, file overlap, and mentions.

Prints JSON to stdout. Requires the GitHub CLI (`gh`) and an authenticated session.
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys

FILE_CAP = 100
OVERLAP_PATH_CAP = 8
BODY_CAP = 400
MAX_AREA_PRS = 3
MIN_AREA_DEPTH = 3

FILES_QUERY = """
query($owner: String!, $repo: String!, $number: Int!, $cursor: String) {
  repository(owner: $owner, name: $repo) {
    pullRequest(number: $number) {
      files(first: 100, after: $cursor) {
        pageInfo { hasNextPage endCursor }
        nodes { path }
      }
    }
  }
}
"""

QUERY = """
query($owner: String!, $repo: String!, $cursor: String) {
  repository(owner: $owner, name: $repo) {
    pullRequests(
      states: OPEN
      first: 50
      after: $cursor
      orderBy: { field: UPDATED_AT, direction: DESC }
    ) {
      pageInfo { hasNextPage endCursor }
      nodes {
        number
        title
        body
        isDraft
        url
        baseRefName
        headRefName
        additions
        deletions
        mergeable
        author { login }
        files(first: 100) {
          totalCount
          nodes { path }
        }
      }
    }
  }
}
"""


def gh(*args: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["gh", *args],
        capture_output=True,
        text=True,
    )


def fail(message: str, detail: str = "") -> None:
    sys.stderr.write(message.strip() + "\n")
    if detail.strip():
        sys.stderr.write(detail.strip() + "\n")
    sys.exit(1)


def repo_info(repo_flag: str | None) -> tuple[str, str, str]:
    args = ["repo", "view"]
    if repo_flag:
        args.append(repo_flag)
    args.append("--json")
    args.append("nameWithOwner,defaultBranchRef")
    result = gh(*args)
    if result.returncode != 0:
        fail("Could not resolve the GitHub repository.", result.stderr)
    payload = json.loads(result.stdout)
    name_with_owner = payload["nameWithOwner"]
    owner, repo = name_with_owner.split("/", 1)
    default_branch = (payload.get("defaultBranchRef") or {}).get("name") or "main"
    return owner, repo, default_branch


def fetch_pull_requests(owner: str, repo: str) -> list[dict]:
    cursor: str | None = None
    nodes: list[dict] = []
    while True:
        args = [
            "api",
            "graphql",
            "-f",
            f"query={QUERY}",
            "-F",
            f"owner={owner}",
            "-F",
            f"repo={repo}",
        ]
        if cursor:
            args.extend(["-F", f"cursor={cursor}"])
        else:
            args.extend(["-F", "cursor="])
        result = gh(*args)
        if result.returncode != 0:
            fail("Could not list open pull requests.", result.stderr)
        payload = json.loads(result.stdout)
        if payload.get("errors"):
            fail("GitHub GraphQL returned errors.", json.dumps(payload["errors"]))
        connection = payload["data"]["repository"]["pullRequests"]
        nodes.extend(connection["nodes"])
        if not connection["pageInfo"]["hasNextPage"]:
            break
        cursor = connection["pageInfo"]["endCursor"]
    return nodes


def truncate_body(body: str | None) -> str:
    text = (body or "").strip()
    if len(text) <= BODY_CAP:
        return text
    return text[: BODY_CAP - 1].rstrip() + "…"


def normalize(node: dict) -> dict:
    file_connection = node.get("files") or {}
    paths = [item["path"] for item in (file_connection.get("nodes") or []) if item.get("path")]
    total = file_connection.get("totalCount") or len(paths)
    author = node.get("author") or {}
    return {
        "number": node["number"],
        "title": node.get("title") or "",
        "body": truncate_body(node.get("body")),
        "url": node.get("url") or "",
        "author": author.get("login") or "",
        "isDraft": bool(node.get("isDraft")),
        "baseRefName": node.get("baseRefName") or "",
        "headRefName": node.get("headRefName") or "",
        "additions": node.get("additions") or 0,
        "deletions": node.get("deletions") or 0,
        "mergeable": node.get("mergeable") or "UNKNOWN",
        "files": paths,
        "filesTruncated": total > len(paths),
        "changedFileCount": total,
        "related": [],
    }


def parent_dir(path: str) -> str:
    if "/" not in path:
        return "(root)"
    return path.rsplit("/", 1)[0]


def dir_depth(path: str) -> int:
    if path == "(root)":
        return 0
    return path.count("/") + 1


def fill_truncated_files(owner: str, repo: str, prs: list[dict]) -> None:
    """Replace a capped file list with every path on the pull request."""
    for pr in prs:
        if not pr["filesTruncated"] or len(pr["files"]) < FILE_CAP:
            continue
        paths: list[str] = []
        cursor: str | None = None
        while True:
            args = [
                "api",
                "graphql",
                "-f",
                f"query={FILES_QUERY}",
                "-F",
                f"owner={owner}",
                "-F",
                f"repo={repo}",
                "-F",
                f"number={pr['number']}",
            ]
            if cursor:
                args.extend(["-F", f"cursor={cursor}"])
            else:
                args.extend(["-F", "cursor="])
            result = gh(*args)
            if result.returncode != 0:
                fail(
                    f"Could not list files for pull request #{pr['number']}.",
                    result.stderr,
                )
            payload = json.loads(result.stdout)
            if payload.get("errors"):
                fail(
                    f"GitHub GraphQL returned errors for #{pr['number']}.",
                    json.dumps(payload["errors"]),
                )
            connection = payload["data"]["repository"]["pullRequest"]["files"]
            paths.extend(
                item["path"] for item in connection["nodes"] if item.get("path")
            )
            if not connection["pageInfo"]["hasNextPage"]:
                break
            cursor = connection["pageInfo"]["endCursor"]
        pr["files"] = paths
        pr["changedFileCount"] = len(paths)
        pr["filesTruncated"] = False


def mention_numbers(text: str, open_numbers: set[int], self_number: int) -> list[int]:
    found: set[int] = set()
    for match in re.finditer(r"(?:pull/|#)(\d+)\b", text):
        number = int(match.group(1))
        if number != self_number and number in open_numbers:
            found.add(number)
    return sorted(found)


def cap_paths(paths: list[str]) -> dict:
    ordered = sorted(set(paths))
    shown = ordered[:OVERLAP_PATH_CAP]
    return {"paths": shown, "moreCount": max(0, len(ordered) - len(shown))}


def area_counts(pr: dict) -> dict[str, int]:
    counts: dict[str, int] = {}
    for path in pr["files"]:
        key = parent_dir(path)
        if dir_depth(key) < MIN_AREA_DEPTH:
            continue
        counts[key] = counts.get(key, 0) + 1
    return counts


def shared_areas(
    left: dict,
    right: dict,
    area_pr_count: dict[str, int],
) -> list[str]:
    left_counts = area_counts(left)
    right_counts = area_counts(right)
    smaller = min(len(left["files"]), len(right["files"])) or 1
    shared: list[str] = []
    for key in left_counts.keys() & right_counts.keys():
        if area_pr_count.get(key, 0) > MAX_AREA_PRS:
            continue
        if left_counts[key] / smaller >= 0.5 or right_counts[key] / smaller >= 0.5:
            shared.append(key)
    shared.sort(key=lambda key: -(left_counts[key] + right_counts[key]))
    return shared[:3]


def add_related(pr: dict, item: dict) -> None:
    pr["related"].append(item)


def relate(prs: list[dict], default_branch: str) -> None:
    by_number = {pr["number"]: pr for pr in prs}
    open_numbers = set(by_number)
    head_owners: dict[str, list[int]] = {}
    for pr in prs:
        head_owners.setdefault(pr["headRefName"], []).append(pr["number"])

    for pr in prs:
        text = f"{pr['title']}\n{pr['body']}"
        for number in mention_numbers(text, open_numbers, pr["number"]):
            add_related(pr, {"type": "mentions", "pr": number})

        owners = head_owners.get(pr["baseRefName"], [])
        parents = [number for number in owners if number != pr["number"]]
        if parents:
            for number in parents:
                add_related(pr, {"type": "stacked_on", "pr": number})
                add_related(
                    by_number[number],
                    {"type": "has_stacked", "pr": pr["number"]},
                )
        elif pr["baseRefName"] and pr["baseRefName"] != default_branch:
            add_related(
                pr,
                {"type": "based_on_branch", "branch": pr["baseRefName"]},
            )

        if pr["mergeable"] == "CONFLICTING":
            add_related(pr, {"type": "conflicts_with_base"})

    area_pr_count: dict[str, int] = {}
    for pr in prs:
        for key in area_counts(pr):
            area_pr_count[key] = area_pr_count.get(key, 0) + 1

    for index, left in enumerate(prs):
        left_files = set(left["files"])
        for right in prs[index + 1 :]:
            overlap = sorted(left_files & set(right["files"]))
            if overlap:
                capped = cap_paths(overlap)
                for pr, other in ((left, right), (right, left)):
                    add_related(
                        pr,
                        {
                            "type": "overlaps",
                            "pr": other["number"],
                            "paths": capped["paths"],
                            "moreCount": capped["moreCount"],
                        },
                    )
                continue
            areas = shared_areas(left, right, area_pr_count)
            if not areas:
                continue
            for pr, other in ((left, right), (right, left)):
                add_related(
                    pr,
                    {"type": "area_overlap", "pr": other["number"], "areas": areas},
                )


def for_output(pr: dict) -> dict:
    files = pr["files"]
    payload = {key: value for key, value in pr.items() if key != "files"}
    if not payload.get("filesTruncated"):
        payload.pop("filesTruncated", None)
    if len(files) <= OVERLAP_PATH_CAP:
        payload["files"] = files
        return payload

    counts: dict[str, int] = {}
    for path in files:
        key = parent_dir(path)
        counts[key] = counts.get(key, 0) + 1
    ranked = sorted(counts.items(), key=lambda item: (-item[1], item[0]))
    payload["directories"] = [
        {"path": path, "count": count} for path, count in ranked[:OVERLAP_PATH_CAP]
    ]
    payload["directoryMoreCount"] = max(0, len(ranked) - OVERLAP_PATH_CAP)
    return payload


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--repo",
        help="GitHub repository as owner/name. Defaults to the current directory.",
    )
    args = parser.parse_args()

    owner, repo, default_branch = repo_info(args.repo)
    prs = [normalize(node) for node in fetch_pull_requests(owner, repo)]
    prs.sort(key=lambda pr: pr["number"])
    fill_truncated_files(owner, repo, prs)
    relate(prs, default_branch)

    json.dump(
        {
            "repo": f"{owner}/{repo}",
            "defaultBranch": default_branch,
            "pullRequests": [for_output(pr) for pr in prs],
        },
        sys.stdout,
        indent=2,
    )
    sys.stdout.write("\n")


if __name__ == "__main__":
    main()
