-- Top 20 active accounts (nvp1) — Avatar Videos, last 3 months (92 days)
SELECT
nvp1.ovp_raw.partner.partner_name AS pid_name,
`urlParts.domain` AS domain,
COUNT(DISTINCT `kuserId`) AS active_monthly_users,
COUNT(DISTINCT `customId1`) AS avatar_videos_projects,
MAX(partition_date) AS last_partition_date
FROM nvp1.ovp_raw.application_events
INNER JOIN nvp1.ovp_raw.partner ON partnerId = Id

WHERE partition_date >= CURRENT_DATE - INTERVAL '92 days'
AND kalturaApplication = 'Avatar Videos'
AND partnerCrmId != 'Unknown'
    AND nvp1.ovp_raw.partner.partner_name NOT LIKE '%Kino%'
    AND nvp1.ovp_raw.partner.partner_name != 'Erika Collmann'
    AND nvp1.ovp_raw.partner.partner_name != 'Corey Peterson'

GROUP BY 1, 2
ORDER BY active_monthly_users DESC
LIMIT 20
