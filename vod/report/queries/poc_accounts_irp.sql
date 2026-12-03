-- Top 20 active accounts (irp2) — Avatar Videos, last 3 months (92 days)
SELECT
irp2.ovp_raw.partner.partner_name AS pid_name,
`urlParts.domain` AS domain,
COUNT(DISTINCT `kuserId`) AS active_monthly_users,
COUNT(DISTINCT `customId1`) AS avatar_videos_projects,
MAX(partition_date) AS last_partition_date
FROM irp2.ovp_raw.application_events
INNER JOIN irp2.ovp_raw.partner ON partnerId = Id

WHERE partition_date >= CURRENT_DATE - INTERVAL '92 days'
AND kalturaApplication = 'Avatar Videos'
AND partnerCrmId != 'Unknown'
    AND irp2.ovp_raw.partner.partner_name NOT LIKE '%Kino%'

GROUP BY 1, 2
ORDER BY active_monthly_users DESC
LIMIT 20
