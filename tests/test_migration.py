"""Run the SQL shown in the walkthrough with a 2.3 writer between the migrations."""
import shutil
import subprocess
import time
import unittest
from pathlib import Path

IMAGE = "postgres:17.6"
LAB = Path(__file__).resolve().parents[1] / "tracks/incidents/04-stopped-by-a-migration"


@unittest.skipUnless(shutil.which("docker") and subprocess.run(
    ["docker", "image", "inspect", IMAGE], capture_output=True).returncode == 0, f"needs Docker and {IMAGE}")
class Migration(unittest.TestCase):
    def setUp(self):
        container = subprocess.check_output([
            "docker", "run", "--rm", "-d", "--network", "none", "--tmpfs", "/var/lib/postgresql/data",
            "-e", "POSTGRES_USER=polygon", "-e", "POSTGRES_HOST_AUTH_METHOD=trust", IMAGE], text=True).strip()
        self.addCleanup(subprocess.run, ["docker", "rm", "-f", container], capture_output=True)
        self.command = ["docker", "exec", "-i", container]
        for _ in range(100):
            if subprocess.run([*self.command, "pg_isready", "-h", "127.0.0.1", "-U", "polygon"], capture_output=True).returncode == 0:
                return
            time.sleep(0.2)
        self.fail("PostgreSQL did not start")

    def sql(self, script):
        return subprocess.check_output([*self.command, "psql", "-XqAt", "-U", "polygon", "-v", "ON_ERROR_STOP=1"],
                                       input=script, text=True).strip()

    def test_a_post_and_comment_between_column_and_trigger(self):
        example = (LAB / "walkthrough.md").read_text().split("-- 003_last_activity.sql")[1].split("```")[0]
        column, rest = example.split("-- 004_comments_of_2_3.sql")
        trigger, history = rest.split("-- 005_history.sql", 1)
        history = history.split("\n", 1)[1].split("-- 006_index.sql")[0]
        self.sql((LAB / "production/migrations/001_schema.sql").read_text())
        self.sql("INSERT INTO users(username, display_name) VALUES ('reader','Reader');")
        self.sql(column)
        write = """
        INSERT INTO posts(author_id, text) SELECT id, '2.3' FROM users;
        INSERT INTO comments(post_id, author_id, text)
        SELECT id, author_id, 'reply' FROM posts ORDER BY created_at DESC LIMIT 1;
        """
        self.sql(write)
        self.sql("BEGIN;\n" + trigger + "\nCOMMIT;")
        self.sql(write)
        self.sql(history)
        self.sql(write)
        self.sql(history)  # a restart after the last batch
        self.assertEqual(self.sql("""
            SELECT count(*) FROM posts p
            WHERE last_activity_at = (SELECT max(created_at) FROM comments WHERE post_id = p.id)
              AND last_activity_at > p.created_at;
        """), "3")
