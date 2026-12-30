"""G19. Synthetic, process-local fixtures only. No deployment entry point."""
import hashlib
import re
from pathlib import Path
import sqlite3
import tempfile
import unittest


class Rows(unittest.TestCase):
    def setUp(self):
        self.db = sqlite3.connect(":memory:")
        self.addCleanup(self.db.close)
        self.db.executescript("""
            PRAGMA foreign_keys = ON;
            CREATE TABLE item(id INTEGER PRIMARY KEY, label TEXT, revision INTEGER);
            CREATE TABLE ref(item_id INTEGER REFERENCES item(id));
            INSERT INTO item VALUES (1,'original',1), (2,'untouched',1);
        """)
        self.before = self.rows()

    def rows(self):
        return self.db.execute("SELECT * FROM item ORDER BY id").fetchall()

    def change(self, sql, args):
        with self.db:
            if self.db.execute(sql, args).rowcount != 1:
                raise ValueError("unexpected affected rows")

    def edit(self):
        self.change("UPDATE item SET label=?, revision=? WHERE id=? AND label=? AND revision=?",
                    ("changed", 2, 1, "original", 1))

    def undo_edit(self):
        self.change("UPDATE item SET label=?, revision=? WHERE id=? AND label=? AND revision=?",
                    ("original", 1, 1, "changed", 2))

    def undo_insert(self):
        self.change("DELETE FROM item WHERE id=? AND label=? AND revision=?", (3, "new", 1))

    def test_insert(self):
        self.change("INSERT INTO item VALUES (?,?,?)", (3, "new", 1))
        self.assertEqual(self.rows(), self.before + [(3, "new", 1)])
        self.undo_insert()
        self.assertEqual(self.rows(), self.before)

    def test_dependency_blocks_delete(self):
        self.change("INSERT INTO item VALUES (?,?,?)", (3, "new", 1))
        self.change("INSERT INTO ref VALUES (?)", (3,))
        with self.assertRaises(sqlite3.IntegrityError):
            self.undo_insert()
        self.assertEqual(self.rows(), self.before + [(3, "new", 1)])
        self.assertEqual(self.db.execute("SELECT * FROM ref").fetchall(), [(3,)])

    def test_edit_and_repeated_undo(self):
        self.edit()
        self.assertEqual(self.rows(), [(1, "changed", 2), self.before[1]])
        self.undo_edit()
        self.assertEqual(self.rows(), self.before)
        with self.assertRaises(ValueError):
            self.undo_edit()
        self.assertEqual(self.rows(), self.before)

    def test_new_revision_blocks_undo(self):
        self.edit()
        self.change("UPDATE item SET revision=? WHERE id=?", (3, 1))
        with self.assertRaises(ValueError):
            self.undo_edit()
        self.assertEqual(self.rows(), [(1, "changed", 3), self.before[1]])

    def test_delete_and_restore(self):
        saved = self.before[0]
        self.change("DELETE FROM item WHERE id=? AND label=? AND revision=?", saved)
        self.assertEqual(self.rows(), self.before[1:])
        self.change("INSERT INTO item VALUES (?,?,?)", saved)
        self.assertEqual(self.rows(), self.before)

    def test_reused_key_blocks_restore(self):
        saved = self.before[0]
        self.change("DELETE FROM item WHERE id=? AND label=? AND revision=?", saved)
        self.change("INSERT INTO item VALUES (?,?,?)", (1, "replacement", 5))
        with self.assertRaises(sqlite3.IntegrityError):
            self.change("INSERT INTO item VALUES (?,?,?)", saved)
        self.assertEqual(self.rows(), [(1, "replacement", 5), self.before[1]])

    def test_partial_batch_lost_ack(self):
        with self.assertRaises(TimeoutError):
            self.edit()
            raise TimeoutError("ack lost before step two")
        self.assertFalse(self.db.in_transaction)
        self.assertEqual(self.rows(), [(1, "changed", 2), self.before[1]])
        # Separate decision after inspection. No batch replay.
        self.undo_edit()
        self.assertEqual(self.rows(), self.before)


class Settings(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.live = Path(folder.name) / "fixture.ini"
        self.backup = self.live.with_suffix(".bak")
        self.old = b"mode=original\r\n"
        self.new = b"mode=test\r\n"
        self.live.write_bytes(self.old)
        self.digest = hashlib.sha256(self.live.read_bytes()).digest()
        self.backup.write_bytes(self.live.read_bytes())
        probe = self.live.with_suffix(".probe")
        probe.write_bytes(self.backup.read_bytes())
        self.assertEqual(probe.read_bytes(), self.old)
        self.live.write_bytes(self.new)
        self.assertEqual(self.live.read_bytes(), self.new)

    def restore(self):
        saved = self.backup.read_bytes()
        if hashlib.sha256(saved).digest() != self.digest or self.live.read_bytes() != self.new:
            raise ValueError("backup or target changed")
        self.live.write_bytes(saved)

    def test_restore(self):
        self.restore()
        self.assertEqual(self.live.read_bytes(), self.old)

    def test_missing_backup(self):
        self.backup.unlink()
        with self.assertRaises(FileNotFoundError):
            self.restore()
        self.assertEqual(self.live.read_bytes(), self.new)

    def test_corrupt_backup(self):
        self.backup.write_bytes(b"broken")
        with self.assertRaises(ValueError):
            self.restore()
        self.assertEqual(self.live.read_bytes(), self.new)

    def test_keep_newer_file(self):
        self.live.write_bytes(b"later")
        with self.assertRaises(ValueError):
            self.restore()
        self.assertEqual(self.live.read_bytes(), b"later")


class ManualPackage(unittest.TestCase):
    """A fixed reviewed pair, never an interpreter for supplied SQL."""
    forward = "UPDATE item SET value='new', rev=2 WHERE id=1 AND value='old' AND rev=1"
    reverse = "UPDATE item SET value='old', rev=1 WHERE id=1 AND value='new' AND rev=2"

    def setUp(self):
        self.db = sqlite3.connect(":memory:")
        self.addCleanup(self.db.close)
        self.db.executescript("""
            CREATE TABLE item(id INTEGER PRIMARY KEY, value TEXT, rev INTEGER);
            INSERT INTO item VALUES(1,'old',1);
        """)
        self.backup = self.inspect()
        self.approved = ("fixture", "v1", "step1", self.forward, self.reverse)

    def inspect(self):
        return self.db.execute("SELECT * FROM item ORDER BY id").fetchall()

    def check(self, pairs):
        if pairs != [self.approved]:
            raise ValueError("pair mismatch")
        if self.inspect() != self.backup:
            raise ValueError("stale preview")

    def run_step(self, sql):
        with self.db:
            if self.db.execute(sql).rowcount != 1:
                raise ValueError("stale write")

    def test_reviewed_pair_round_trip(self):
        self.check([self.approved])
        self.run_step(self.forward)
        self.assertEqual(self.inspect(), [(1, "new", 2)])
        self.run_step(self.reverse)
        self.assertEqual(self.inspect(), self.backup)

    def test_reject_mixed_missing_duplicate_or_swapped(self):
        a = self.approved
        for pairs in ([], [a, a], [a[:-1]], [a[:3] + (self.reverse, self.forward)],
                      [("other",) + a[1:]], [(a[0], "v2") + a[2:]],
                      [a[:-1] + (self.reverse.replace("id=1", "id=2"),)]):
            with self.subTest(pairs=pairs), self.assertRaisesRegex(ValueError, "pair"):
                self.check(pairs)
            self.assertEqual(self.inspect(), self.backup)

    def test_post_backup_drift(self):
        for sql in ("UPDATE item SET id=3", "UPDATE item SET rev=3",
                    "UPDATE item SET value='later'", "INSERT INTO item VALUES(2,'extra',1)"):
            with self.subTest(sql=sql):
                self.db.execute(sql)
                changed = self.inspect()
                with self.assertRaisesRegex(ValueError, "preview"):
                    self.check([self.approved])
                self.assertEqual(self.inspect(), changed)
                self.db.rollback()

    def test_edit_between_recheck_and_write(self):
        self.check([self.approved])
        self.run_step("UPDATE item SET rev=4")
        with self.assertRaisesRegex(ValueError, "stale write"):
            self.run_step(self.forward)
        self.assertEqual(self.inspect(), [(1, "old", 4)])


class Dependencies(unittest.TestCase):
    def setUp(self):
        self.db = sqlite3.connect(":memory:")
        self.addCleanup(self.db.close)
        self.db.executescript("""
            PRAGMA foreign_keys = ON;
            CREATE TABLE parent(id INTEGER PRIMARY KEY);
            CREATE TABLE detail(id INTEGER PRIMARY KEY, owner INTEGER REFERENCES parent);
            INSERT INTO parent VALUES(1),(2);
            INSERT INTO detail VALUES(10,1),(20,2);
        """)
        self.external = "unknown"

    def state(self):
        return (self.db.execute("SELECT * FROM parent ORDER BY id").fetchall(),
                self.db.execute("SELECT * FROM detail ORDER BY id").fetchall())

    def undo(self, statement):
        if self.external not in ("compensated", "never applied"):
            raise ValueError("external effect unresolved")
        with self.db:
            if self.db.execute(statement).rowcount != 1:
                raise ValueError("unexpected scope")

    child = "DELETE FROM detail WHERE id=10 AND owner=1"
    parent = "DELETE FROM parent WHERE id=1"

    def test_unknown_or_failed_compensation_preserves_chain(self):
        initial = self.state()
        for status in ("unknown", "applied", "compensation failed"):
            self.external = status
            with self.assertRaises(ValueError):
                self.undo(self.child)
            self.assertEqual(self.state(), initial)

    def test_reverse_order_after_confirmed_compensation(self):
        self.external = "compensated"
        initial = self.state()
        with self.assertRaises(sqlite3.IntegrityError):
            self.undo(self.parent)
        self.assertEqual(self.state(), initial)
        self.undo(self.child)
        self.assertEqual(self.state(), ([(1,), (2,)], [(20, 2)]))
        self.undo(self.parent)
        self.assertEqual(self.state(), ([(2,)], [(20, 2)]))

    def test_skip_external_when_confirmed_absent(self):
        self.external = "never applied"
        self.undo(self.child)
        self.undo(self.parent)
        self.assertEqual(self.state(), ([(2,)], [(20, 2)]))


class RecoveryChecks(unittest.TestCase):
    def test_backup_disposition_requires_every_condition(self):
        def eligible(*, expired, closed, released, independent, authorized):
            return all(flag is True for flag in
                       (expired, closed, released, independent, authorized))

        checks = dict(expired=True, closed=True, released=True,
                      independent=True, authorized=True)
        self.assertTrue(eligible(**checks))
        for key in checks:
            for flag in (False, None):
                with self.subTest(key=key, flag=flag):
                    self.assertFalse(eligible(**{**checks, key: flag}))

    def setUp(self):
        self.db = sqlite3.connect(":memory:")
        self.addCleanup(self.db.close)
        self.db.executescript("""
            CREATE TABLE qty(id INTEGER PRIMARY KEY, amount INTEGER, rev INTEGER);
            INSERT INTO qty VALUES(1,70,2),(2,30,2),(3,50,1);
        """)
        self.original = [(1, 80, 1), (2, 20, 1), (3, 50, 1)]
        self.forward = [(1, 70, 2), (2, 30, 2), (3, 50, 1)]

    def rows(self):
        return self.db.execute("SELECT * FROM qty ORDER BY id").fetchall()

    def test_totals_do_not_prove_business_result(self):
        self.assertEqual(self.rows(), self.forward)
        self.db.execute("UPDATE qty SET amount=CASE id WHEN 1 THEN 60 ELSE 40 END WHERE id<3")
        self.assertEqual(sum(row[1] for row in self.rows()[:2]), 100)
        self.assertNotEqual(self.rows(), self.forward)

    def remaining(self):
        current = self.rows()
        for done in range(3):
            split = 2 - done
            if current == self.forward[:split] + self.original[split:]:
                return tuple(range(split, 0, -1))
        raise ValueError("unknown state")

    def resume(self, approved, lose_ack=False):
        pending = self.remaining()
        if not pending or pending != approved:
            raise ValueError("scope changed")
        for key in pending:
            if self.remaining()[0] != key:
                raise ValueError("order changed")
            with self.db:
                changed = self.db.execute(
                    "UPDATE qty SET amount=?, rev=1 WHERE id=? AND amount=? AND rev=2",
                    (self.original[key - 1][1], key, self.forward[key - 1][1]))
                if changed.rowcount != 1:
                    raise ValueError("stale step")
            if lose_ack:
                raise TimeoutError("lost acknowledgement after commit")
            self.assertEqual(self.remaining(), tuple(range(key - 1, 0, -1)))

    def test_resume_only_unfinished_after_lost_ack(self):
        with self.assertRaises(TimeoutError):
            self.resume((2, 1), lose_ack=True)
        self.assertEqual(self.remaining(), (1,))
        with self.assertRaises(ValueError):
            self.resume((2, 1))
        self.resume((1,))
        self.assertEqual(self.rows(), self.original)
        with self.assertRaises(ValueError):
            self.resume((1,))
        self.assertEqual(self.db.total_changes, 5)

    def test_resume_rejects_drift_and_unknown_scope(self):
        with self.assertRaises(ValueError):
            self.resume(None)
        with self.assertRaises(TimeoutError):
            self.resume((2, 1), lose_ack=True)
        with self.db:
            self.db.execute("UPDATE qty SET rev=4 WHERE id=2")
        snapshot = self.rows()
        with self.assertRaises(ValueError):
            self.resume((1,))
        self.assertEqual(self.rows(), snapshot)

    def test_wrong_restore_keeps_case_open(self):
        self.resume((2, 1))
        self.db.execute("UPDATE qty SET amount=51 WHERE id=3")
        with self.assertRaises(ValueError):
            self.remaining()
        self.assertNotEqual(self.rows(), self.original)


class ManualValidation(unittest.TestCase):
    """Controlled baselines and trusted UTC clock ticks are synthetic inputs."""
    def setUp(self):
        self.files = {"apply": b"fixture A", "undo": b"fixture B", "config": b"v1"}
        self.digests = self.hashes(self.files)
        self.target = ("instance-A", "fixture", "tenant-1", "operator")
        self.windows = {"apply": (10, 20), "undo": (15, 30)}
        self.record = b"case1|fixture|1|applied\ncase1|fixture|2|restored"
        self.checkpoint = (2, hashlib.sha256(self.record).digest())

    @staticmethod
    def hashes(files):
        return {name: hashlib.sha256(data).digest() for name, data in files.items()}

    def verify(self, files, target, direction, now, valid=True):
        if self.hashes(files) != self.digests or target != self.target:
            return False
        if direction not in self.windows or now is None or valid is not True:
            return False
        start, end = self.windows[direction]
        return start <= now < end

    def trusted(self, record, observed):
        if not record or observed != "restored":
            return False
        return (len(record.splitlines()), hashlib.sha256(record).digest()) == self.checkpoint

    def test_changed_missing_extra_and_swapped_files(self):
        for files in ({**self.files, "config": b"v2"}, {"apply": b"fixture A"},
                      {**self.files, "extra": b"x"},
                      {**self.files, "apply": b"fixture B", "undo": b"fixture A"}):
            self.assertFalse(self.verify(files, self.target, "apply", 12))

    def test_wrong_instance_database_tenant_or_identity(self):
        for index in range(len(self.target)):
            target = list(self.target)
            target[index] = "other"
            self.assertFalse(self.verify(self.files, tuple(target), "undo", 18))

    def test_expiry_and_independent_undo_window(self):
        for now, expected in ((None, False), (9, False), (10, True), (19, True), (20, False)):
            self.assertEqual(self.verify(self.files, self.target, "apply", now), expected)
        self.assertTrue(self.verify(self.files, self.target, "undo", 20))
        self.assertFalse(self.verify(self.files, self.target, "undo", 30))
        self.assertFalse(self.verify(self.files, self.target, "undo", 20, valid=False))

    def test_lost_truncated_corrupted_or_stale_evidence(self):
        for record in (None, b"", self.record[:-1], self.record.splitlines()[0],
                       self.record.replace(b"case1", b"case2"), self.record + b"\nextra"):
            self.assertFalse(self.trusted(record, "restored"))
        self.assertFalse(self.trusted(self.record, "unknown"))
        self.assertTrue(self.trusted(self.record, "restored"))

    def test_manual_flow_does_not_cross_local_testing(self):
        path = Path(__file__).resolve().parents[2] / "docs/security/SQL_Manual_Execution.md"
        diagram = path.read_text(encoding="utf-8").split("```mermaid", 1)[1].split("```", 1)[0]
        for node, expected in {
            "Local": {"是": "T", "否": "C"},
            "Gate": {"是": "Claim", "否": "G"},
            "Claim": {"是": "I", "否或未知": "M"},
            "Safe": {"是": "H", "否": "G"},
            "Undo": {"完成": "VerifyUndo", "中斷或不明": "M"},
            "VerifyUndo": {"是": "Restored", "否": "M"},
            "L": {"是": "N", "失敗或不明": "M"},
            "Resume": {"是": "Undo", "否": "C"},
        }.items():
            edges = re.findall(rf"^\s*{node} -->\|([^|]+)\|\s*([A-Za-z]+)", diagram, re.M)
            self.assertCountEqual(edges, expected.items())


class DeliveryRegression(unittest.TestCase):
    def setUp(self):
        import runpy
        self.root = Path(__file__).resolve().parents[2]
        tool = runpy.run_path(str(self.root / "tools/check_manual.py"))
        self.check = tool["check"]
        self.fields = tool["schema"]()
        self.rows = [f"| {key} | fixture-{n} |" for n, key in enumerate(self.fields)]

    def test_complete_and_each_missing_field(self):
        self.assertEqual(self.check("\n".join(self.rows), self.fields), [])
        for n, key in enumerate(self.fields):
            rows = self.rows[:n] + self.rows[n+1:]
            self.assertIn("缺少 " + key, self.check("\n".join(rows), self.fields))

    def test_invalid_rows_do_not_echo_content(self):
        for row in (self.rows[0], "| 案件與授權 | |", "| 案件與授權 | 不適用：無 |",
                    "| 案件與授權 | TODO |", "| secret | secret |",
                    f"| 案件與授權 | {self.fields['案件與授權']} |"):
            rows = self.rows + [row] if row == self.rows[0] else self.rows[1:] + [row]
            errors = self.check("\n".join(rows), self.fields)
            self.assertTrue(errors)
            self.assertNotIn("secret", str(errors))

    def test_shared_manual_links_and_fields(self):
        doc = self.root / "docs/security/敏感資料與稽核復原.md"
        headings = doc.read_text(encoding="utf-8").splitlines()
        for entry, prefix in (("agents/core.md", "../docs/security/"),
                              ("docs/security/SQL_Manual_Execution.md", "")):
            content = (self.root / entry).read_text(encoding="utf-8")
            for heading in ("手動交付範本", "執行前核驗", "手動變更檢查表", "手動交付完整性與並行防護"):
                self.assertIn("## " + heading, headings)
                self.assertIn(f"]({prefix}{doc.name}#{heading})", content)
        self.assertEqual(set(self.fields), set(
            "案件與授權 執行前核驗 復原紀錄可信度 預查與停止條件 同案互斥 備份保護 正向操作（尚未執行） "
            "正向驗收 反向操作（尚未執行） 復原驗收 中斷續作 結案".split()))


class ExclusiveExecution(unittest.TestCase):
    def test_two_operators_and_replay(self):
        from concurrent.futures import ThreadPoolExecutor
        from threading import Barrier, Lock

        gate = Barrier(2)
        mutex = Lock()
        active = {}
        completed = set()
        changes = []

        def claim(actor, target, direction):
            with mutex:
                if target in active or (target, direction) in completed:
                    return False
                active[target] = (actor, direction)
                return True

        def commit(actor, target, direction):
            with mutex:
                if active.get(target) != (actor, direction):
                    return False
                changes.append((target, direction))
                completed.add((target, direction))
                del active[target]
                return True

        def compete(actor):
            gate.wait(timeout=10)
            return claim(actor, "A", "apply")

        with ThreadPoolExecutor(max_workers=2) as pool:
            results = list(pool.map(compete, ("one", "two")))
        self.assertEqual(sum(results), 1)
        winner, other = ("one", "two") if results[0] else ("two", "one")
        self.assertFalse(claim(other, "A", "undo"))
        self.assertFalse(commit(other, "A", "apply"))
        self.assertTrue(claim(other, "B", "apply"))
        self.assertTrue(commit(other, "B", "apply"))
        self.assertTrue(commit(winner, "A", "apply"))
        self.assertFalse(claim(other, "A", "apply"))
        self.assertTrue(claim(other, "A", "undo"))
        self.assertTrue(commit(other, "A", "undo"))
        self.assertFalse(claim(winner, "A", "undo"))
        self.assertEqual(changes, [("B", "apply"), ("A", "apply"), ("A", "undo")])
