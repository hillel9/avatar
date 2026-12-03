-- Video creation methods for the top 20 active accounts (irp2) — Avatar Videos, last 3 months (92 days)
WITH top_accounts AS (
    SELECT partnerId
    FROM irp2.ovp_raw.application_events
    INNER JOIN irp2.ovp_raw.partner ON partnerId = Id
    WHERE partition_date >= CURRENT_DATE - INTERVAL '92 days'
    AND kalturaApplication = 'Avatar Videos'
    AND partnerCrmId != 'Unknown'
    AND irp2.ovp_raw.partner.partner_name NOT LIKE '%Kino%'
    GROUP BY 1
    ORDER BY COUNT(DISTINCT kuserId) DESC
    LIMIT 20
)

SELECT
eventVar3,
COUNT(*)
FROM irp2.ovp_raw.application_events

WHERE partition_date >= CURRENT_DATE - INTERVAL '92 days'
AND kalturaApplication = 'Avatar Videos'
AND eventVar2 = 'Select avatar video type'
AND partnerId IN (SELECT partnerId FROM top_accounts)

GROUP BY eventVar3
