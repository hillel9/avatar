-- Returning-user % for the top 20 active accounts (nvp1) — Avatar Videos, last 3 months (92 days)
WITH active_users AS (
    SELECT
        nvp1.ovp_raw.partner.partner_name AS pid_name,
        kuserId,
        COUNT(DISTINCT partition_date) AS active_days
    FROM nvp1.ovp_raw.application_events
    INNER JOIN nvp1.ovp_raw.partner ON partnerId = Id

    WHERE partition_date >= CURRENT_DATE - INTERVAL '92 days'
    AND kalturaApplication = 'Avatar Videos'
    AND partnerCrmId != 'Unknown'
    AND nvp1.ovp_raw.partner.partner_name NOT LIKE '%Kino%'
    AND nvp1.ovp_raw.partner.partner_name != 'Erika Collmann'
    AND nvp1.ovp_raw.partner.partner_name != 'Corey Peterson'

    GROUP BY 1, 2
),
top_accounts AS (
    SELECT pid_name
    FROM active_users
    GROUP BY 1
    ORDER BY COUNT(DISTINCT kuserId) DESC
    LIMIT 20
)

SELECT
    pid_name,
    ROUND((COUNT(DISTINCT CASE WHEN active_days >= 2 THEN kuserId END) * 100.0) / COUNT(DISTINCT kuserId)) AS returning_user_percentage
FROM active_users
WHERE pid_name IN (SELECT pid_name FROM top_accounts)

GROUP BY 1
ORDER BY 2 DESC
