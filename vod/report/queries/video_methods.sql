-- Video creation methods for the top 20 active accounts (nvp1) — Avatar Videos, last 3 months (92 days)
WITH top_accounts AS (
    SELECT partnerId
    FROM nvp1.ovp_raw.application_events
    INNER JOIN nvp1.ovp_raw.partner ON partnerId = Id
    WHERE partition_date >= CURRENT_DATE - INTERVAL '92 days'
    AND kalturaApplication = 'Avatar Videos'
    AND partnerCrmId != 'Unknown'
    AND nvp1.ovp_raw.partner.partner_name NOT LIKE '%Kino%'
    AND nvp1.ovp_raw.partner.partner_name != 'Erika Collmann'
    AND nvp1.ovp_raw.partner.partner_name != 'Corey Peterson'
    GROUP BY 1
    ORDER BY COUNT(DISTINCT kuserId) DESC
    LIMIT 20
)

SELECT
eventVar3,
COUNT(*)
FROM nvp1.ovp_raw.application_events

WHERE partition_date >= CURRENT_DATE - INTERVAL '92 days'
AND kalturaApplication = 'Avatar Videos'
AND eventVar2 = 'Select avatar video type'
AND partnerId IN (SELECT partnerId FROM top_accounts)

GROUP BY eventVar3
