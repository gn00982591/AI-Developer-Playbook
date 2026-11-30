"""Publish one Playbook release per push to main, including PR merges."""

import base64
import json
import os
import re
import subprocess
import sys
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo


REPO = os.environ["GITHUB_REPOSITORY"]
# Existing releases through v0.40 used changelog headings. Start counting pushes after this main tip.
PUSH_CUTOVER = "826e92b4c4e480669cb29b6b3b11303e9ee1dbc9"
BASE_TAG = "v0.40"
TAG = re.compile(r"v(\d+)\.(\d+)(?:\.(\d+))?")
HEADING = re.compile(r"^## (v\d+\.\d+(?:\.\d+)?) - \d{4}-\d{2}-\d{2}[ \t]*$", re.M)
LOG_COMMIT = "Record published Playbook versions [release-log]"


def output(*args):
    return subprocess.check_output(args, text=True, encoding="utf-8")


def api(path, *, method="GET", data=None):
    args = ["gh", "api", "--method", method, f"repos/{REPO}/{path}"]
    if data is not None:
        args.extend(["--input", "-"])
    result = subprocess.run(args, input=json.dumps(data) if data is not None else None,
                            capture_output=True, text=True, encoding="utf-8", check=True)
    return json.loads(result.stdout)


def version(tag):
    return tuple(int(part) for part in TAG.fullmatch(tag).groups("0"))


def version_tags():
    by_commit = {}
    refs = output("git", "for-each-ref", "--sort=version:refname",
                  "--format=%(refname:strip=2) %(objectname) %(*objectname)", "refs/tags")
    for line in refs.splitlines():
        tag, *objects = line.split()
        if TAG.fullmatch(tag):
            by_commit[objects[-1]] = tag  # Peel annotated tags as well as lightweight tags.
    return by_commit


def push_heads():
    # A single push may contain several commits. Only the final SHA of each push gets a version.
    path = f"repos/{REPO}/actions/workflows/release.yml/runs?branch=main&event=push&per_page=100"
    heads = set(output("gh", "api", "--paginate", path, "--jq", ".workflow_runs[].head_sha").splitlines())
    if os.environ["GITHUB_EVENT_NAME"] == "push":
        heads.add(os.environ["GITHUB_SHA"])
    return heads


def release_title(tag):
    return f"AI-Developer-Playbook {tag}"


def sync_release_titles():
    """Update version-only titles and return the tags of published releases."""
    published = set()
    page = 1
    while True:
        releases = api(f"releases?per_page=100&page={page}")
        for release in releases:
            if release["draft"] or release["prerelease"]:
                continue
            tag = release["tag_name"]
            published.add(tag)
            if TAG.fullmatch(tag) and release["name"] in (None, "", tag):
                title = release_title(tag)
                api(f"releases/{release['id']}", method="PATCH", data={"name": title})
                print(f"Updated release title to {title}", flush=True)
        if len(releases) < 100:
            return published
        page += 1


def release_notes(tag, sha, previous_tag, previous_sha):
    generated = api("releases/generate-notes", method="POST", data={
        "tag_name": tag, "target_commitish": sha, "previous_tag_name": previous_tag,
    })["body"].strip()
    pulls = set(re.findall(r"/pull/(\d+)\b", generated))
    commits = output("git", "log", "--first-parent", "--reverse", "--format=%H%x09%an%x09%s",
                     f"{previous_sha}..{sha}")
    direct = []
    for line in commits.splitlines():
        commit, author, subject = line.split("\t", 2)
        if author == "github-actions[bot]" and subject == LOG_COMMIT:
            continue
        pull = re.search(r"^Merge pull request #(\d+)\b|\(#(\d+)\)$", subject)
        if pull and (pull[1] or pull[2]) in pulls:
            continue
        url = f"{os.environ['GITHUB_SERVER_URL']}/{REPO}/commit/{commit}"
        direct.append(f"- {subject} ([{commit[:7]}]({url}))")
    if direct:
        return "### 變更提交\n\n" + "\n".join(direct) + "\n\n" + generated
    return generated


def add_entry(text, release):
    tag = release["tag_name"]
    headings = list(HEADING.finditer(text))
    if any(match[1] == tag for match in headings):
        return text
    insert_at = next((m.start() for m in headings if version(m[1]) < version(tag)), len(text))
    date = datetime.fromisoformat(release["published_at"].replace("Z", "+00:00"))
    date = date.astimezone(ZoneInfo("Asia/Taipei")).date()
    section = f"## {tag} - {date}\n\n{release['body'].strip()}\n\n[GitHub Release]({release['html_url']})\n\n"
    return text[:insert_at] + section + text[insert_at:]


def record_releases(releases):
    path = "contents/CHANGELOG.md"
    for attempt in range(3):
        file = api(path + "?ref=main")
        blob = file if file["encoding"] == "base64" else api(f"git/blobs/{file['sha']}")
        raw = base64.b64decode(blob["content"])
        if len(raw) != file["size"]:
            raise ValueError("Incomplete CHANGELOG.md response from GitHub")
        original = raw.decode("utf-8")
        text = original
        for release in releases:
            text = add_entry(text, release)
        if text == original:
            return
        try:
            api(path, method="PUT", data={
                "branch": "main", "sha": file["sha"], "message": LOG_COMMIT,
                "content": base64.b64encode(text.encode("utf-8")).decode("ascii"),
            })
            return
        except subprocess.CalledProcessError as error:
            if attempt == 2 or "HTTP 409" not in (error.stderr or ""):
                raise
            # A concurrent edit won. Re-read main and insert only the still-missing entries.


def main():
    subprocess.run(["git", "merge-base", "--is-ancestor", PUSH_CUTOVER, "HEAD"], check=True)
    history = output("git", "rev-list", "--first-parent", "--reverse", f"{PUSH_CUTOVER}..HEAD").splitlines()
    heads = push_heads()
    tags = version_tags()
    highest = max(map(version, tags.values()))
    previous_tag = BASE_TAG
    previous_sha = output("git", "rev-parse", BASE_TAG + "^{commit}").strip()
    published = sync_release_titles()
    logged = set(HEADING.findall(Path("CHANGELOG.md").read_text(encoding="utf-8")))
    latest_position = max((i for i, sha in enumerate(history) if tags.get(sha) in published), default=-1)
    pending_entries = []

    for position, sha in enumerate(history):
        tag = tags.get(sha)
        if sha not in heads or (tag in published and tag in logged):
            if tag in published:
                previous_tag, previous_sha = tag, sha
            continue

        if not tag:
            tag = f"v{highest[0]}.{highest[1] + 1}"
            highest = version(tag)
            # Reserve the version on the exact push target, so retries reuse it after a partial failure.
            api("git/refs", method="POST", data={"ref": f"refs/tags/{tag}", "sha": sha})

        if tag in published:
            release = api(f"releases/tags/{tag}")
        else:
            notes = release_notes(tag, sha, previous_tag, previous_sha)
            release = api("releases", method="POST", data={
                "tag_name": tag, "target_commitish": sha, "name": release_title(tag), "body": notes,
                "draft": False, "prerelease": False, "make_latest": "true" if position >= latest_position else "false",
            })
            published.add(tag)
            latest_position = max(position, latest_position)
            print(f"Published {tag} for {sha}: {release['html_url']}", flush=True)
        pending_entries.append(release)
        previous_tag, previous_sha = tag, sha

    if pending_entries:
        record_releases(pending_entries)
    else:
        print("All main pushes are already published and recorded.")


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as error:
        if error.stderr:
            print(error.stderr, file=sys.stderr)
        raise
