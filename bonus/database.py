"""Local MySQL runner for the press-centre demo. Only the Python standard library is used."""
import os
import re
import secrets
import shutil
import socket
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path
from records import SPECS

ROOT = Path(__file__).resolve().parents[1]
SQL = ROOT / "sql"
DB_NAME = "apec_press_pool"
FLAGS = getattr(subprocess, "CREATE_NO_WINDOW", 0)
WINDOWS = os.name == "nt"
SERVER = "mysqld.exe" if WINDOWS else "mysqld"
CLIENT = "mysql.exe" if WINDOWS else "mysql"


class QueryError(Exception):
    def __init__(self, msg):
        super().__init__(msg)
        match = re.search(r"ERROR (\d+)", msg)
        self.number = int(match.group(1)) if match else 0


def install_folders():
    """Bin folders of the standard MySQL Server installations on this platform."""
    if WINDOWS:
        program_files = Path(os.environ.get("ProgramFiles", "C:/Program Files")) / "MySQL"
        return [program_files / name / "bin" for name in ("MySQL Server 8.0", "MySQL Server 8.4")]
    if sys.platform == "darwin":
        # The official installer, then Homebrew on Apple Silicon and Intel, including keg-only versions.
        prefixes = ("/usr/local/mysql", "/opt/homebrew/opt/mysql@8.0", "/opt/homebrew/opt/mysql@8.4",
                    "/usr/local/opt/mysql@8.0", "/usr/local/opt/mysql@8.4")
        return [Path(prefix) / "bin" for prefix in prefixes]
    return []


def mysql_bin():
    def usable(folder):
        return all((folder / name).is_file() for name in (CLIENT, SERVER))

    explicit = os.environ.get("MYSQL_BIN")
    if explicit:
        location = Path(explicit.strip('"')).expanduser().resolve()
        if not usable(location):
            raise RuntimeError(f"MYSQL_BIN must contain both {CLIENT} and {SERVER}: {location}")
        return location
    for location in install_folders():
        if usable(location):
            return location.resolve()
    server = shutil.which(SERVER)
    if server and usable(Path(server).parent):
        # Homebrew links the binaries into a shared bin folder, so follow the link to the real one.
        return Path(server).resolve().parent
    raise RuntimeError("Install MySQL Server 8.0.29+ or set MYSQL_BIN to the folder containing mysql and mysqld.")


def available_port():
    with socket.socket() as probe:
        probe.bind(("127.0.0.1", 0))
        return probe.getsockname()[1]


class LocalDatabase:
    def __init__(self, state):
        self.home = Path(state).resolve()
        self.home.mkdir(parents=True, exist_ok=True)
        self.data = self.home / "data"
        self.port = available_port()
        self.bin = mysql_bin()
        self.server = None
        self.secret = secrets.token_hex(22)
        self.app_secret = secrets.token_hex(22)
        self.ready = False

    def run(self, sql, *, admin=False, schema=True, xml=False, timeout=30):
        user = "root" if admin else "pressdesk"
        env = os.environ.copy()
        env["MYSQL_PWD"] = self.secret if admin else self.app_secret
        env["MYSQL_TEST_LOGIN_FILE"] = str(self.home / "no-login-file")
        args = [str(self.bin / CLIENT), "--no-defaults", "--protocol=TCP",
                "--host=127.0.0.1", "--port=" + str(self.port), "--user=" + user,
                "--connect-timeout=3", "--default-character-set=utf8mb4", "--batch"]
        if xml:
            args.append("--xml")
        if schema:
            args.append(DB_NAME)
        result = subprocess.run(args, input=sql.encode("utf-8"), env=env,
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                creationflags=FLAGS, timeout=timeout)
        if result.returncode:
            raise QueryError(result.stderr.decode("utf-8", "replace").strip())
        return result.stdout.decode("utf-8")

    def rows(self, sql):
        data = ET.fromstring(self.run(sql, xml=True))
        return [{f.get("name"): f.text if f.text is not None else
                 (None if f.attrib.get("{http://www.w3.org/2001/XMLSchema-instance}nil") else "")
                 for f in row} for row in data.findall("row")]

    def start(self):
        server = [str(self.bin / SERVER), "--no-defaults", "--basedir=" + str(self.bin.parent),
                  "--datadir=" + str(self.data), "--skip-log-bin", "--mysqlx=OFF",
                  "--secure-file-priv=NULL", "--innodb-buffer-pool-size=64M", "--console"]
        if not WINDOWS:
            # The default socket path is shared by every MySQL server on the machine. Keep this
            # instance's socket in its own folder so it cannot replace another server's socket.
            server.append("--socket=" + str(self.home / "instance.sock"))
        log = self.home / "mysql.log"
        # A mistyped --state must never turn a regular MySQL installation into
        # the demo instance. Recognize existing classroom data from earlier builds.
        marker = self.data / ".press-pool-demo"
        if self.data.exists():
            legacy_demo = log.is_file() and (self.data / DB_NAME / "press_event.ibd").is_file()
            if self.data.resolve() != self.data or not (marker.is_file() or legacy_demo):
                raise RuntimeError(
                    f"Unrecognized MySQL data folder: {self.data}. "
                    "Choose another demo folder or run Practice.bat."
                )
        if not self.data.exists():
            print("Preparing a separate local MySQL data directory...", flush=True)
            try:
                with log.open("ab") as output:
                    subprocess.run(server + ["--initialize-insecure"], check=True, stdout=output,
                                   stderr=subprocess.STDOUT, timeout=150, creationflags=FLAGS)
            except (subprocess.CalledProcessError, subprocess.TimeoutExpired) as error:
                raise RuntimeError(f"MySQL initialization failed. Check {log}.") from error
            marker.touch()
        boot = self.home / ("init-" + secrets.token_hex(6) + ".sql")
        boot.write_text(
            f"ALTER USER 'root'@'localhost' IDENTIFIED BY '{self.secret}';\n"
            f"CREATE DATABASE IF NOT EXISTS {DB_NAME} CHARACTER SET utf8mb4;\n"
            f"CREATE USER IF NOT EXISTS 'pressdesk'@'localhost' IDENTIFIED BY '{self.app_secret}';\n"
            f"ALTER USER 'pressdesk'@'localhost' IDENTIFIED BY '{self.app_secret}';\n"
            f"GRANT SELECT ON {DB_NAME}.* TO 'pressdesk'@'localhost';\n",
            encoding="ascii")
        try:
            with log.open("ab") as output:
                self.server = subprocess.Popen(server + ["--bind-address=127.0.0.1",
                    "--port=" + str(self.port), "--init-file=" + str(boot),
                    "--pid-file=" + str(self.home / "instance.pid")],
                    stdout=output, stderr=subprocess.STDOUT, creationflags=FLAGS)
            for _ in range(160):
                if self.server.poll() is not None:
                    raise RuntimeError(f"Database could not start. Check {log}. Close any other copy of this demo.")
                try:
                    self.run("SELECT 1;", admin=True, schema=False)
                    self.ready = True
                    break
                except QueryError:
                    time.sleep(.3)
            if not self.ready:
                raise RuntimeError(f"MySQL startup timed out. See {log}.")
        finally:
            boot.unlink(missing_ok=True)
        self.run((SQL / "01_schema.sql").read_text(encoding="utf-8-sig"), admin=True)
        # Only row operations on the desk's allowlisted tables; no DDL or global privileges.
        self.run("\n".join(f"GRANT INSERT, UPDATE, DELETE ON {DB_NAME}.`{name}` TO 'pressdesk'@'localhost';"
                          for name in SPECS), admin=True)
        # Seed once per state folder, including the review-table upgrade for old
        # copies. Subsequent starts must preserve edits and intentional deletions.
        seeded = self.home / ".seed-v2-ready"
        if not seeded.exists():
            self.run((SQL / "02_sample.sql").read_text(encoding="utf-8-sig"), admin=True)
            seeded.touch()

    def close(self):
        if self.server is not None and self.server.poll() is None:
            if self.ready:
                try:
                    self.run("SHUTDOWN;", admin=True, schema=False)
                except QueryError:
                    pass
            else:
                self.server.terminate()
            self.server.wait(timeout=35)

