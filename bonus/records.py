"""Allowlisted record editing for the local desk; MySQL enforces relationships."""
from datetime import datetime
from decimal import Decimal, InvalidOperation
import re


def field(name, label, kind="text", **options):
    return {"name": name, "label": label, "kind": kind, **options}


def ident(name, label, maximum=4294967295):
    return field(name, label, "integer", maximum=maximum)


def text(name, label, length):
    return field(name, label, length=length)


def moment(name, label):
    return field(name, label, "datetime")


def decimal(name, label, precision, scale):
    return field(name, label, "decimal", precision=precision, scale=scale, nullable=True)


def table(label, key, fields, *, references=(), create=True, delete=True, immutable=(), note=""):
    return dict(label=label, key=key.split(), fields=fields, references=list(references),
                create=create, delete=delete, immutable=list(immutable), note=note)


def reference(columns, target, target_columns, label):
    return dict(columns=columns.split(), table=target, target_columns=target_columns.split(), label=label)


ASSET = reference("asset_id", "media_asset", "asset_id", "Media asset")
VERSION = reference("asset_id version_no", "asset_version", "asset_id version_no", "Asset version")
SPECS = {
    "press_event": table("Press events", "event_id", [ident("event_id", "Event ID"),
        text("event_title", "Event title", 120), moment("starts_at", "Starts at")]),
    "contributor": table("Contributors", "contributor_id", [ident("contributor_id", "Contributor ID"),
        text("display_name", "Display name", 100)]),
    "media_asset": table("Media assets", "asset_id", [ident("asset_id", "Asset ID"),
        ident("event_id", "Event ID"), text("title", "Title", 160), moment("captured_at", "Captured at"),
        field("asset_type", "Media type", "enum", choices=["PHOTO", "VIDEO"])],
        references=[reference("event_id", "press_event", "event_id", "Press event")],
        immutable=["asset_type"], note="A photo or video metadata row is created automatically. Media type cannot change."),
    "photograph": table("Photo metadata", "asset_id", [ident("asset_id", "Asset ID"),
        decimal("focal_length_mm", "Focal length (mm)", 7, 2),
        decimal("exposure_seconds", "Exposure (seconds)", 10, 6)], references=[ASSET], create=False, delete=False,
        note="Created with its PHOTO asset. Edit optional camera metadata here; delete the parent asset to remove it."),
    "video_clip": table("Video metadata", "asset_id", [ident("asset_id", "Asset ID"),
        decimal("capture_frame_rate", "Frame rate (fps)", 7, 3),
        decimal("original_duration_seconds", "Original duration (seconds)", 10, 3)], references=[ASSET],
        create=False, delete=False, note="Created with its VIDEO asset. Edit optional recording metadata here; delete the parent asset to remove it."),
    "credit": table("Credits", "asset_id contributor_id", [ident("asset_id", "Asset ID"),
        ident("contributor_id", "Contributor ID"), text("principal_role", "Principal role", 60),
        ident("credit_order", "Byline position", 65535)], references=[ASSET,
        reference("contributor_id", "contributor", "contributor_id", "Contributor")]),
    "credit_review": table("Credit reviews", "review_id", [ident("review_id", "Review ID"),
        ident("asset_id", "Asset ID"), ident("contributor_id", "Contributor ID"),
        field("decision", "Decision", "enum", choices=["Approved", "Needs revision", "Rejected"])],
        references=[reference("asset_id contributor_id", "credit", "asset_id contributor_id", "Credit to review")]),
    "asset_version": table("Asset versions", "asset_id version_no", [ident("asset_id", "Asset ID"),
        ident("version_no", "Version number", 65535), moment("created_at", "Created at")], references=[ASSET],
        immutable=["created_at"], note="Version identity and creation time are fixed. Create a new version for a different file; delete only when no grants or source links reference it."),
    "version_source": table("Version sources", "asset_id version_no source_asset_id source_version_no", [
        ident("asset_id", "Asset ID"), ident("version_no", "Version number", 65535),
        ident("source_asset_id", "Source asset ID"), ident("source_version_no", "Source version number", 65535)],
        references=[VERSION, reference("source_asset_id source_version_no", "asset_version", "asset_id version_no", "Source version")],
        note="The source must be older than the derivative. To change a link, delete it and create a replacement."),
    "media_outlet": table("Media outlets", "outlet_id", [ident("outlet_id", "Outlet ID"),
        text("outlet_name", "Outlet name", 120)]),
    "use_category": table("Use categories", "use_category_id", [ident("use_category_id", "Use category ID"),
        text("category_name", "Category name", 60)]),
    "publication_grant": table("Publication grants", "asset_id version_no outlet_id use_category_id", [
        ident("asset_id", "Asset ID"), ident("version_no", "Version number", 65535),
        ident("outlet_id", "Outlet ID"), ident("use_category_id", "Use category ID"),
        moment("valid_from", "Valid from"), moment("valid_until", "Valid until")], references=[VERSION,
        reference("outlet_id", "media_outlet", "outlet_id", "Media outlet"),
        reference("use_category_id", "use_category", "use_category_id", "Use category")],
        note="One time window per version, outlet and use. Edit its dates to adjust that window; renewal history is not stored."),
}


def spec_for(name):
    if not isinstance(name, str) or name not in SPECS:
        raise ValueError("Choose a valid record type.")
    return SPECS[name]


def literal(value, column):
    """Serialize only validated values; hex strings do not depend on SQL quote modes."""
    label = column["label"]
    if value is None or value == "":
        if column.get("nullable"):
            return "NULL"
        raise ValueError(f"{label} is required.")
    kind = column["kind"]
    if kind == "integer":
        if not re.fullmatch(r"[1-9][0-9]{0,9}", str(value)) or int(value) > column["maximum"]:
            raise ValueError(f"{label} must be a positive integer up to {column['maximum']}.")
        return str(int(value))
    if kind == "decimal":
        if not isinstance(value, str) or not re.fullmatch(r"[0-9]+(?:\.[0-9]+)?", value):
            raise ValueError(f"{label} must be a positive decimal.")
        try:
            number = Decimal(value)
            scale = column["scale"]
            if number <= 0 or number >= 10 ** (column["precision"] - scale) or number.as_tuple().exponent < -scale:
                raise ValueError
        except (InvalidOperation, ValueError):
            raise ValueError(f"{label} is out of range or has more than {scale} decimal places.") from None
        return str(number)
    if not isinstance(value, str):
        raise ValueError(f"Enter a valid {label.lower()}.")
    if kind == "datetime":
        if not re.fullmatch(r"\d{4}-\d\d-\d\d[T ]\d\d:\d\d(?::\d\d)?", value):
            raise ValueError(f"Enter a date and time for {label.lower()}.")
        try:
            stamp = datetime.fromisoformat(value)
            if stamp.year < 1000:
                raise ValueError
        except ValueError:
            raise ValueError(f"Enter a valid calendar date for {label.lower()}.") from None
        return "'" + stamp.isoformat(sep=" ", timespec="seconds") + "'"
    if kind == "enum":
        if value not in column["choices"]:
            raise ValueError(f"Choose a valid {label.lower()}.")
    elif not value.strip() or len(value) > column["length"]:
        raise ValueError(f"{label} must contain 1–{column['length']} characters.")
    return "CONVERT(X'" + value.encode("utf-8").hex() + "' USING utf8mb4)"


def listing(db, name):
    spec = spec_for(name)
    return db.rows(f"SELECT * FROM `{name}` ORDER BY " + ", ".join(spec["key"]) + ";")


def mutate(db, payload):
    if not isinstance(payload, dict) or set(payload) != {"table", "action", "values", "key"}:
        raise ValueError("Choose a record type, operation and fields.")
    name, action, values, key = (payload[k] for k in ("table", "action", "values", "key"))
    spec = spec_for(name)
    if action not in ("create", "update", "delete"):
        raise ValueError("Choose a valid record operation.")
    if not isinstance(values, dict) or not isinstance(key, dict):
        raise ValueError("Record fields must be an object.")
    columns = {c["name"]: c for c in spec["fields"]}
    editable = set(columns) - set(spec["key"]) - set(spec["immutable"])
    expected = set(columns) if action == "create" else editable if action == "update" else set()
    if set(values) != expected or set(key) != (set() if action == "create" else set(spec["key"])):
        raise ValueError("Submit exactly the editable fields; record identifiers cannot change.")
    if action in ("create", "delete") and not spec[action]:
        raise ValueError("Photo and video metadata are created and removed with the parent asset.")
    if action == "update" and not editable:
        raise ValueError("This record is fixed. Delete it and create a replacement if it is not referenced.")
    encoded = {k: literal(v, columns[k]) for k, v in values.items()}
    where = " AND ".join(f"`{k}` = {literal(key[k], columns[k])}" for k in spec["key"]) if key else ""
    if action == "create":
        fields = list(encoded)
        sql = f"INSERT INTO `{name}` (" + ", ".join(f"`{k}`" for k in fields) + ") VALUES (" + ", ".join(encoded.values()) + ");"
    elif action == "update":
        sql = f"UPDATE `{name}` SET " + ", ".join(f"`{k}` = {v}" for k, v in encoded.items()) + " WHERE " + where + ";"
    else:
        sql = f"DELETE FROM `{name}` WHERE {where};"
    # One connection holds the row lock until the write commits. Check the SELECT's
    # result to distinguish an already-deleted row from an unchanged UPDATE.
    script = sql if action == "create" else f"START TRANSACTION; SELECT 1 AS found FROM `{name}` WHERE {where} FOR UPDATE;\n{sql}\nCOMMIT;"
    result = db.run(script)
    if action != "create" and not any(line.strip() == "1" for line in result.splitlines()):
        raise ValueError("This record no longer exists. Refresh the list.")
    return {"saved": True, "sql": sql}
