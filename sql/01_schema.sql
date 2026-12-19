-- APEC press pool | MySQL 8.0.29+ | Run in a dedicated, selected schema.
-- Execute as a script in MySQL Workbench or the mysql client (uses DELIMITER).
-- DATETIME values are local civil times in the host city's UTC+08:00 zone.
-- All identifiers are supplied by the caller. The DDL never drops user data.
SET NAMES utf8mb4;

CREATE TABLE IF NOT EXISTS press_event (
    event_id    INT UNSIGNED PRIMARY KEY,
    event_title VARCHAR(120) NOT NULL,
    starts_at   DATETIME NOT NULL,
    CONSTRAINT ck_event_title CHECK (CHAR_LENGTH(TRIM(event_title)) > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS contributor (
    contributor_id INT UNSIGNED PRIMARY KEY,
    display_name   VARCHAR(100) NOT NULL,
    CONSTRAINT ck_display_name CHECK (CHAR_LENGTH(TRIM(display_name)) > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS media_asset (
    asset_id    INT UNSIGNED PRIMARY KEY,
    event_id    INT UNSIGNED NOT NULL,
    title       VARCHAR(160) NOT NULL,
    captured_at DATETIME NOT NULL,
    asset_type  ENUM('PHOTO','VIDEO') NOT NULL,
    CONSTRAINT fk_asset_event FOREIGN KEY (event_id) REFERENCES press_event(event_id),
    CONSTRAINT ck_asset_title CHECK (CHAR_LENGTH(TRIM(title)) > 0),
    CONSTRAINT ck_asset_kind CHECK (asset_type IN ('PHOTO','VIDEO')),
    INDEX ix_asset_event_time (event_id, captured_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- A subtype row exists at intake. Camera metadata may arrive later.
CREATE TABLE IF NOT EXISTS photograph (
    asset_id         INT UNSIGNED PRIMARY KEY,
    focal_length_mm  DECIMAL(7,2) NULL DEFAULT NULL,
    exposure_seconds DECIMAL(10,6) NULL DEFAULT NULL,
    CONSTRAINT fk_photo_asset FOREIGN KEY (asset_id) REFERENCES media_asset(asset_id)
        ON DELETE CASCADE,
    CONSTRAINT ck_photo_focal CHECK (focal_length_mm > 0),
    CONSTRAINT ck_photo_exposure CHECK (exposure_seconds > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS video_clip (
    asset_id                  INT UNSIGNED PRIMARY KEY,
    capture_frame_rate        DECIMAL(7,3) NULL DEFAULT NULL,
    original_duration_seconds DECIMAL(10,3) NULL DEFAULT NULL,
    CONSTRAINT fk_clip_asset FOREIGN KEY (asset_id) REFERENCES media_asset(asset_id)
        ON DELETE CASCADE,
    CONSTRAINT ck_clip_rate CHECK (capture_frame_rate > 0),
    CONSTRAINT ck_clip_duration CHECK (original_duration_seconds > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS credit (
    asset_id       INT UNSIGNED NOT NULL,
    contributor_id INT UNSIGNED NOT NULL,
    principal_role VARCHAR(60) NOT NULL,
    credit_order   SMALLINT UNSIGNED NOT NULL,
    PRIMARY KEY (asset_id, contributor_id),
    CONSTRAINT uq_byline_position UNIQUE (asset_id, credit_order),
    CONSTRAINT fk_credit_asset FOREIGN KEY (asset_id) REFERENCES media_asset(asset_id),
    CONSTRAINT fk_credit_person FOREIGN KEY (contributor_id) REFERENCES contributor(contributor_id),
    CONSTRAINT ck_credit_order CHECK (credit_order > 0),
    CONSTRAINT ck_credit_role CHECK (CHAR_LENGTH(TRIM(principal_role)) > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Each review checks one specific byline credit. The same credit may be
-- reviewed again without overwriting the previous decision.
CREATE TABLE IF NOT EXISTS credit_review (
    review_id      INT UNSIGNED NOT NULL PRIMARY KEY,
    asset_id       INT UNSIGNED NOT NULL,
    contributor_id INT UNSIGNED NOT NULL,
    decision       ENUM('Approved','Needs revision','Rejected') NOT NULL,
    CONSTRAINT fk_review_credit FOREIGN KEY (asset_id, contributor_id)
        REFERENCES credit(asset_id, contributor_id),
    CONSTRAINT ck_review_decision CHECK (decision IN ('Approved','Needs revision','Rejected'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- A file is one version of a work. Its URI is derived from the version key and
-- the file format, so a version has no identifier of its own.
CREATE TABLE IF NOT EXISTS asset_version (
    asset_id    INT UNSIGNED NOT NULL,
    version_no  SMALLINT UNSIGNED NOT NULL,
    file_format ENUM('jpg','mp4') NOT NULL,
    file_uri    VARCHAR(255) COLLATE utf8mb4_bin
                GENERATED ALWAYS AS (CONCAT('pool://assets/', asset_id, '/v', version_no, '.', file_format)) STORED NOT NULL,
    created_at  DATETIME NOT NULL,
    PRIMARY KEY (asset_id, version_no),
    CONSTRAINT fk_version_asset FOREIGN KEY (asset_id) REFERENCES media_asset(asset_id),
    CONSTRAINT ck_version_no CHECK (version_no > 0),
    CONSTRAINT ck_version_format CHECK (file_format IN ('jpg','mp4'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- An edge points from a derivative to one direct source. Both endpoints are
-- version keys. The original files have no outgoing edges.
CREATE TABLE IF NOT EXISTS version_source (
    asset_id          INT UNSIGNED NOT NULL,
    version_no        SMALLINT UNSIGNED NOT NULL,
    source_asset_id   INT UNSIGNED NOT NULL,
    source_version_no SMALLINT UNSIGNED NOT NULL,
    PRIMARY KEY (asset_id, version_no, source_asset_id, source_version_no),
    CONSTRAINT fk_lineage_child FOREIGN KEY (asset_id, version_no)
        REFERENCES asset_version(asset_id, version_no),
    CONSTRAINT fk_lineage_source FOREIGN KEY (source_asset_id, source_version_no)
        REFERENCES asset_version(asset_id, version_no)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS media_outlet (
    outlet_id   INT UNSIGNED PRIMARY KEY,
    outlet_name VARCHAR(120) NOT NULL,
    CONSTRAINT uq_outlet_name UNIQUE (outlet_name),
    CONSTRAINT ck_outlet_name CHECK (CHAR_LENGTH(TRIM(outlet_name)) > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS use_category (
    use_category_id INT UNSIGNED PRIMARY KEY,
    category_name   VARCHAR(60) NOT NULL,
    CONSTRAINT uq_use_name UNIQUE (category_name),
    CONSTRAINT ck_use_name CHECK (CHAR_LENGTH(TRIM(category_name)) > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- One current grant window for each complete triple of version, outlet and use.
-- Half-open intervals allow an exact and unambiguous expiry test.
CREATE TABLE IF NOT EXISTS publication_grant (
    asset_id        INT UNSIGNED NOT NULL,
    version_no      SMALLINT UNSIGNED NOT NULL,
    outlet_id       INT UNSIGNED NOT NULL,
    use_category_id INT UNSIGNED NOT NULL,
    valid_from      DATETIME NOT NULL,
    valid_until     DATETIME NOT NULL,
    PRIMARY KEY (asset_id, version_no, outlet_id, use_category_id),
    CONSTRAINT fk_grant_version FOREIGN KEY (asset_id, version_no)
        REFERENCES asset_version(asset_id, version_no),
    CONSTRAINT fk_grant_outlet FOREIGN KEY (outlet_id) REFERENCES media_outlet(outlet_id),
    CONSTRAINT fk_grant_use FOREIGN KEY (use_category_id) REFERENCES use_category(use_category_id),
    CONSTRAINT ck_grant_window CHECK (valid_from < valid_until),
    INDEX ix_grant_search (outlet_id, use_category_id, valid_until, valid_from)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

DELIMITER $$

-- A new asset creates exactly one subtype. The guards keep the inherited
-- identities stable. InnoDB cascades from a parent bypass child DELETE triggers.
CREATE TRIGGER IF NOT EXISTS asset_create_subtype AFTER INSERT ON media_asset
FOR EACH ROW
BEGIN
    IF NEW.asset_type = 'PHOTO' THEN
        INSERT INTO photograph (asset_id) VALUES (NEW.asset_id);
    ELSE
        INSERT INTO video_clip (asset_id) VALUES (NEW.asset_id);
    END IF;
END$$

CREATE TRIGGER IF NOT EXISTS asset_keep_kind BEFORE UPDATE ON media_asset
FOR EACH ROW
BEGIN
    IF OLD.asset_type <> NEW.asset_type THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'An asset cannot switch subtype';
    END IF;
END$$

CREATE TRIGGER IF NOT EXISTS photo_match_kind BEFORE INSERT ON photograph
FOR EACH ROW
BEGIN
    IF NOT EXISTS (SELECT 1 FROM media_asset WHERE asset_id = NEW.asset_id AND asset_type = 'PHOTO') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Photograph needs a PHOTO parent';
    END IF;
END$$

CREATE TRIGGER IF NOT EXISTS clip_match_kind BEFORE INSERT ON video_clip
FOR EACH ROW
BEGIN
    IF NOT EXISTS (SELECT 1 FROM media_asset WHERE asset_id = NEW.asset_id AND asset_type = 'VIDEO') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Video clip needs a VIDEO parent';
    END IF;
END$$

CREATE TRIGGER IF NOT EXISTS photo_keep_identity BEFORE UPDATE ON photograph
FOR EACH ROW
BEGIN
    IF OLD.asset_id <> NEW.asset_id THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Photo identity is inherited';
    END IF;
END$$

CREATE TRIGGER IF NOT EXISTS clip_keep_identity BEFORE UPDATE ON video_clip
FOR EACH ROW
BEGIN
    IF OLD.asset_id <> NEW.asset_id THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Video identity is inherited';
    END IF;
END$$

CREATE TRIGGER IF NOT EXISTS photo_keep_subtype BEFORE DELETE ON photograph
FOR EACH ROW SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Remove the parent asset instead'$$

CREATE TRIGGER IF NOT EXISTS clip_keep_subtype BEFORE DELETE ON video_clip
FOR EACH ROW SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Remove the parent asset instead'$$

-- Every edge travels strictly backwards in time, so a cycle is impossible.
-- Both timestamps and the identities in a provenance edge are immutable.
CREATE TRIGGER IF NOT EXISTS version_keep_time BEFORE UPDATE ON asset_version
FOR EACH ROW
BEGIN
    IF OLD.created_at <> NEW.created_at THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Version creation time is immutable';
    END IF;
END$$

CREATE TRIGGER IF NOT EXISTS lineage_time_order BEFORE INSERT ON version_source
FOR EACH ROW
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM asset_version AS src
        JOIN asset_version AS dst
          ON dst.asset_id = NEW.asset_id AND dst.version_no = NEW.version_no
        WHERE src.asset_id = NEW.source_asset_id
          AND src.version_no = NEW.source_version_no
          AND src.created_at < dst.created_at
        FOR SHARE
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A source must exist and predate its derivative';
    END IF;
END$$

CREATE TRIGGER IF NOT EXISTS lineage_keep_endpoints BEFORE UPDATE ON version_source
FOR EACH ROW SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Replace a source link by deleting and reinserting it'$$

-- A file cannot be published before it exists. The version key is valid here
-- because the foreign key rejects a grant for a version that does not exist.
CREATE TRIGGER IF NOT EXISTS grant_after_file BEFORE INSERT ON publication_grant
FOR EACH ROW
BEGIN
    IF NEW.valid_from < (SELECT created_at FROM asset_version
                         WHERE asset_id = NEW.asset_id AND version_no = NEW.version_no) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A grant cannot start before its file version exists';
    END IF;
END$$

CREATE TRIGGER IF NOT EXISTS grant_keep_after_file BEFORE UPDATE ON publication_grant
FOR EACH ROW
BEGIN
    IF NEW.valid_from < (SELECT created_at FROM asset_version
                         WHERE asset_id = NEW.asset_id AND version_no = NEW.version_no) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A grant cannot start before its file version exists';
    END IF;
END$$

DELIMITER ;
