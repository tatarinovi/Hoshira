"""Private transcript storage, independent of model selection and UI page size."""
import os
from pathlib import Path
import sqlite3
import time

from service_text import TEXT


def database():
    root = Path(os.environ.get("XDG_STATE_HOME", ""))
    if not root.is_absolute():
        root = Path.home() / ".local/state"
    return root / "hoshira/naomi/chat.sqlite3"


class History:
    def __init__(self, save):
        self.save = save
        if save:
            database().parent.mkdir(mode=0o700, parents=True, exist_ok=True)
        self.db = sqlite3.connect(database() if save else ":memory:", timeout=3)
        self.db.row_factory = sqlite3.Row
        self.db.create_function("fold", 1, str.casefold)
        self.db.executescript("""
            PRAGMA secure_delete = ON;
            CREATE TABLE IF NOT EXISTS messages (
                id INTEGER PRIMARY KEY AUTOINCREMENT, role TEXT, text TEXT,
                time INTEGER, status TEXT, model TEXT, provider TEXT, error TEXT
            );
            CREATE TABLE IF NOT EXISTS draft (id INTEGER PRIMARY KEY, text TEXT);
        """)
        with self.db:
            self.db.execute("UPDATE messages SET status='error', error=? WHERE status='pending'",
                            (TEXT["naomi.interrupted"],))

    def clear(self):
        if not self.save and database().exists():
            disk = History(True)
            disk.clear()
            disk.db.close()
        with self.db:
            self.db.execute("DELETE FROM messages")
            self.db.execute("DELETE FROM draft")

    def draft(self):
        row = self.db.execute("SELECT text FROM draft WHERE id=1").fetchone()
        return row[0] if row else ""

    def edit(self, text):
        with self.db:
            self.db.execute("INSERT OR REPLACE INTO draft VALUES (1,?)", (text,))

    def page(self, query="", date="", before=None, size=40):
        sql, args = [], []
        if before:
            sql.append("id < ?")
            args.append(before)
        if query:
            sql.append("instr(fold(text),?)")
            args.append(query.casefold())
        if date:
            sql.append("date(time/1000, 'unixepoch','localtime')=?")
            args.append(date)
        where = " WHERE " + " AND ".join(sql) if sql else ""
        cursor = self.db.execute("SELECT * FROM messages" + where + " ORDER BY id DESC LIMIT ?",
                                 (*args, size + 1))
        rows, length = [], 0
        for row in cursor:
            if len(rows) == size or (length > 512000 and size > 10):
                return rows[::-1], True
            rows.append(dict(row))
            length += len(row["text"])
        return rows[::-1], False

    def dates(self):
        return [row[0] for row in self.db.execute(
            "SELECT DISTINCT date(time/1000, 'unixepoch','localtime') FROM messages ORDER BY 1 DESC")]

    def insert(self, role, text, ai):
        self.db.execute("INSERT INTO messages(role,text,time,status,model,provider,error) "
                        "VALUES(?,?,?,?,?,?,'')", (role, text, int(time.time() * 1000),
                        "ok" if role == "user" else "pending", ai["model"], ai["provider"]))

    def begin(self, ai, text):
        with self.db:
            if text is None:
                last = self.page(size=2)[0]
                if len(last) != 2 or last[-1]["status"] not in ("error", "cancelled"):
                    raise ValueError()
                self.db.execute("DELETE FROM messages WHERE id=?", (last[-1]["id"],))
            else:
                if not text.strip():
                    raise ValueError()
                self.insert("user", text, ai)
                self.db.execute("DELETE FROM draft")
            self.insert("assistant", "", ai)
        return self.page(size=2)[0]

    def update(self, message):
        with self.db:
            self.db.execute("UPDATE messages SET text=:text,status=:status,error=:error "
                            "WHERE id=:id", message)

    def turns(self, before):
        # Only complete, successful turns may enter future model context.
        cursor = self.db.execute("SELECT role,text,status FROM messages WHERE id < ? ORDER BY id DESC",
                                 (before,))
        for assistant, user in zip(cursor, cursor):
            if assistant["status"] == "ok" and (assistant["role"], user["role"]) == ("assistant", "user"):
                yield user["text"], assistant["text"]
