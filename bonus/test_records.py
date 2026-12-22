"""Real MySQL + HTTP integration tests. Never uses the running desk's data."""
from functools import partial
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
import tempfile
import threading
import unittest
from urllib.error import HTTPError
from urllib.request import Request, urlopen

from app import Handler, STATIC
from database import LocalDatabase, SQL


class RecordOperations(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.state = tempfile.TemporaryDirectory(prefix="presspool-record-test-")
        cls.db = LocalDatabase(Path(cls.state.name))
        try:
            cls.db.start()
            cls.server = ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=str(STATIC)))
            cls.server.database = cls.db
            cls.server.host_name = "127.0.0.1:" + str(cls.server.server_port)
            cls.origin = "http://" + cls.server.host_name
            cls.thread = threading.Thread(target=cls.server.serve_forever, daemon=True)
            cls.thread.start()
        except BaseException:
            cls.db.close()
            cls.state.cleanup()
            raise

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.thread.join()
        cls.server.server_close()
        cls.db.close()
        cls.state.cleanup()

    def call(self, path, payload=None, origin=True):
        headers = {"Content-Type": "application/json"}
        if origin:
            headers["Origin"] = self.origin
        request = Request(self.origin + "/api/" + path,
                          data=None if payload is None else json.dumps(payload).encode(), headers=headers)
        try:
            response = urlopen(request, timeout=20)
        except HTTPError as error:
            response = error
        with response:
            return response.status, json.load(response)

    def write(self, table, action="create", values=None, key=None, status=201):
        code, body = self.call("records", {"table": table, "action": action,
                                          "values": values or {}, "key": key or {}})
        self.assertEqual(code, status, body)
        return body

    def test_01_existing_integrity_assertions(self):
        output = self.db.run((SQL / "04_checks.sql").read_text(encoding="utf-8-sig"), admin=True)
        self.assertIn("15 / 15 passed", output)

    def test_02_full_lifecycle_and_dependency_protection(self):
        special = "New photographer ' \\ ; DROP TABLE contributor; -- 中文"
        self.write("press_event", values={"event_id": "900", "event_title": "Test event", "starts_at": "2026-11-18T08:00"})
        self.write("contributor", values={"contributor_id": "900", "display_name": special})
        self.assertEqual(self.db.rows("SELECT display_name FROM contributor WHERE contributor_id=900;")[0]["display_name"], special)
        self.write("media_asset", values={"asset_id": "900", "event_id": "900", "title": "New photo", "captured_at": "2026-11-18T09:00", "asset_type": "PHOTO"})
        self.assertEqual(self.db.rows("SELECT COUNT(*) AS n FROM photograph WHERE asset_id=900;")[0]["n"], "1")
        self.write("photograph", "update", {"focal_length_mm": "35.50", "exposure_seconds": "0.001250"}, {"asset_id": "900"}, status=200)
        for version in (1, 3):
            self.write("asset_version", values={"asset_id": "900", "version_no": str(version), "created_at": f"2026-11-18T09:0{version}"})
        edge = {"asset_id": "900", "version_no": "3", "source_asset_id": "900", "source_version_no": "1"}
        self.write("version_source", values=edge)
        self.write("credit", values={"asset_id": "900", "contributor_id": "900", "principal_role": "Photographer", "credit_order": "1"})
        self.write("credit_review", values={"review_id": "900", "asset_id": "900", "contributor_id": "900", "decision": "Approved"})
        self.write("credit_review", "update", {"asset_id": "900", "contributor_id": "900", "decision": "Needs revision"}, {"review_id": "900"}, status=200)
        self.write("media_outlet", values={"outlet_id": "900", "outlet_name": "New newsroom"})
        self.write("use_category", values={"use_category_id": "900", "category_name": "New channel"})
        scope = {"asset_id": "900", "version_no": "3", "outlet_id": "900", "use_category_id": "900"}
        window = {"valid_from": "2026-11-18T10:00", "valid_until": "2026-11-19T10:00"}
        self.write("publication_grant", values={**scope, **window})
        self.write("publication_grant", "update", {**window, "valid_until": "2026-11-20T10:00"}, scope, status=200)
        # The legacy grant entry path also sees newly created versions.
        code, body = self.call("grants", {**scope, "outlet_id": "1", **window})
        self.assertEqual(code, 201, body)
        for table, key in [("credit", {"asset_id": "900", "contributor_id": "900"}),
                           ("asset_version", {"asset_id": "900", "version_no": "3"}),
                           ("media_asset", {"asset_id": "900"}), ("contributor", {"contributor_id": "900"})]:
            with self.subTest(referenced=table):
                self.write(table, "delete", key=key, status=409)
        self.assertEqual(self.db.rows("SELECT COUNT(*) AS n FROM photograph WHERE asset_id=900;")[0]["n"], "1")
        self.write("publication_grant", "delete", key={**scope, "outlet_id": "1"}, status=200)
        self.write("publication_grant", "delete", key=scope, status=200)
        self.write("credit_review", "delete", key={"review_id": "900"}, status=200)
        self.write("credit", "delete", key={"asset_id": "900", "contributor_id": "900"}, status=200)
        self.write("version_source", "delete", key=edge, status=200)
        for version in (3, 1):
            self.write("asset_version", "delete", key={"asset_id": "900", "version_no": str(version)}, status=200)
        self.write("media_asset", "update", {"event_id": "900", "title": "Renamed photo", "captured_at": "2026-11-18T09:00"}, {"asset_id": "900"}, status=200)
        self.write("media_asset", "delete", key={"asset_id": "900"}, status=200)
        self.assertEqual(self.db.rows("SELECT COUNT(*) AS n FROM photograph WHERE asset_id=900;")[0]["n"], "0")
        for table, key in [("press_event", {"event_id": "900"}), ("contributor", {"contributor_id": "900"}),
                           ("media_outlet", {"outlet_id": "900"}), ("use_category", {"use_category_id": "900"})]:
            self.write(table, "delete", key=key, status=200)

    def test_03_input_foreign_keys_and_fixed_fields(self):
        bad = [
            ("unknown", {}, 400),
            ("contributor", {"contributor_id": "901", "display_name": "   "}, 400),
            ("contributor", {"contributor_id": "1", "display_name": "Duplicate"}, 409),
            ("asset_version", {"asset_id": "99999", "version_no": "1", "created_at": "2026-11-18T10:00"}, 422),
            ("asset_version", {"asset_id": "1", "version_no": "65536", "created_at": "2026-11-18T10:00"}, 400),
            ("press_event", {"event_id": "901", "event_title": "Invalid date", "starts_at": "2026-02-30T10:00"}, 400),
            ("photograph", {"asset_id": "901", "focal_length_mm": "10", "exposure_seconds": "1"}, 400),
            ("credit_review", {"review_id": "901", "asset_id": "1", "contributor_id": "1", "decision": "Other"}, 400),
        ]
        for table, values, status in bad:
            with self.subTest(table=table, values=values):
                self.write(table, values=values, status=status)
        self.write("asset_version", "update", {"created_at": "2026-11-18T10:00"}, {"asset_id": "1", "version_no": "1"}, status=400)
        self.write("photograph", "delete", key={"asset_id": "1"}, status=400)
        self.write("photograph", "update", {"focal_length_mm": "0", "exposure_seconds": ""}, {"asset_id": "1"}, status=400)
        self.write("contributor", "update", {"display_name": "Gone"}, {"contributor_id": "99999"}, status=400)
        scope = {"asset_id": "1", "version_no": "1", "outlet_id": "1", "use_category_id": "2"}
        self.write("publication_grant", values={**scope, "valid_from": "2026-01-01T00:00", "valid_until": "2026-12-31T00:00"}, status=422)
        self.write("publication_grant", values={**scope, "valid_from": "2026-12-31T00:00", "valid_until": "2026-01-01T00:00"}, status=422)
        self.write("version_source", values={"asset_id": "1", "version_no": "1", "source_asset_id": "1", "source_version_no": "2"}, status=422)

    def test_04_origin_allowlist_and_catalog(self):
        code, _ = self.call("records", {"table": "contributor", "action": "delete", "key": {"contributor_id": "1"}, "values": {}}, origin=False)
        self.assertEqual(code, 403)
        self.assertEqual(self.call("records?table=mysql.user")[0], 400)
        self.assertEqual(self.call("records?table=contributor%3BDELETE")[0], 400)
        self.assertEqual(len(self.call("record-types")[1]), 12)
        self.assertEqual(len(self.call("catalog")[1]["assets"]), 12)

    def test_05_persistent_edits_and_deletions_survive_restart(self):
        self.write("press_event", "update", {"event_title": "Renamed event", "starts_at": "2026-11-16T08:00"}, {"event_id": "1"}, status=200)
        self.write("media_outlet", "update", {"outlet_name": "Renamed newsroom"}, {"outlet_id": "1"}, status=200)
        for row in self.call("records?table=credit_review")[1]["rows"]:
            self.write("credit_review", "delete", key={"review_id": row["review_id"]}, status=200)
        self.db.close()
        type(self).db = LocalDatabase(Path(self.state.name))
        self.db.start()
        self.server.database = self.db
        self.assertEqual(self.db.rows("SELECT event_title FROM press_event WHERE event_id=1;")[0]["event_title"], "Renamed event")
        self.assertEqual(self.db.rows("SELECT outlet_name FROM media_outlet WHERE outlet_id=1;")[0]["outlet_name"], "Renamed newsroom")
        self.assertEqual(self.call("records?table=credit_review")[1]["rows"], [])


if __name__ == "__main__":
    unittest.main(verbosity=2)
