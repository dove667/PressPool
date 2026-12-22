-- Q1. Which bylines should the press desk publish for the welcome reception?
-- Preserve the assigned order even when a contributor has a smaller numeric ID.
SELECT a.asset_id, a.title, c.credit_order, p.display_name, c.principal_role
FROM press_event AS e
JOIN media_asset AS a ON a.event_id = e.event_id
JOIN credit AS c ON c.asset_id = a.asset_id
JOIN contributor AS p ON p.contributor_id = c.contributor_id
WHERE e.event_id = 1
ORDER BY a.asset_id, c.credit_order;

-- Q2. Which events still have no coverage, and how many assets and versions exist per event?
-- Count each work once even when the join expands it to several asset versions.
SELECT e.event_title,
       COUNT(DISTINCT a.asset_id) AS works,
       COUNT(DISTINCT CASE WHEN a.asset_type = 'PHOTO' THEN a.asset_id END) AS photos,
       COUNT(DISTINCT CASE WHEN a.asset_type = 'VIDEO' THEN a.asset_id END) AS videos,
       COUNT(v.version_no) AS versions
FROM press_event AS e
LEFT JOIN media_asset AS a ON a.event_id = e.event_id
LEFT JOIN asset_version AS v ON v.asset_id = a.asset_id
GROUP BY e.event_id, e.event_title, e.starts_at
ORDER BY e.starts_at, e.event_id;

-- Q3. Which versions may Pacific News broadcast on television at 10:00 on 18 November?
-- The opening instant is included and the expiry instant is excluded. All times are UTC+08.
SELECT g.asset_id, g.version_no, a.title, g.valid_from, g.valid_until
FROM publication_grant AS g
JOIN media_asset AS a ON a.asset_id = g.asset_id
JOIN media_outlet AS o ON o.outlet_id = g.outlet_id
JOIN use_category AS u ON u.use_category_id = g.use_category_id
WHERE o.outlet_name = 'Pacific News' AND u.category_name = 'Television'
  AND g.valid_from <= '2026-11-18 10:00:00' AND g.valid_until > '2026-11-18 10:00:00'
ORDER BY g.asset_id, g.version_no;

-- Q4. Which latest versions still need clearance at the demo time?
-- Only a grant for the same version and valid at this instant can remove it from the queue.
WITH ranked AS (
    SELECT v.asset_id, v.version_no,
           ROW_NUMBER() OVER (PARTITION BY v.asset_id ORDER BY v.created_at DESC, v.version_no DESC) AS rn
    FROM asset_version AS v
    WHERE v.created_at <= '2026-11-18 10:00:00'
)
SELECT r.asset_id, a.title, r.version_no
FROM ranked AS r
JOIN media_asset AS a ON a.asset_id = r.asset_id
WHERE r.rn = 1 AND NOT EXISTS (
    SELECT 1 FROM publication_grant AS g
    WHERE g.asset_id = r.asset_id AND g.version_no = r.version_no
      AND g.valid_from <= '2026-11-18 10:00:00' AND g.valid_until > '2026-11-18 10:00:00'
)
ORDER BY r.asset_id;

-- Q5. Which source versions went into Summit highlights V2, directly or through earlier edits?
-- Traverse backwards from (12,2). If a version occurs on several paths, show its shortest depth.
WITH RECURSIVE ancestry AS (
    SELECT source_asset_id AS asset_id, source_version_no AS version_no, 1 AS depth
    FROM version_source
    WHERE asset_id = 12 AND version_no = 2
    UNION ALL
    SELECT s.source_asset_id, s.source_version_no, t.depth + 1
    FROM ancestry AS t
    JOIN version_source AS s ON s.asset_id = t.asset_id AND s.version_no = t.version_no
)
SELECT MIN(t.depth) AS steps_back, t.asset_id, t.version_no, a.title
FROM ancestry AS t
JOIN media_asset AS a ON a.asset_id = t.asset_id
GROUP BY t.asset_id, t.version_no, a.title
ORDER BY steps_back, t.asset_id, t.version_no;

-- Q6. Who has more credited works than the average registered contributor?
-- Contributors still awaiting their first assignment are part of the reference population.
WITH workload AS (
    SELECT p.contributor_id, p.display_name, COUNT(c.asset_id) AS credited_works
    FROM contributor AS p
    LEFT JOIN credit AS c ON c.contributor_id = p.contributor_id
    GROUP BY p.contributor_id, p.display_name
)
SELECT display_name, credited_works,
       (SELECT ROUND(AVG(credited_works), 3) FROM workload) AS team_average
FROM workload
WHERE credited_works > (SELECT AVG(credited_works) FROM workload)
ORDER BY credited_works DESC, display_name, contributor_id;

-- Q7. Does Pacific News have television rights for the original portrait (A1 V1)?
-- Each pair has a witness. Only the last column tests all three endpoints in one grant.
-- Rerun after adding (1,1,1,2) with an active time window in the web form.
WITH active_grants AS (
    SELECT asset_id, version_no, outlet_id, use_category_id
    FROM publication_grant
    WHERE valid_from <= '2026-11-18 10:00:00' AND valid_until > '2026-11-18 10:00:00'
)
SELECT EXISTS (SELECT 1 FROM active_grants
               WHERE asset_id = 1 AND version_no = 1 AND outlet_id = 1) AS version_outlet,
       EXISTS (SELECT 1 FROM active_grants
               WHERE asset_id = 1 AND version_no = 1 AND use_category_id = 2) AS version_use,
       EXISTS (SELECT 1 FROM active_grants
               WHERE outlet_id = 1 AND use_category_id = 2) AS outlet_use,
       EXISTS (SELECT 1 FROM active_grants
               WHERE asset_id = 1 AND version_no = 1 AND outlet_id = 1 AND use_category_id = 2) AS exact_grant;

-- Q8. Which photographs used at least 70 mm, or which original clips lasted at least 150 seconds?
-- The technical desk needs one shortlist across the two disjoint subtypes.
SELECT a.asset_id, a.title, a.asset_type,
       CASE WHEN a.asset_type = 'PHOTO' THEN CONCAT(p.focal_length_mm, ' mm')
            ELSE CONCAT(v.original_duration_seconds, ' s') END AS technical_value
FROM media_asset AS a
LEFT JOIN photograph AS p ON p.asset_id = a.asset_id
LEFT JOIN video_clip AS v ON v.asset_id = a.asset_id
WHERE (a.asset_type = 'PHOTO' AND p.focal_length_mm >= 70)
   OR (a.asset_type = 'VIDEO' AND v.original_duration_seconds >= 150)
ORDER BY a.asset_id;
