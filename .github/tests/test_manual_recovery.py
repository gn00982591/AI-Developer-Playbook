"""G19. Synthetic, process-local fixtures only. No deployment entry point."""
import hashlib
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
