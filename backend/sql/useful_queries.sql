-- Arrivo: handy queries for looking at the data as tables.
-- Run them in MySQL Workbench (local MySQL or TiDB) or in TiDB Cloud's SQL Editor.
USE arrivo;

-- 1. Staff accounts (no password hashes)
SELECT u.id, u.full_name, u.email, u.role, u.department, b.full_name AS backup_host, u.is_active
FROM users u
LEFT JOIN users b ON b.id = u.backup_user_id
ORDER BY u.role, u.full_name;

-- 2. All visits, newest first, with names instead of ids
SELECT v.id,
       COALESCE(vr.full_name, v.invite_email) AS visitor,
       vr.company,
       h.full_name                             AS host,
       v.visit_type,
       v.status,
       v.purpose,
       v.expected_arrival,
       v.arrived_at,
       v.host_met_at,
       v.checked_out_at,
       ROUND(v.wait_seconds / 60, 1)           AS wait_min,
       ROUND(v.meeting_seconds / 60, 1)        AS meeting_min
FROM visits v
LEFT JOIN visitors vr ON vr.id = v.visitor_id
JOIN users h ON h.id = v.host_id
ORDER BY v.expected_arrival DESC;

-- 3. Today's visits
SELECT v.id, COALESCE(vr.full_name, v.invite_email) AS visitor, h.full_name AS host, v.status, v.expected_arrival
FROM visits v
LEFT JOIN visitors vr ON vr.id = v.visitor_id
JOIN users h ON h.id = v.host_id
WHERE DATE(v.expected_arrival) = CURDATE()
ORDER BY v.expected_arrival;

-- 4. Waiting board: visitors on site now (design PDF, section 5)
SELECT v.id, vr.full_name AS visitor, vr.company, h.full_name AS host, v.status,
       v.arrived_at, v.ack_deadline, v.acknowledged_at
FROM visits v
JOIN visitors vr ON vr.id = v.visitor_id
JOIN users h ON h.id = v.host_id
WHERE v.status IN ('CHECKED_IN', 'ESCALATED', 'WITH_HOST')
ORDER BY v.arrived_at;

-- 5. Average waiting time per host, last 30 days (design PDF, section 5)
SELECT h.full_name AS host,
       COUNT(*) AS visits,
       ROUND(AVG(v.wait_seconds) / 60, 1) AS avg_wait_min,
       SUM(e.id IS NOT NULL) AS escalated
FROM visits v
JOIN users h ON h.id = v.host_id
LEFT JOIN escalations e ON e.visit_id = v.id
WHERE v.arrived_at >= NOW() - INTERVAL 30 DAY
GROUP BY h.id, h.full_name
ORDER BY avg_wait_min DESC;

-- 6. Escalations, with who should be called
SELECT e.id, vr.full_name AS visitor, h.full_name AS host, e.alternate_contact, e.created_at, e.resolved_at
FROM escalations e
JOIN visits v ON v.id = e.visit_id
JOIN visitors vr ON vr.id = v.visitor_id
JOIN users h ON h.id = v.host_id
ORDER BY e.created_at DESC;

-- 7. Visitors (people), most recent first
SELECT id, full_name, company, email, phone, created_at
FROM visitors
ORDER BY created_at DESC;

-- 8. Latest notifications (NULL user = all receptionists)
SELECT n.id, COALESCE(u.full_name, 'Reception') AS for_whom, n.type, n.message, n.is_read, n.created_at
FROM notifications n
LEFT JOIN users u ON u.id = n.user_id
ORDER BY n.id DESC
LIMIT 50;

-- 9. Activity log (audit trail): who did what
SELECT a.id, a.created_at, COALESCE(u.full_name, 'visitor/system') AS who, a.action, a.visit_id, a.details
FROM activity_logs a
LEFT JOIN users u ON u.id = a.user_id
ORDER BY a.id DESC
LIMIT 100;

-- 10. Settings
SELECT setting_key, setting_value, updated_at FROM settings;
