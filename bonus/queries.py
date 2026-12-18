"""Named, server-controlled SQL statements for the results viewer."""
import re
from database import SQL

TABLES = ["press_event", "contributor", "media_asset", "photograph", "video_clip",
          "credit", "credit_review", "asset_version", "version_source", "media_outlet", "use_category",
          "publication_grant"]
REPORTS = {}
for part in re.split(r"(?m)(?=^-- Q\d+\.)", (SQL / "03_queries.sql").read_text(encoding="utf-8-sig")):
    if not part.strip():
        continue
    question = re.match(r"-- Q(\d+)\. (.+)", part)
    statement = re.sub(r"(?m)^--.*\n?", "", part).strip()
    REPORTS["q" + question[1]] = (question[2], statement)

def lookup(key):
    if key in REPORTS:
        return REPORTS[key]
    table = key.removeprefix("table_")
    if key.startswith("table_") and table in TABLES:
        order = {"credit": "asset_id, credit_order", "asset_version": "asset_id, version_no",
                 "version_source": "asset_id, version_no, source_asset_id, source_version_no",
                 "publication_grant": "asset_id, version_no, outlet_id, use_category_id"}.get(table, "1")
        return table, f"SELECT * FROM {table} ORDER BY {order};"
    raise ValueError("Unknown report.")

