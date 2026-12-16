#!/usr/bin/env python3
"""Sync all Cursor skills into OpenCode global skills directory."""

from __future__ import annotations

import json
import re
import shutil
import sys
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path

HOME = Path.home()
OPENCODE_SKILLS = HOME / ".config/opencode/skills"
MANIFEST = HOME / ".config/opencode/cursor-skills-sync-manifest.json"

# Higher priority first — first writer wins on duplicate skill names.
DEFAULT_SOURCES: list[tuple[str, Path]] = [
    ("cursor-user", HOME / ".cursor/skills"),
    ("cursor-builtin", HOME / ".cursor/skills-cursor"),
    ("agents", HOME / ".agents/skills"),
    ("cursor-plugins", HOME / ".cursor/plugins"),
]

EXTRA_SOURCES_FILE = HOME / ".config/opencode/cursor-skills-extra-sources.txt"

NAME_RE = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")


@dataclass
class SkillEntry:
    name: str
    source: str
    source_label: str
    skill_dir: Path


def parse_skill_name(skill_md: Path) -> str | None:
    text = skill_md.read_text(encoding="utf-8", errors="replace")
    if not text.startswith("---"):
        return skill_md.parent.name

    parts = text.split("---", 2)
    if len(parts) < 3:
        return skill_md.parent.name

    for line in parts[1].splitlines():
        stripped = line.strip()
        if stripped.startswith("name:"):
            return stripped.split(":", 1)[1].strip().strip("\"'")

    return skill_md.parent.name


def load_sources() -> list[tuple[str, Path]]:
    sources = list(DEFAULT_SOURCES)
    if EXTRA_SOURCES_FILE.exists():
        for line in EXTRA_SOURCES_FILE.read_text(encoding="utf-8").splitlines():
            path = line.strip()
            if not path or path.startswith("#"):
                continue
            expanded = Path(path).expanduser()
            sources.append(("extra", expanded))
    return sources


def discover_skills() -> list[SkillEntry]:
    entries: list[SkillEntry] = []
    for label, root in load_sources():
        if not root.exists():
            continue
        for skill_md in root.rglob("SKILL.md"):
            name = parse_skill_name(skill_md)
            if not name:
                continue
            if not NAME_RE.match(name) or len(name) > 64:
                print(f"skip invalid name '{name}' at {skill_md}", file=sys.stderr)
                continue
            entries.append(
                SkillEntry(
                    name=name,
                    source=str(skill_md.parent),
                    source_label=label,
                    skill_dir=skill_md.parent,
                )
            )
    return entries


def sync(entries: list[SkillEntry]) -> dict:
    OPENCODE_SKILLS.mkdir(parents=True, exist_ok=True)

    claimed: set[str] = set()
    synced: list[dict] = []
    skipped: list[dict] = []

    for entry in entries:
        dest = OPENCODE_SKILLS / entry.name
        if entry.name in claimed:
            skipped.append(
                {
                    "name": entry.name,
                    "reason": "duplicate",
                    "source": entry.source,
                    "source_label": entry.source_label,
                }
            )
            continue

        if dest.exists() or dest.is_symlink():
            if dest.is_symlink():
                dest.unlink()
            elif dest.is_dir():
                shutil.rmtree(dest)
            else:
                dest.unlink()

        dest.symlink_to(entry.skill_dir, target_is_directory=True)
        claimed.add(entry.name)
        synced.append(
            {
                "name": entry.name,
                "source": entry.source,
                "source_label": entry.source_label,
                "dest": str(dest),
            }
        )

    manifest = {
        "synced_at": datetime.now(timezone.utc).isoformat(),
        "total_discovered": len(entries),
        "synced_count": len(synced),
        "skipped_count": len(skipped),
        "synced": synced,
        "skipped": skipped,
    }
    MANIFEST.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def main() -> int:
    entries = discover_skills()
    manifest = sync(entries)
    print(
        f"Synced {manifest['synced_count']} skills to {OPENCODE_SKILLS} "
        f"(skipped {manifest['skipped_count']} duplicates)"
    )
    print(f"Manifest: {MANIFEST}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
