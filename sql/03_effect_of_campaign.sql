-- 1.1 For each campaign, what is the average weekly spend per targeted household in the pre-period and during the campaign?
-- Comparing between households in the same campaign before any campaign (baseline) a pre-period before the campaign started and campaign days during the campaign.  
-- The pre-period is the same length as campaign days, baseline is 223 days for each campiagn 
-- If pre-days does not equal campaign days then the pre-window hit day 1 and was cut short 
-- For the earliest campaigns there will be overlap between the 3 groups 
WITH periods AS (
    SELECT
        campaign,
        description,
        start_day,
        end_day,
        end_day - start_day + 1                                   AS camp_days,
        1                                                         AS base_start,
        (SELECT MIN(start_day) FROM campaign_desc) - 1            AS base_end,
        GREATEST(start_day - (end_day - start_day + 1), 1)        AS pre_start,
        start_day - 1                                             AS pre_end
    FROM campaign_desc
),

hh AS (
    SELECT DISTINCT campaign, household_key
    FROM campaigns
),

hh_spend AS (
    SELECT
        h.campaign,
        h.household_key,
        COALESCE(SUM(t.sales_value) FILTER (WHERE t.day BETWEEN p.base_start AND p.base_end), 0) AS base_spend,
        COALESCE(SUM(t.sales_value) FILTER (WHERE t.day BETWEEN p.pre_start  AND p.pre_end),  0) AS pre_spend,
        COALESCE(SUM(t.sales_value) FILTER (WHERE t.day BETWEEN p.start_day  AND p.end_day),  0) AS dur_spend
    FROM hh h
    JOIN periods p USING (campaign)
    LEFT JOIN transactions t
           ON t.household_key = h.household_key
    GROUP BY h.campaign, h.household_key
)

SELECT
    p.campaign,
    p.description,
    COUNT(*)                                   AS n_households,
    p.base_end - p.base_start + 1              AS base_days,
    p.pre_end  - p.pre_start  + 1              AS pre_days,
    p.camp_days,
    ROUND(AVG(s.base_spend) / ((p.base_end - p.base_start + 1) / 7.0), 2)          AS baseline_weekly,
    ROUND(AVG(s.pre_spend)  / NULLIF((p.pre_end - p.pre_start + 1) / 7.0, 0), 2)   AS pre_weekly,
    ROUND(AVG(s.dur_spend)  / (p.camp_days / 7.0), 2)                              AS during_weekly
FROM hh_spend s
JOIN periods p USING (campaign)
GROUP BY p.campaign, p.description, p.base_start, p.base_end,
         p.pre_start, p.pre_end, p.camp_days
ORDER BY p.campaign;
-- No pre-days reach day 1 so all campaigns have the same pre-period length as campaign days.  
-- The earliest campaigns have overlapping pre-periods, but this is not a problem since we are only looking at the average spend per household in each campaign.


-- 1.2 What is the same figure for a control group of untargeted households matched on pre-period spend and frequency?
-- 1.3 What is the difference-in-differences lift per household per week, and in total, for each campaign?
-- 1.4 Were targeted and control spend trends parallel in the pre-period?
-- 1.5 Is the lift visible in total basket spend, or only in spend on coupon-eligible products?
-- 1.6 How does lift differ across campaign types A, B and C?
