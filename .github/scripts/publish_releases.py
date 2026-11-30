"""Publish formal Playbook versions, starting with v0.40, from the history of main."""

import os
import re
import subprocess
from pathlib import Path
from urllib.parse import urljoin


VERSION_HEADING = re.compile(r"^## (v\d+\.\d+(?:\.\d+)?) - \d{4}-\d{2}-\d{2}[ \t]*$", re.M)
FIRST_VERSION = (0, 40)


def output(*args):
    return subprocess.check_output(args, text=True, encoding="utf-8")


def sections(changelog):
    headings = list(VERSION_HEADING.finditer(changelog))
    notes = {}
    for index, heading in enumerate(headings):
        tag = heading[1]
        if tag in notes:
            raise ValueError(f"Duplicate version heading: {tag}")
        end = headings[index + 1].start() if index + 1 < len(headings) else len(changelog)
        notes[tag] = changelog[heading.end():end].strip()
    return notes


def version_number(tag):
    return tuple(int(part) for part in tag[1:].split("."))


def introducing_commit(tag):
    # First-parent history selects the merge into main when a version came through a PR.
    matches = output(
        "git", "log", "--first-parent", "--diff-merges=first-parent", "--reverse",
        "--format=%H", "-G" + r"^## " + re.escape(tag) + r" - [0-9]{4}-[0-9]{2}-[0-9]{2}",
        "HEAD", "--", "CHANGELOG.md",
    ).splitlines()
    if not matches:
        raise ValueError(f"Cannot locate the version commit for {tag}")
    return matches[0]


def main():
    repo = os.environ["GITHUB_REPOSITORY"]
    versions = sections(Path("CHANGELOG.md").read_text(encoding="utf-8"))
    tags = sorted((tag for tag in versions if version_number(tag) >= FIRST_VERSION), key=version_number)
    if not tags:
        raise ValueError("CHANGELOG.md contains no formal version starting at v0.40")

    published = set(output(
        "gh", "api", "--paginate", f"repos/{repo}/releases?per_page=100",
        "--jq", ".[] | select(.draft == false and .prerelease == false) | .tag_name",
    ).splitlines())

    for tag in tags:
        if tag in published:
            print(f"{tag} is already published", flush=True)
            continue

        commit = introducing_commit(tag)
        notes = sections(output("git", "show", f"{commit}:CHANGELOG.md"))[tag]
        if not notes:
            raise ValueError(f"No release notes for {tag} at {commit}")
        base = f"{os.environ['GITHUB_SERVER_URL']}/{repo}/blob/{commit}/CHANGELOG.md"
        # File links in a release must open the same revision as the tagged changelog.
        notes = re.sub(r"(\]\()([^\s<>()]+)(\))",
                       lambda m: m[1] + urljoin(base, m[2]) + m[3], notes)

        ref = f"refs/tags/{tag}"
        if output("git", "tag", "--list", tag).strip():
            if output("git", "rev-parse", ref + "^{commit}").strip() != commit:
                raise ValueError(f"Existing tag {tag} points to a different commit than {commit}")
        else:
            subprocess.run(
                ["gh", "api", "--method", "POST", f"repos/{repo}/git/refs", "--silent",
                 "-f", f"ref={ref}", "-f", f"sha={commit}"], check=True,
            )

        print(f"Publishing {tag} at {commit}", flush=True)
        subprocess.run(
            ["gh", "release", "create", tag, "--repo", repo, "--verify-tag", "--title", tag,
             "--notes-file", "-", "--latest=" + ("true" if tag == tags[-1] else "false")],
            input=notes + "\n", text=True, encoding="utf-8", check=True,
        )


if __name__ == "__main__":
    main()
