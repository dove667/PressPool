"""Press Pool. Run with Python 3.10+ from the extracted project."""
import argparse
from datetime import datetime
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import threading
from urllib.parse import urlsplit, parse_qs
import webbrowser

from database import LocalDatabase, QueryError, ROOT
from queries import REPORTS, TABLES, lookup
from records import SPECS, listing, mutate

STATIC = ROOT / "bonus" / "static"
CLOCK = "2026-11-18T10:00"
IDS = ("asset_id", "version_no", "outlet_id", "use_category_id")


def positive(value):
    if not re.fullmatch(r"[1-9][0-9]{0,9}", str(value)) or int(value) > 4294967295:
        raise ValueError("Choose a valid item from each list.")
    return int(value)


def time_value(value):
    if not isinstance(value, str) or not re.fullmatch(r"\d{4}-\d\d-\d\dT\d\d:\d\d", value):
        raise ValueError("Enter a date and time for each field.")
    try:
        stamp = datetime.fromisoformat(value)
        if stamp.year < 1000:
            raise ValueError
    except ValueError:
        raise ValueError("Use a calendar date between years 1000 and 9999.") from None
    return stamp.isoformat(sep=" ", timespec="seconds")


def rights(db, params):
    # Every interpolated literal is converted to an integer, canonical time or allowlisted clause.
    at = time_value(params.get("at", CLOCK))
    filters = []
    for key in IDS:
        if params.get(key):
            filters.append(f"g.{key} = {positive(params[key])}")
    status = params.get("status", "active")
    windows = {"active": f"g.valid_from <= '{at}' AND g.valid_until > '{at}'",
               "scheduled": f"g.valid_from > '{at}'", "expired": f"g.valid_until <= '{at}'",
               "all": "TRUE"}
    if status not in windows:
        raise ValueError("Choose a valid status.")
    filters.append(windows[status])
    conditions = "\n  AND ".join(filters)
    statement = f"""SELECT a.asset_id, a.title, a.asset_type, g.version_no,
       g.outlet_id, o.outlet_name, g.use_category_id, u.category_name,
       g.valid_from, g.valid_until,
       CASE WHEN g.valid_from > '{at}' THEN 'Scheduled'
            WHEN g.valid_until <= '{at}' THEN 'Expired'
            ELSE 'Active' END AS state
FROM publication_grant AS g
JOIN media_asset AS a ON a.asset_id = g.asset_id
JOIN media_outlet AS o ON o.outlet_id = g.outlet_id
JOIN use_category AS u ON u.use_category_id = g.use_category_id
WHERE {conditions}
ORDER BY g.asset_id, g.version_no, g.outlet_id, g.use_category_id;"""
    return {"rows": db.rows(statement), "sql": statement}


def catalog(db):
    listing = db.rows("""SELECT a.asset_id, a.title, a.asset_type, a.captured_at, e.event_title,
        p.focal_length_mm, p.exposure_seconds, c.original_duration_seconds, c.capture_frame_rate
        FROM media_asset a JOIN press_event e USING(event_id)
        LEFT JOIN photograph p USING(asset_id) LEFT JOIN video_clip c USING(asset_id)
        ORDER BY a.asset_id;""")
    return {"assets": listing,
            "outlets": db.rows("SELECT * FROM media_outlet ORDER BY outlet_id;"),
            "uses": db.rows("SELECT * FROM use_category ORDER BY use_category_id;"),
            "versions": db.rows("SELECT * FROM asset_version ORDER BY asset_id, version_no;"),
            "credits": db.rows("""SELECT cr.*, p.display_name FROM credit cr
                            JOIN contributor p USING(contributor_id) ORDER BY cr.asset_id, cr.credit_order;"""),
            "reviews": db.rows("""SELECT review_id, asset_id, contributor_id, decision
                            FROM credit_review ORDER BY review_id;"""),
            "sources": db.rows("SELECT * FROM version_source ORDER BY asset_id, version_no, source_asset_id;"),
            "reports": {k: v[0] for k, v in REPORTS.items()}, "tables": TABLES}


def grant(db, payload):
    if not isinstance(payload, dict) or set(payload) != {*IDS,"valid_from","valid_until"}:
        raise ValueError("Fill in all six fields.")
    asset, version, outlet, use = [positive(payload[k]) for k in IDS]
    start, end = [time_value(payload[k]) for k in ("valid_from","valid_until")]
    if start >= end:
        raise ValueError("End time must be later than the start time.")
    # The composite primary key serializes duplicate requests. The foreign keys are
    # authoritative even if the references change after the dropdowns are loaded.
    query = f"""INSERT INTO publication_grant
        (asset_id, version_no, outlet_id, use_category_id, valid_from, valid_until)
        VALUES ({asset}, {version}, {outlet}, {use}, '{start}', '{end}');"""
    db.run(query)
    return {"saved": True, "sql":query}


class Handler(SimpleHTTPRequestHandler):
    extensions_map = {".js": "text/javascript; charset=utf-8", ".css": "text/css; charset=utf-8",
                      ".png": "image/png", ".html": "text/html; charset=utf-8"}

    def guess_type(self, path):
        return self.extensions_map.get(Path(path).suffix, "application/octet-stream")

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Content-Security-Policy", "default-src 'self'; img-src 'self' data:; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'")
        super().end_headers()

    def respond(self, data, status=200):
        body = json.dumps(data, ensure_ascii=False).encode()
        self.send_response(status)
        self.send_header("Content-Type","application/json; charset=utf-8")
        self.send_header("Content-Length",str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        url = urlsplit(self.path)
        if not url.path.startswith("/api/"):
            if url.path not in {"/","/index.html","/app.css","/app.js","/manage.js","/press.png","/results.css","/results.js"}:
                return self.send_error(404)
            return super().do_GET()
        self.api(url)

    def do_POST(self):
        self.api(urlsplit(self.path))

    def api(self, url):
        db = self.server.database
        try:
            if self.headers.get("Host") != self.server.host_name:
                return self.respond({"error":"Open the address printed by the launcher."},403)
            if self.command == "POST":
                if url.path not in {"/api/grants", "/api/records"}:
                    return self.respond({"error":"Unknown action."},404)
                if (self.headers.get_content_type() != "application/json"
                        or self.headers.get("Origin") != "http://" + self.server.host_name):
                    return self.respond({"error":"Use the local entry form."},403)
                n = int(self.headers.get("Content-Length", "0"))
                if not 0 < n <= 4096:
                    raise ValueError("Invalid request size.")
                payload = json.loads(self.rfile.read(n))
                result = grant(db, payload) if url.path == "/api/grants" else mutate(db, payload)
                return self.respond(result,201 if url.path == "/api/grants" or payload.get("action") == "create" else 200)
            params = {k:v[0] for k,v in parse_qs(url.query, keep_blank_values=True).items()}
            if url.path == "/api/catalog":
                return self.respond(catalog(db))
            if url.path == "/api/record-types":
                return self.respond(SPECS)
            if url.path == "/api/records":
                return self.respond({"rows": listing(db, params.get("table", ""))})
            if url.path == "/api/rights":
                return self.respond(rights(db, params))
            if url.path == "/api/view":
                name, sql = lookup(params.get("key",""))
                rows = db.rows(sql)
                return self.respond({"name":name,"sql":sql,"rows":rows})
            self.respond({"error":"Unknown view."},404)
        except QueryError as error:
            if error.number == 1062:
                message = "That identifier, name or byline position is already in use. Choose another value."
                if url.path == "/api/grants":
                    message = "This version already has a grant for that outlet and use. Select a different combination."
                self.respond({"error":message},409)
            elif error.number == 1451:
                self.respond({"error":"Other records still reference this record. Remove the dependent grants, source links, reviews, credits or versions first; no records were deleted."},409)
            elif error.number in (1216,1452,1264):
                self.respond({"error":"A referenced record is unavailable or a number is out of range. Refresh the lists and check your selection."},422)
            elif error.number == 1644:
                self.respond({"error":str(error).rsplit(": ", 1)[-1][:240]},422)
            elif error.number in (3819,1265,1406,1292):
                self.respond({"error":"A field violates a data rule. Check positive values, date order and allowed choices."},422)
            else:
                print(error)
                self.respond({"error":"MySQL could not complete this operation. Check the launch window."},500)
        except ValueError as error:
            self.respond({"error":str(error)},400)
        except (OSError,subprocess.TimeoutExpired):
            self.respond({"error":"Database connection interrupted. Refresh to check the latest records."},503)

    def log_message(self, *args):
        pass


def default_state():
    """Persistent data folder: the local application data on Windows, Application Support on macOS."""
    if os.name == "nt":
        base = Path(os.environ.get("LOCALAPPDATA", Path.home()))
    elif sys.platform == "darwin":
        base = Path.home() / "Library" / "Application Support"
    else:
        base = Path.home()
    return base / "APECPressPool" / "course-v2"


def launch(state, port, no_browser, check, practice=False):
    handler = partial(Handler, directory=str(STATIC))
    try:
        server = ThreadingHTTPServer(("127.0.0.1",port), handler)
    except OSError:
        server = ThreadingHTTPServer(("127.0.0.1",0),handler)
    with server:
        db = LocalDatabase(state)
        server.database = db
        server.host_name = "127.0.0.1:" + str(server.server_port)
        url = "http://" + server.host_name + ("/?practice=1#sql" if practice else "/")
        try:
            db.start()
            if check:
                result = db.run((ROOT / "sql" / "04_checks.sql").read_text(encoding="utf-8-sig"), admin=True)
                passed = next((line for line in result.splitlines() if "15 / 15 passed" in line), None)
                if not passed:
                    raise RuntimeError("Database checks did not all pass. See sql/04_checks.sql.")
                print(passed)
                records = catalog(db)
                print("Available assets:", len(records["assets"]))
                print("Credit reviews:", len(records["reviews"]))
                print("Active Pacific News TV grants:", len(rights(db, {"outlet_id":"1", "use_category_id":"2"})["rows"]))
                return
            print("MySQL is ready. Open " + url, flush=True)
            print("Keep this window open. Press Ctrl+C here to stop.",flush=True)
            if not no_browser:
                threading.Timer(.3, webbrowser.open, args=(url,)).start()
            server.serve_forever()
        except KeyboardInterrupt:
            print("Stopping the local demo.")
        finally:
            db.close()


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--practice",action="store_true",help="Use a fresh, temporary database for this run")
    parser.add_argument("--no-browser",action="store_true")
    parser.add_argument("--check",action="store_true",help="Check a fresh practice instance and exit")
    parser.add_argument("--port",type=int,default=8765)
    parser.add_argument("--state",type=Path,default=default_state())
    args=parser.parse_args()
    if args.practice or args.check:
        with tempfile.TemporaryDirectory(prefix="presspool-") as state:
            launch(state,args.port,args.no_browser,args.check,practice=args.practice)
    else:
        launch(args.state,args.port,args.no_browser,False)

