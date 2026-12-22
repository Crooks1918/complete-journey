-- 1.1 For each campaign, what is the average weekly spend per targeted household in the pre-period and during the campaign?
-- Comparing between households in the same campaign before any campaign (baseline), a pre-period before the campaign started and campaign days during the campaign.  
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

-- 1.2 What is the same figure for a control group of untargeted households? (not yet matched on pre-period spend or frequency)
-- Same logic as above, but now all houses that recieved the campaign are excluded. Houses with overlapping campaigns are also excluded. 
-- n contains households who did not recieve a campaign during the period 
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

-- CHANGED: every household x campaign pair where the household was NOT targeted
hh AS (
    SELECT p.campaign, a.household_key
    FROM periods p
    CROSS JOIN (SELECT DISTINCT household_key FROM transactions) a
     WHERE NOT EXISTS (
        SELECT 1
        FROM campaigns c
        JOIN periods o ON o.campaign = c.campaign
        WHERE c.household_key = a.household_key
          AND (c.campaign = p.campaign
               OR (o.start_day <= p.end_day AND o.end_day >= p.pre_start))
    )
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
-- All campaign averages are lowest during the baseline period (before any campaign) with varying amounts of lift or drop pre and during the campaign. 
-- All campaigns have a strong sample size of untargeted households (1000 - 2200) 
-- all pre-days equal campaign days so the pre-period is the same length as campaign days 

-- 1.3 What is the difference-in-differences lift per household per week, and in total, for each campaign?
-- Used households not included in any campaign during the campaign days are the control group. 
-- change records the difference in spend is between before and during, the difference between control and targeted is then attribvuted to the campaign
-- Confidence intervals calculated 
-- total lift is the difference caused by the campiagn multiplied by the number of targeted households and the number of weeks in the campaign.
WITH bounds AS (
    SELECT MAX(day) AS max_day FROM transactions
),

periods AS (
    SELECT
        c.campaign,
        c.description,
        c.start_day,
        LEAST(c.end_day, b.max_day)                                        AS end_day,
        LEAST(c.end_day, b.max_day) - c.start_day + 1                      AS camp_days,
        GREATEST(c.start_day - (LEAST(c.end_day, b.max_day) - c.start_day + 1), 1) AS pre_start,
        c.start_day - 1                                                    AS pre_end
    FROM campaign_desc c
    CROSS JOIN bounds b
),

targeted AS (
    SELECT DISTINCT campaign, household_key FROM campaigns
),

hh AS (
    -- targeted by this campaign
    SELECT campaign, household_key, 1 AS is_targeted
    FROM targeted

    UNION ALL

    -- control: no campaign of any kind in the pre or during period
    SELECT p.campaign, a.household_key, 0 AS is_targeted
    FROM periods p
    CROSS JOIN (SELECT DISTINCT household_key FROM transactions) a
    WHERE NOT EXISTS (
        SELECT 1
        FROM targeted c
        JOIN periods o ON o.campaign = c.campaign
        WHERE c.household_key = a.household_key
          AND o.start_day <= p.end_day
          AND o.end_day   >= p.pre_start
    )
),

hh_weekly AS (
    SELECT
        h.campaign,
        h.household_key,
        h.is_targeted,
        COALESCE(SUM(t.sales_value) FILTER (WHERE t.day <= p.pre_end), 0)
            / ((p.pre_end - p.pre_start + 1) / 7.0)   AS pre_weekly,
        COALESCE(SUM(t.sales_value) FILTER (WHERE t.day >= p.start_day), 0)
            / (p.camp_days / 7.0)                     AS during_weekly
    FROM hh h
    JOIN periods p USING (campaign)
    LEFT JOIN transactions t
           ON t.household_key = h.household_key
          AND t.day BETWEEN p.pre_start AND p.end_day
    GROUP BY h.campaign, h.household_key, h.is_targeted,
             p.pre_start, p.pre_end, p.start_day, p.camp_days
),

summary AS (
    SELECT
        campaign,
        COUNT(*) FILTER (WHERE is_targeted = 1)                                 AS n_targeted,
        COUNT(*) FILTER (WHERE is_targeted = 0)                                 AS n_control,
        AVG(pre_weekly) FILTER (WHERE is_targeted = 1)                          AS pre_t,
        AVG(pre_weekly) FILTER (WHERE is_targeted = 0)                          AS pre_c,
        AVG(during_weekly - pre_weekly) FILTER (WHERE is_targeted = 1)          AS change_t,
        AVG(during_weekly - pre_weekly) FILTER (WHERE is_targeted = 0)          AS change_c,
        VAR_SAMP(during_weekly - pre_weekly) FILTER (WHERE is_targeted = 1)     AS var_t,
        VAR_SAMP(during_weekly - pre_weekly) FILTER (WHERE is_targeted = 0)     AS var_c
    FROM hh_weekly
    GROUP BY campaign
)

SELECT
    s.campaign,
    p.description,
    s.n_targeted,
    s.n_control,
    p.camp_days,
    ROUND(s.change_t, 2)                                                   AS targeted_change,
    ROUND(s.change_c, 2)                                                   AS control_change,

    -- lift per household per week
    ROUND(s.change_t - s.change_c, 2)                                      AS did_weekly_lift,
    ROUND(s.change_t - s.change_c - 1.96 * SQRT(s.var_t / s.n_targeted + s.var_c / s.n_control), 2) AS weekly_ci_low,
    ROUND(s.change_t - s.change_c + 1.96 * SQRT(s.var_t / s.n_targeted + s.var_c / s.n_control), 2) AS weekly_ci_high,

    -- total lift = weekly lift x targeted households x campaign weeks
    ROUND((s.change_t - s.change_c) * s.n_targeted * p.camp_days / 7.0, 0) AS total_lift,
    ROUND((s.change_t - s.change_c - 1.96 * SQRT(s.var_t / s.n_targeted + s.var_c / s.n_control))
          * s.n_targeted * p.camp_days / 7.0, 0)                           AS total_ci_low,
    ROUND((s.change_t - s.change_c + 1.96 * SQRT(s.var_t / s.n_targeted + s.var_c / s.n_control))
          * s.n_targeted * p.camp_days / 7.0, 0)                           AS total_ci_high
FROM summary s
JOIN periods p USING (campaign)
ORDER BY s.campaign;
-- 6 of 30 campaigns have a 95% CI that excludes 0: 18 and 20 are positive; 9, 11, 15 and 25 are negative
-- The other 24 are inconclusive (CI includes 0). None of the 6 survives correction for testing 30 campaigns
-- Caveat: targeted households already spent far more than control before the campaign (see 1.4), so these lifts may be biased

-- 1.4 How different were targeted and control households in the pre-period? (compares levels, not trends)
WITH bounds AS (
    SELECT MAX(day) AS max_day FROM transactions
),

periods AS (
    SELECT
        c.campaign,
        c.description,
        c.start_day,
        LEAST(c.end_day, b.max_day)                                        AS end_day,
        GREATEST(c.start_day - (LEAST(c.end_day, b.max_day) - c.start_day + 1), 1) AS pre_start,
        c.start_day - 1                                                    AS pre_end
    FROM campaign_desc c
    CROSS JOIN bounds b
),

targeted AS (
    SELECT DISTINCT campaign, household_key FROM campaigns
),

hh AS (
    -- targeted by this campaign
    SELECT campaign, household_key, 1 AS is_targeted
    FROM targeted

    UNION ALL

    -- control: no campaign of any kind in the pre or during period
    SELECT p.campaign, a.household_key, 0 AS is_targeted
    FROM periods p
    CROSS JOIN (SELECT DISTINCT household_key FROM transactions) a
    WHERE NOT EXISTS (
        SELECT 1
        FROM targeted c
        JOIN periods o ON o.campaign = c.campaign
        WHERE c.household_key = a.household_key
          AND o.start_day <= p.end_day
          AND o.end_day   >= p.pre_start
    )
),

hh_pre AS (
    SELECT
        h.campaign,
        h.household_key,
        h.is_targeted,
        (p.pre_end - p.pre_start + 1) / 7.0   AS pre_weeks,
        COALESCE(SUM(t.sales_value), 0)       AS pre_spend,
        COUNT(DISTINCT t.basket_id)           AS pre_baskets
    FROM hh h
    JOIN periods p USING (campaign)
    LEFT JOIN transactions t
           ON t.household_key = h.household_key
          AND t.day BETWEEN p.pre_start AND p.pre_end
    GROUP BY h.campaign, h.household_key, h.is_targeted, p.pre_start, p.pre_end
),

summary AS (
    SELECT
        campaign,
        COUNT(*) FILTER (WHERE is_targeted = 1)                               AS n_targeted,
        COUNT(*) FILTER (WHERE is_targeted = 0)                               AS n_control,

        -- weekly spend per household
        AVG(pre_spend / pre_weeks) FILTER (WHERE is_targeted = 1)             AS weekly_t,
        AVG(pre_spend / pre_weeks) FILTER (WHERE is_targeted = 0)             AS weekly_c,

        -- baskets per household per week
        AVG(pre_baskets / pre_weeks) FILTER (WHERE is_targeted = 1)           AS trips_t,
        AVG(pre_baskets / pre_weeks) FILTER (WHERE is_targeted = 0)           AS trips_c,

        -- average basket value = group spend / group baskets
        SUM(pre_spend) FILTER (WHERE is_targeted = 1)
            / NULLIF(SUM(pre_baskets) FILTER (WHERE is_targeted = 1), 0)      AS basket_t,
        SUM(pre_spend) FILTER (WHERE is_targeted = 0)
            / NULLIF(SUM(pre_baskets) FILTER (WHERE is_targeted = 0), 0)      AS basket_c
    FROM hh_pre
    GROUP BY campaign
)

SELECT
    s.campaign,
    p.description,
    s.n_targeted,
    s.n_control,

    ROUND(s.weekly_t, 2)                                       AS targeted_weekly_spend,
    ROUND(s.weekly_c, 2)                                       AS control_weekly_spend,
    ROUND(s.weekly_t - s.weekly_c, 2)                          AS weekly_spend_diff,
    ROUND(s.weekly_t / NULLIF(s.weekly_c, 0), 2)               AS weekly_spend_ratio,

    ROUND(s.basket_t, 2)                                       AS targeted_avg_basket,
    ROUND(s.basket_c, 2)                                       AS control_avg_basket,
    ROUND(s.basket_t - s.basket_c, 2)                          AS avg_basket_diff,

    ROUND(s.trips_t, 2)                                        AS targeted_weekly_trips,
    ROUND(s.trips_c, 2)                                        AS control_weekly_trips,
    ROUND(s.trips_t - s.trips_c, 2)                            AS weekly_trips_diff
FROM summary s
JOIN periods p USING (campaign)
ORDER BY s.campaign;
-- Targeted households spent 1.7 to 6.5 times more per week than control in every campaign
-- Most of the gap comes from making more trips per week, with a smaller gap in basket value
-- The groups start far apart, so control may not show what targeted households would have done without the campaign

-- 1.5 Is the lift visible in total basket spend, or only in spend on coupon-eligible products?
WITH bounds AS (
    SELECT MAX(day) AS max_day FROM transactions
),

capped AS (
    SELECT c.campaign, c.description, c.start_day,
           LEAST(c.end_day, b.max_day) AS end_day
    FROM campaign_desc c
    CROSS JOIN bounds b
),

periods AS (
    SELECT
        *,
        end_day - start_day + 1                             AS camp_days,
        GREATEST(start_day - (end_day - start_day + 1), 1)  AS pre_start,
        start_day - 1                                       AS pre_end
    FROM capped
),

targeted AS (
    SELECT DISTINCT campaign, household_key FROM campaigns
),

-- DISTINCT matters: a product can be on several coupons in one campaign
eligible AS (
    SELECT DISTINCT campaign, product_id FROM coupons
),

hh AS (
    SELECT campaign, household_key, 1 AS is_targeted
    FROM targeted

    UNION ALL

    -- control: no campaign of any kind in the pre or during period
    SELECT p.campaign, a.household_key, 0 AS is_targeted
    FROM periods p
    CROSS JOIN (SELECT DISTINCT household_key FROM transactions) a
    WHERE NOT EXISTS (
        SELECT 1
        FROM targeted c
        JOIN periods o ON o.campaign = c.campaign
        WHERE c.household_key = a.household_key
          AND o.start_day <= p.end_day
          AND o.end_day   >= p.pre_start
    )
),

hh_spend AS (
    SELECT
        h.campaign,
        h.household_key,
        h.is_targeted,
        COUNT(DISTINCT t.basket_id) FILTER (WHERE t.day <= p.pre_end)    AS pre_baskets,
        COUNT(DISTINCT t.basket_id) FILTER (WHERE t.day >= p.start_day)  AS dur_baskets,
        (p.pre_end - p.pre_start + 1) / 7.0  AS pre_weeks,
        p.camp_days / 7.0                    AS camp_weeks,
        COALESCE(SUM(t.sales_value) FILTER (WHERE t.day <= p.pre_end), 0)                                    AS pre_total,
        COALESCE(SUM(t.sales_value) FILTER (WHERE t.day >= p.start_day), 0)                                  AS dur_total,
        COALESCE(SUM(t.sales_value) FILTER (WHERE t.day <= p.pre_end   AND e.product_id IS NOT NULL), 0)     AS pre_elig,
        COALESCE(SUM(t.sales_value) FILTER (WHERE t.day >= p.start_day AND e.product_id IS NOT NULL), 0)     AS dur_elig
    FROM hh h
    JOIN periods p USING (campaign)
    LEFT JOIN transactions t
           ON t.household_key = h.household_key
          AND t.day BETWEEN p.pre_start AND p.end_day
    LEFT JOIN eligible e
           ON e.campaign = h.campaign
          AND e.product_id = t.product_id
    GROUP BY h.campaign, h.household_key, h.is_targeted,
             p.pre_start, p.pre_end, p.camp_days
),

-- one row per household per spend type
hh_long AS (
    SELECT campaign, is_targeted, '1 total' AS spend_type,
           pre_total / pre_baskets AS pre_weekly,
           dur_total / dur_baskets AS during_weekly
    FROM hh_spend
    WHERE pre_baskets > 0 AND dur_baskets > 0
    UNION ALL
    SELECT campaign, is_targeted, '2 coupon-eligible',
           pre_elig / pre_baskets,
           dur_elig / dur_baskets
    FROM hh_spend
    WHERE pre_baskets > 0 AND dur_baskets > 0
    UNION ALL
    SELECT campaign, is_targeted, '3 other products',
           (pre_total - pre_elig) / pre_baskets,
           (dur_total - dur_elig) / dur_baskets
    FROM hh_spend
    WHERE pre_baskets > 0 AND dur_baskets > 0
),

summary AS (
    SELECT
        campaign,
        spend_type,
        COUNT(*) FILTER (WHERE is_targeted = 1)                              AS n_t,
        COUNT(*) FILTER (WHERE is_targeted = 0)                              AS n_c,
        AVG(pre_weekly) FILTER (WHERE is_targeted = 1)                       AS pre_t,
        AVG(during_weekly - pre_weekly) FILTER (WHERE is_targeted = 1)       AS change_t,
        AVG(during_weekly - pre_weekly) FILTER (WHERE is_targeted = 0)       AS change_c,
        VAR_SAMP(during_weekly - pre_weekly) FILTER (WHERE is_targeted = 1)  AS var_t,
        VAR_SAMP(during_weekly - pre_weekly) FILTER (WHERE is_targeted = 0)  AS var_c
    FROM hh_long
    GROUP BY campaign, spend_type
)

SELECT
    s.campaign,
    p.description,
    s.spend_type,
    ROUND(s.pre_t, 2)                                             AS targeted_pre_per_basket,
    ROUND(s.change_t, 2)                                          AS targeted_change,
    ROUND(s.change_c, 2)                                          AS control_change,
    ROUND(s.change_t - s.change_c, 2)                             AS did_basket_lift,
    ROUND(s.change_t - s.change_c - 1.96 * SQRT(s.var_t / s.n_t + s.var_c / s.n_c), 2) AS ci_low,
    ROUND(s.change_t - s.change_c + 1.96 * SQRT(s.var_t / s.n_t + s.var_c / s.n_c), 2) AS ci_high,
    ROUND(100 * (s.change_t - s.change_c) / NULLIF(s.pre_t, 0), 1) AS lift_pct_of_pre
FROM summary s
JOIN periods p USING (campaign)
ORDER BY s.campaign, s.spend_type;
-- Only campaign 19 has a positive impact across total spend, eligible products and other products 92% of the lift is from products without coupons.
-- Campaigns 14 and 16 show decreases in total spend per basket and other products with a slight lift in eligible products. 
-- Campaign 13 shows a clear rise in other products only rather than in total spend or eligible products.

-- 1.6 How does lift differ across campaign types A, B and C?
-- Targetted households were sent that campaign type and control were households that werent sent any campain during that campaign period or pre-period 
-- One household can be targetted by campaign and a control for a different campaihgn in the same campaign type. Therefore each can count multiple times per group 
-- Targetted groups were targetted for a reason, identified by the retailer 
WITH bounds AS (
    SELECT
        (SELECT MAX(day) FROM transactions)            AS max_day,
        (SELECT MIN(start_day) FROM campaign_desc) - 1 AS base_end
),

capped AS (
    SELECT c.campaign, c.description, c.start_day, b.base_end,
           LEAST(c.end_day, b.max_day) AS end_day
    FROM campaign_desc c
    CROSS JOIN bounds b
),

periods AS (
    SELECT
        *,
        end_day - start_day + 1                             AS camp_days,
        GREATEST(start_day - (end_day - start_day + 1), 1)  AS pre_start,
        start_day - 1                                       AS pre_end
    FROM capped
),

targeted AS (
    SELECT DISTINCT campaign, household_key FROM campaigns
),

hh AS (
    SELECT campaign, household_key, 'targeted' AS hh_group
    FROM targeted

    UNION ALL

    -- control: no campaign of any kind in the pre or during period
    SELECT p.campaign, a.household_key, 'control' AS hh_group
    FROM periods p
    CROSS JOIN (SELECT DISTINCT household_key FROM transactions) a
    WHERE NOT EXISTS (
        SELECT 1
        FROM targeted c
        JOIN periods o ON o.campaign = c.campaign
        WHERE c.household_key = a.household_key
          AND o.start_day <= p.end_day
          AND o.end_day   >= p.pre_start
    )
),

hh_weekly AS (
    SELECT
        h.campaign, h.household_key, h.hh_group,
        COALESCE(SUM(t.sales_value) FILTER (WHERE t.day BETWEEN 1 AND p.base_end), 0)
            / (p.base_end / 7.0)                         AS base_w,
        COALESCE(SUM(t.sales_value) FILTER (WHERE t.day BETWEEN p.pre_start AND p.pre_end), 0)
            / ((p.pre_end - p.pre_start + 1) / 7.0)      AS pre_w,
        COALESCE(SUM(t.sales_value) FILTER (WHERE t.day BETWEEN p.start_day AND p.end_day), 0)
            / (p.camp_days / 7.0)                        AS dur_w
    FROM hh h
    JOIN periods p USING (campaign)
    LEFT JOIN transactions t ON t.household_key = h.household_key
    GROUP BY h.campaign, h.household_key, h.hh_group,
             p.base_end, p.pre_start, p.pre_end, p.start_day, p.end_day, p.camp_days
),

per_campaign AS (
    SELECT campaign, hh_group,
           AVG(base_w) AS base_w, AVG(pre_w) AS pre_w, AVG(dur_w) AS dur_w
    FROM hh_weekly
    GROUP BY campaign, hh_group
),

-- weight each campaign by its number of targeted households
weights AS (
    SELECT campaign, COUNT(*) AS n_targeted
    FROM targeted
    GROUP BY campaign
)

SELECT
    p.description,
    c.hh_group,
    ROUND(SUM(c.base_w * w.n_targeted) / SUM(w.n_targeted), 2) AS baseline_weekly,
    ROUND(SUM(c.pre_w  * w.n_targeted) / SUM(w.n_targeted), 2) AS pre_weekly,
    ROUND(SUM(c.dur_w  * w.n_targeted) / SUM(w.n_targeted), 2) AS during_weekly
FROM per_campaign c
JOIN periods p USING (campaign)
JOIN weights w USING (campaign)
GROUP BY p.description, c.hh_group
ORDER BY p.description, c.hh_group DESC;
-- Type A: targeted spend rose 0.63 a week and control rose 0.98, so no positive lift
-- Type B: targeted spend fell 1.09 and control rose 0.76, a lift of -1.85
-- Type C: targeted spend rose 1.22 and control rose 1.59, so no positive lift
-- Targeted households spent more than control in all three periods, so the gap existed before the campaigns

