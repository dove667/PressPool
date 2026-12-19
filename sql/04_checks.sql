-- Run in a separate client session after loading the sample. Test data is rolled back.
-- A failing assertion raises SQLSTATE 45000. The handler rolls back unexpected errors, too.
SET NAMES utf8mb4;
DELIMITER $$
CREATE PROCEDURE IF NOT EXISTS check_press_pool_v2()
BEGIN
    DECLARE subtype_created, wrong_subtype, missing_subtype, bad_order,
            duplicate_grant, bad_window, bad_reference, backward_edge,
            moved_time, start_included, end_excluded, grant_inserted,
            missing_credit, bad_decision, grant_before_file INT DEFAULT 0;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
    INSERT INTO media_asset (asset_id, event_id, title, captured_at, asset_type)
    VALUES (4294967290, 1, 'Temporary integrity probe', '2026-11-16 09:00:00', 'PHOTO');
    SET subtype_created = EXISTS (SELECT 1 FROM photograph WHERE asset_id = 4294967290)
                      AND NOT EXISTS (SELECT 1 FROM video_clip WHERE asset_id = 4294967290);

    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' SET wrong_subtype = 1;
        INSERT INTO video_clip (asset_id) VALUES (4294967290);
    END;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' SET missing_subtype = 1;
        DELETE FROM photograph WHERE asset_id = 4294967290;
    END;

    INSERT INTO credit VALUES (4294967290, 1, 'Photographer', 1);
    BEGIN
        DECLARE CONTINUE HANDLER FOR 1062 SET bad_order = 1;
        INSERT INTO credit VALUES (4294967290, 2, 'Photo editor', 1);
    END;
    -- The asset and contributor both exist, but the pair has no credit.
    BEGIN
        DECLARE CONTINUE HANDLER FOR 1452 SET missing_credit = 1;
        INSERT INTO credit_review VALUES (4294967290, 4294967290, 2, 'Approved');
    END;
    BEGIN
        -- Strict mode rejects an invalid ENUM. The CHECK also rejects the
        -- empty ENUM value produced by permissive mode.
        DECLARE CONTINUE HANDLER FOR 1265, 3819 SET bad_decision = 1;
        INSERT INTO credit_review VALUES (4294967291, 4294967290, 1, 'Pending');
    END;

    INSERT INTO asset_version (asset_id, version_no, file_format, created_at) VALUES
        (4294967290, 1, 'jpg', '2026-11-16 09:03:00'),
        (4294967290, 2, 'jpg', '2026-11-16 09:06:00');
    INSERT INTO version_source VALUES (4294967290, 2, 4294967290, 1);
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' SET backward_edge = 1;
        INSERT INTO version_source VALUES (4294967290, 1, 4294967290, 2);
    END;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' SET moved_time = 1;
        UPDATE asset_version SET created_at = '2026-11-17 12:00:00'
        WHERE asset_id = 4294967290 AND version_no = 1;
    END;

    INSERT INTO publication_grant VALUES
        (4294967290, 1, 1, 1, '2026-11-18 10:00:00', '2026-11-18 11:00:00');
    SELECT COUNT(*),
           MAX(valid_from <= '2026-11-18 10:00:00' AND valid_until > '2026-11-18 10:00:00'),
           NOT MAX(valid_from <= '2026-11-18 11:00:00' AND valid_until > '2026-11-18 11:00:00')
    INTO grant_inserted, start_included, end_excluded
    FROM publication_grant WHERE asset_id = 4294967290;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 1062 SET duplicate_grant = 1;
        INSERT INTO publication_grant VALUES
            (4294967290, 1, 1, 1, '2026-11-19 10:00:00', '2026-11-19 11:00:00');
    END;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 3819 SET bad_window = 1;
        INSERT INTO publication_grant VALUES
            (4294967290, 1, 1, 2, '2026-11-18 10:00:00', '2026-11-18 10:00:00');
    END;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 1452 SET bad_reference = 1;
        INSERT INTO publication_grant VALUES
            (4294967290, 3, 1, 1, '2026-11-18 10:00:00', '2026-11-18 11:00:00');
    END;
    -- The file was created at 09:03, so a grant that starts at 08:00 is impossible.
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' SET grant_before_file = 1;
        INSERT INTO publication_grant VALUES
            (4294967290, 1, 2, 1, '2026-11-16 08:00:00', '2026-11-16 09:00:00');
    END;
    ROLLBACK;

    IF EXISTS (SELECT 1 FROM media_asset WHERE asset_id = 4294967290) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Temporary data still exists';
    END IF;
    IF NOT (subtype_created AND wrong_subtype AND missing_subtype AND bad_order
            AND duplicate_grant AND bad_window AND bad_reference AND backward_edge
            AND moved_time AND start_included AND end_excluded AND grant_inserted
            AND missing_credit AND bad_decision AND grant_before_file) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A press-pool integrity assertion failed';
    END IF;
    SELECT '15 / 15 passed' AS integrity_tests, 'Rolled back' AS test_records;
END$$
DELIMITER ;
CALL check_press_pool_v2();

-- Review the actual column definitions and defaults in the selected schema.
SELECT table_name, column_name, column_type, is_nullable, column_default, column_key
FROM information_schema.columns
WHERE table_schema = DATABASE()
  AND table_name IN ('press_event','contributor','media_asset','photograph','video_clip',
                     'credit','credit_review','asset_version','version_source','media_outlet','use_category',
                     'publication_grant')
ORDER BY table_name, ordinal_position;
