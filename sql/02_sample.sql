-- All names, events, file locations and permissions are fictional course data.
-- File URIs identify press-pool objects. They are not public download links.
-- The seed is all-or-nothing. A repeat run preserves demo entries and user edits.
-- Run after 01_schema.sql in the same selected database.
SET NAMES utf8mb4;
DELIMITER $$
-- Versioned routines let an earlier course database adopt the review table.
CREATE PROCEDURE IF NOT EXISTS seed_press_pool_v2()
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
    base_data: BEGIN
        IF EXISTS (SELECT 1 FROM press_event WHERE event_id = 1 AND event_title = 'Welcome reception')
           AND EXISTS (SELECT 1 FROM asset_version WHERE asset_id = 12 AND version_no = 2)
           AND EXISTS (SELECT 1 FROM media_outlet WHERE outlet_id = 1 AND outlet_name = 'Pacific News') THEN
            LEAVE base_data;
        END IF;
        IF EXISTS (SELECT 1 FROM press_event) OR EXISTS (SELECT 1 FROM contributor)
           OR EXISTS (SELECT 1 FROM media_outlet) OR EXISTS (SELECT 1 FROM use_category) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Use a fresh dedicated schema for this sample';
        END IF;

        INSERT INTO press_event (event_id, event_title, starts_at) VALUES
            (1, 'Welcome reception',    '2026-11-16 08:00:00'),
            (2, 'Ministerial dialogue', '2026-11-16 13:30:00'),
            (3, 'Press briefing',       '2026-11-17 10:00:00'),
            (4, 'Closing ceremony',     '2026-11-17 17:00:00'),
            (5, 'Farewell breakfast',   '2026-11-18 10:30:00');

        INSERT INTO contributor (contributor_id, display_name) VALUES
            (1, 'Mei Lin'), (2, 'Daniel Cho'), (3, 'Ari Reyes'), (4, 'Amelia Tan'),
            (5, 'Luca Park'), (6, 'Kai Morgan'), (7, 'Sora Ito'), (8, 'Noah Lim');

        INSERT INTO media_outlet (outlet_id, outlet_name) VALUES
            (1, 'Pacific News'), (2, 'Horizon TV'), (3, 'Summit Wire'), (4, 'Coast Daily');

        INSERT INTO use_category (use_category_id, category_name) VALUES
            (1, 'Website'), (2, 'Television'), (3, 'Print'), (4, 'Social media');

        INSERT INTO media_asset (asset_id, event_id, title, captured_at, asset_type) VALUES
            (1,  1, 'Leaders’ group portrait',       '2026-11-16 09:20:00', 'PHOTO'),
            (2,  1, 'Waterfront summit venue',       '2026-11-16 08:05:00', 'PHOTO'),
            (3,  1, 'Delegates arrive',              '2026-11-16 08:30:00', 'VIDEO'),
            (4,  2, 'Ministers at the roundtable',   '2026-11-16 14:15:00', 'PHOTO'),
            (5,  2, 'Opening address',               '2026-11-16 13:35:00', 'VIDEO'),
            (6,  2, 'Handshake in the corridor',     '2026-11-16 15:45:00', 'PHOTO'),
            (7,  3, 'Press briefing podium',         '2026-11-17 10:05:00', 'PHOTO'),
            (8,  3, 'Questions from the press',      '2026-11-17 10:32:00', 'VIDEO'),
            (9,  3, 'Cameras in the press room',     '2026-11-17 10:15:00', 'PHOTO'),
            (10, 4, 'Closing statement',             '2026-11-17 17:15:00', 'VIDEO'),
            (11, 4, 'Flags at dusk',                 '2026-11-17 17:50:00', 'PHOTO'),
            (12, 4, 'Summit highlights',             '2026-11-17 18:30:00', 'VIDEO');

        -- The asset trigger creates the subtype rows. Fill in the source metadata.
        UPDATE photograph SET focal_length_mm = 50,  exposure_seconds = 0.004000 WHERE asset_id = 1;
        UPDATE photograph SET focal_length_mm = 24,  exposure_seconds = 0.002000 WHERE asset_id = 2;
        UPDATE photograph SET focal_length_mm = 35,  exposure_seconds = 0.008000 WHERE asset_id = 4;
        UPDATE photograph SET focal_length_mm = 85,  exposure_seconds = 0.003125 WHERE asset_id = 6;
        UPDATE photograph SET focal_length_mm = 135, exposure_seconds = 0.005000 WHERE asset_id = 7;
        UPDATE photograph SET focal_length_mm = 28,  exposure_seconds = 0.010000 WHERE asset_id = 9;
        UPDATE photograph SET focal_length_mm = 70,  exposure_seconds = 0.020000 WHERE asset_id = 11;
        UPDATE video_clip SET capture_frame_rate = 50,     original_duration_seconds = 70.640  WHERE asset_id = 3;
        UPDATE video_clip SET capture_frame_rate = 25,     original_duration_seconds = 356.080 WHERE asset_id = 5;
        UPDATE video_clip SET capture_frame_rate = 29.970, original_duration_seconds = 154.121 WHERE asset_id = 8;
        UPDATE video_clip SET capture_frame_rate = 25,     original_duration_seconds = 228.320 WHERE asset_id = 10;
        UPDATE video_clip SET capture_frame_rate = 25,     original_duration_seconds = 90.000  WHERE asset_id = 12;

        INSERT INTO credit (asset_id, contributor_id, principal_role, credit_order) VALUES
            (1, 1, 'Photographer', 1), (1, 2, 'Photo editor', 2),
            (2, 4, 'Photographer', 1), (2, 1, 'Photo editor', 2),
            (3, 3, 'Camera operator', 1), (3, 2, 'Producer', 2),
            (4, 1, 'Photographer', 1), (4, 4, 'Photo editor', 2),
            (5, 3, 'Camera operator', 1), (5, 2, 'Producer', 2),
            (6, 5, 'Photographer', 1), (6, 1, 'Photo editor', 2),
            (7, 4, 'Photographer', 1), (7, 5, 'Photo editor', 2),
            (8, 3, 'Camera operator', 1), (8, 6, 'Sound engineer', 2),
            (9, 4, 'Photographer', 1), (9, 6, 'Photo editor', 2),
            (10, 3, 'Camera operator', 1), (10, 2, 'Producer', 2),
            (11, 5, 'Photographer', 1), (11, 4, 'Photo editor', 2),
            (12, 7, 'Video editor', 1), (12, 3, 'Camera operator', 2), (12, 6, 'Sound engineer', 3);

        INSERT INTO asset_version (asset_id, version_no, file_uri, created_at) VALUES
            (1, 1, 'pool://assets/1/v1.jpg',   '2026-11-16 09:22:00'),
            (1, 2, 'pool://assets/1/v2.jpg',   '2026-11-16 09:45:00'),
            (2, 1, 'pool://assets/2/v1.jpg',   '2026-11-16 08:10:00'),
            (3, 1, 'pool://assets/3/v1.mp4',   '2026-11-16 08:35:00'),
            (3, 2, 'pool://assets/3/v2.mp4',   '2026-11-16 09:10:00'),
            (4, 1, 'pool://assets/4/v1.jpg',   '2026-11-16 14:20:00'),
            (4, 2, 'pool://assets/4/v2.jpg',   '2026-11-16 14:35:00'),
            (5, 1, 'pool://assets/5/v1.mp4',   '2026-11-16 13:55:00'),
            (6, 1, 'pool://assets/6/v1.jpg',   '2026-11-16 15:47:00'),
            (7, 1, 'pool://assets/7/v1.jpg',   '2026-11-17 10:07:00'),
            (8, 1, 'pool://assets/8/v1.mp4',   '2026-11-17 10:40:00'),
            (8, 2, 'pool://assets/8/v2.mp4',   '2026-11-17 11:12:00'),
            (9, 1, 'pool://assets/9/v1.jpg',   '2026-11-17 10:17:00'),
            (10, 1, 'pool://assets/10/v1.mp4', '2026-11-17 17:25:00'),
            (11, 1, 'pool://assets/11/v1.jpg', '2026-11-17 17:55:00'),
            (12, 1, 'pool://assets/12/v1.mp4', '2026-11-17 19:00:00'),
            (12, 2, 'pool://assets/12/v2.mp4', '2026-11-17 20:15:00');

        INSERT INTO version_source (asset_id, version_no, source_asset_id, source_version_no) VALUES
            (1, 2, 1, 1), (3, 2, 3, 1), (4, 2, 4, 1), (8, 2, 8, 1),
            (12, 1, 3, 2), (12, 1, 5, 1), (12, 1, 8, 2),
            (12, 2, 12, 1), (12, 2, 10, 1);

        -- Demo clock: 18 November 2026, 10:00 UTC+08:00.
        -- The first three rows are the pairwise counterexample in Q7.
        -- Reserve (1,1,1,2) for the live form. Neither V2 nor another outlet covers V1.
        INSERT INTO publication_grant
            (asset_id, version_no, outlet_id, use_category_id, valid_from, valid_until) VALUES
            (1, 1, 1, 1, '2026-11-16 10:00:00', '2026-12-31 18:00:00'),
            (1, 1, 2, 2, '2026-11-16 10:00:00', '2026-12-31 18:00:00'),
            (1, 2, 1, 2, '2026-11-16 10:10:00', '2026-12-31 18:00:00'),
            (1, 2, 4, 3, '2026-11-16 11:00:00', '2026-11-25 18:00:00'),
            (2, 1, 1, 1, '2026-11-16 09:00:00', '2026-12-31 18:00:00'),
            (2, 1, 3, 4, '2026-11-17 08:00:00', '2026-11-24 16:00:00'),
            (3, 1, 2, 2, '2026-11-16 09:00:00', '2026-11-18 10:00:00'),
            (3, 2, 3, 1, '2026-11-16 10:15:00', '2026-12-31 18:00:00'),
            (4, 1, 4, 3, '2026-11-16 16:00:00', '2026-11-18 08:00:00'),
            (4, 2, 3, 4, '2026-11-16 17:00:00', '2026-12-31 18:00:00'),
            (5, 1, 1, 2, '2026-11-16 16:00:00', '2026-12-31 18:00:00'),
            (5, 1, 2, 2, '2026-11-16 17:00:00', '2026-11-25 18:00:00'),
            (7, 1, 4, 3, '2026-11-17 12:00:00', '2026-11-18 09:00:00'),
            (8, 1, 3, 1, '2026-11-17 11:00:00', '2026-11-18 13:00:00'),
            (8, 2, 1, 2, '2026-11-18 10:00:00', '2026-12-31 18:00:00'),
            (8, 2, 3, 4, '2026-11-17 14:00:00', '2026-11-23 09:00:00'),
            (10, 1, 2, 2, '2026-11-17 18:00:00', '2026-12-31 18:00:00'),
            (10, 1, 1, 1, '2026-11-17 18:00:00', '2026-12-31 18:00:00'),
            (11, 1, 4, 3, '2026-11-19 08:00:00', '2026-12-31 18:00:00'),
            (12, 1, 2, 2, '2026-11-17 20:00:00', '2026-11-28 19:00:00'),
            (12, 2, 1, 2, '2026-11-18 12:00:00', '2026-12-31 18:00:00'),
            (12, 2, 3, 4, '2026-11-19 07:00:00', '2026-12-31 18:00:00');
    END base_data;

    -- Also populate a newly added review table on an existing sample database.
    -- Preserve edited credits and any reviews already present.
    IF NOT EXISTS (SELECT 1 FROM credit_review)
       AND (SELECT COUNT(*) FROM credit
            WHERE (asset_id, contributor_id) IN ((1,1),(1,2),(2,1),(3,3))) = 4 THEN
        INSERT INTO credit_review (review_id, asset_id, contributor_id, decision) VALUES
            (1, 1, 1, 'Approved'),
            (2, 1, 2, 'Needs revision'),
            (3, 1, 2, 'Approved'),
            (4, 2, 1, 'Approved'),
            (5, 3, 3, 'Rejected'),
            (6, 3, 3, 'Approved');
    END IF;
    COMMIT;
END$$
DELIMITER ;

CALL seed_press_pool_v2();
