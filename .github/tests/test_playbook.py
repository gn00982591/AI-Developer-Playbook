import base64
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
from xml.etree import ElementTree
from zipfile import ZipFile


ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / ".github" / "scripts"))
import publish_releases as publisher


class ReleaseRecovery(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        previous = Path.cwd()
        os.chdir(temporary.name)
        self.addCleanup(os.chdir, previous)
        subprocess.run(["git", "init", "-q", "-b", "main"], check=True)
        self.git("config", "user.name", "Test maintainer")
        self.git("config", "user.email", "maintainer@example.invalid")
        self.changelog = "# Changelog\n\n## v0.40 - 2026-11-30\n\nBaseline\n"
        Path("CHANGELOG.md").write_text(self.changelog, encoding="utf-8")
        self.base = self.commit("Baseline")
        self.git("tag", "v0.40", self.base)
        self.inner = self.commit("First commit in a batch")
        self.skipped = self.commit("Last commit in the batch [skip ci]")
        self.merge = self.commit("Merge pull request #5")
        self.bot = self.commit(publisher.LOG_COMMIT, email=publisher.LOG_EMAIL)
        self.published = {}
        self.pushes = {self.skipped, self.merge, self.bot}
        self.created = []
        self.uploads = []
        self.fail_write = True

    @staticmethod
    def git(*args):
        return subprocess.check_output(["git", *args], text=True).strip()

    def commit(self, subject, email="maintainer@example.invalid"):
        Path("payload.bin").write_bytes(b"\0" + subject.encode())
        self.git("add", ".")
        self.git("commit", "-q", "--author", f"Test author <{email}>", "-m", subject)
        return self.git("rev-parse", "HEAD")

    def api(self, path, *, method="GET", data=None):
        if path == "git/refs" and method == "POST":
            self.git("tag", data["ref"].removeprefix("refs/tags/"), data["sha"])
        elif path == "releases" and method == "POST":
            tag = data["tag_name"]
            self.assertNotIn(tag, self.published)
            self.created.append((tag, data["target_commitish"]))
            release = dict(data, published_at="2026-11-30T04:00:00Z",
                           html_url=f"https://example.invalid/{tag}", assets=[])
            self.published[tag] = release
            return release
        elif path == "contents/CHANGELOG.md?ref=main":
            raw = self.changelog.encode("utf-8")
            return {"encoding": "base64", "sha": "initial", "size": len(raw),
                    "content": base64.b64encode(raw).decode("ascii")}
        elif path == "contents/CHANGELOG.md" and method == "PUT":
            if self.fail_write:
                raise RuntimeError("interrupted before changelog write")
            self.changelog = base64.b64decode(data["content"]).decode("utf-8")
            Path("CHANGELOG.md").write_text(self.changelog, encoding="utf-8")
        else:
            self.fail(f"Unexpected request: {method} {path}")

    def upload(self, sha, release, changelog, name, asset):
        tag = release["tag_name"]
        path = Path(name)
        log = publisher.changelog_through(changelog, tag)
        publisher.build_package(path, sha, log)
        with ZipFile(path) as archive:
            self.assertIsNone(archive.testzip())
            prefix = f"AI-Developer-Playbook-{tag}/"
            self.assertEqual(archive.namelist().count(prefix + "CHANGELOG.md"), 1)
            packaged = archive.read(prefix + "CHANGELOG.md").decode()
            headings = publisher.HEADING.findall(packaged)
            self.assertEqual(headings[0], tag)
            self.assertEqual(headings[-1], "v0.40")
            self.assertEqual(len(headings), len(set(headings)))
            self.assertTrue(all(publisher.version(v) <= publisher.version(tag) for v in headings))
            self.assertIn(release["body"], packaged)
            self.assertEqual(archive.read(prefix + "payload.bin"),
                             subprocess.check_output(["git", "show", f"{sha}:payload.bin"]))
        self.uploads.append((tag, asset["state"] if asset else None))
        release["assets"] = [{"name": name, "state": "uploaded", "size": path.stat().st_size,
                              "digest": "sha256:test", "label": "Verified sha256:test"}]

    def test_wrong_uploaded_digest_replaces_asset_before_verification(self):
        asset = {"state": "uploaded", "size": 5, "digest": "sha256:wrong"}
        with (patch.object(publisher, "build_package",
                           side_effect=lambda path, *_: path.write_bytes(b"expected")),
              patch.object(subprocess, "run", side_effect=RuntimeError("upload attempted")) as run):
            with self.assertRaisesRegex(RuntimeError, "upload attempted"):
                publisher.upload_package(self.base, {"tag_name": "v0.40"}, self.changelog,
                                         "package.zip", asset)
        args = run.call_args.args[0]
        self.assertEqual(args[:4], ["gh", "release", "upload", "v0.40"])
        self.assertIn("--clobber", args)

    def test_first_stable_release(self):
        self.assertEqual(publisher.next_tag(publisher.version("v0.100")), "v1.0")
        self.assertEqual(publisher.next_tag(publisher.version("v1.0")), "v1.1")

    def test_skipped_batch_merge_bot_and_partial_retry(self):
        real_output = publisher.output

        def read(*args):
            if args[:2] == ("gh", "api"):
                self.assertIn("/actions/workflows/release.yml/runs?", args[3])
                return self.merge + "\n"
            return real_output(*args)

        with (patch.object(publisher, "PUSH_CUTOVER", self.base),
              patch.dict(os.environ, {"GITHUB_EVENT_NAME": "schedule"}),
              patch.object(publisher, "output", side_effect=read),
              patch.object(publisher, "activity_heads", side_effect=lambda branch: self.pushes),
              patch.object(publisher, "published_releases", side_effect=lambda: dict(self.published)),
              patch.object(publisher, "api", side_effect=self.api),
              patch.object(publisher, "release_notes", side_effect=lambda tag, *args: "Notes for " + tag),
              patch.object(publisher, "upload_package", side_effect=self.upload)):
            with self.assertRaisesRegex(RuntimeError, "interrupted"):
                publisher.main()
            self.assertEqual(self.created, [("v1.0", self.skipped), ("v1.1", self.merge)])
            self.assertEqual(self.git("tag", "--points-at", self.inner), "")
            self.assertEqual(self.git("tag", "--points-at", self.bot), "")

            self.fail_write = False
            self.pushes.clear()  # The old push may no longer appear in the activity list.
            publisher.main()
            publisher.main()
            self.assertEqual(self.uploads, [("v1.0", None), ("v1.1", None)])
            self.assertEqual(publisher.HEADING.findall(self.changelog), ["v1.1", "v1.0", "v0.40"])
            self.published["v1.0"]["assets"][0].update(state="starter", size=0)
            publisher.main()
            self.assertEqual(self.uploads[-1], ("v1.0", "starter"))
            self.published["v1.1"]["assets"][0].pop("label")
            publisher.main()
            self.assertEqual(self.uploads[-1], ("v1.1", "uploaded"))
            publisher.main()
            self.assertEqual(len(self.uploads), 4)
            self.assertEqual(len(self.created), 2)


class ProgressTemplate(unittest.TestCase):
    def test_filter_covers_the_progress_table(self):
        with ZipFile(ROOT / "templates/project-progress.xlsx") as workbook:
            table = ElementTree.fromstring(workbook.read("xl/tables/table1.xml"))
        auto_filter = table.find("{*}autoFilter")
        self.assertIsNotNone(auto_filter)
        self.assertEqual(auto_filter.get("ref"), table.get("ref"))


class RepositoryInventory(unittest.TestCase):
    def test_structure_index_covers_tracked_files(self):
        tracked = subprocess.check_output(
            ["git", "ls-files", "-z"], cwd=ROOT
        ).decode("utf-8").split("\0")
        index = (ROOT / "docs/Repository_Structure.md").read_text(encoding="utf-8")
        links = set(re.findall(r"\]\(\.\./([^#)]+)\)", index))
        self.assertEqual(links, set(filter(None, tracked)))


class DirectStage(unittest.TestCase):
    def test_writes_use_the_same_verification_gate(self):
        doc = (ROOT / "docs/Workflow.md").read_text(encoding="utf-8")
        diagram = doc.split("```mermaid\n", 1)[1].split("```", 1)[0]
        edges = re.findall(r"^\s*(\w+)\s+-->\|([^|]+)\|\s+(\w+)", diagram, re.M)
        stage = [(label, target) for source, label, target in edges if source == "S"]
        self.assertEqual({source for source, _, target in edges if target == "S"}, {"DS", "DG"})
        self.assertIn(("DS", "apply 或 sql 含實作", "DG"), edges)
        self.assertTrue(any(source == "DG" and label.startswith("已齊") and target == "S" for source, label, target in edges))
        self.assertIn(("DG", "缺必要來源、決策或授權", "N"), edges)
        self.assertTrue(any("apply" in label and "sql" in label and target == "K" for label, target in stage))
        self.assertEqual([target for label, target in stage if "唯讀" in label], ["R"])
        self.assertFalse(any(target in {"M", "O"} for _, target in stage))
        verify_targets = {target for source, _, target in edges if source == "K"}
        self.assertEqual(verify_targets, {"R", "CONTRACT", "C", "RUNPENDING", "VERIFYBLOCK"})
        self.assertIn(("VERIFYBLOCK", "條件恢復且原驗收依據仍有效", "K"), edges)
        self.assertIn(("VERIFYBLOCK", "目標、範圍或契約需重新確認", "C"), edges)
        self.assertIn(("V", "交付複查結果", "M"), edges)


if __name__ == "__main__":
    unittest.main()
