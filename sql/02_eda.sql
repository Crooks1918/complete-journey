-- 1. How many campaigns of each type are there, how long does each run, and how many households did each target?

-- How many campaigns are there, and what are their types?
SELECT * FROM campaign_desc
ORDER BY CAMPAIGN ASC;
-- 30 camopaigns across 3 types 

-- How many campaigns of each type are there?
SELECT DESCRIPTION, COUNT(CAMPAIGN) as num_campiagns 
FROM campaign_desc 
GROUP BY DESCRIPTION; 
-- Type A: 5, Type B: 19, Type C: 6

-- How many days/weeks did campaigns run for?
SELECT CAMPAIGN, 
(END_DAY - START_DAY + 1) AS campaign_length_days, 
ROUND((END_DAY - START_DAY + 1)/7, 1) AS campaign_length_weeks
FROM campaign_desc
ORDER BY CAMPAIGN ASC; 
-- 14 of the 30 campaigns last 5 weeks or less. The longest run for 23 weeks (campaign 15) and 10 weeks (campaign 20).

-- How many households did each campaign target?
SELECT CAMPAIGN, COUNT(household_key) AS num_houses 
FROM campaigns 
GROUP BY CAMPAIGN
ORDER BY CAMPAIGN ASC; 
-- Campaigns 8, 13 and 18 each targeted over 1,000 households. 14 of the 30 targeted between 150 and 400, and 5 targeted fewer than 20.

-- 2. How long is the pre-period for each campaign? 

SELECT CAMPAIGN, 
START_DAY AS start_day, 
ROUND((START_DAY - 1) /7, 1) AS weeks_before_campaign 
FROM campaign_desc 
GROUP BY CAMPAIGN, START_DAY
ORDER BY weeks_before_campaign ASC; 
-- The first campaign started on day 224, so there are almost 32 weeks of transactions before any campaign.


-- 3.How many households received more than one campaign at the same time?
SELECT COUNT(DISTINCT a.household_key) AS num_hh_overlapping_campaigns
FROM campaigns a
JOIN campaigns a2
  ON a2.household_key = a.household_key
 AND a2.CAMPAIGN > a.CAMPAIGN          -- different campaign, each pair once
JOIN campaign_desc b ON b.CAMPAIGN = a.CAMPAIGN
JOIN campaign_desc c ON c.CAMPAIGN = a2.CAMPAIGN
WHERE b.START_DAY <= c.END_DAY
  AND c.START_DAY <= b.END_DAY;
-- 884 households received more than one campaign at the same time. 

-- 4. What share of households were never targeted, and how do they compare with targeted households on pre-period spend, visit frequency and category breadth?
-- Assumption: All households have transactions 

-- How many houses were never targeted by any campaign?
SELECT COUNT(a.household_key) AS num_never_targeted
FROM (SELECT DISTINCT household_key FROM transactions) a
LEFT JOIN campaigns b
  ON b.household_key = a.household_key
WHERE b.household_key IS NULL;
-- 916 houses

-- How do targeted and never-targeted households compare on pre-period spend, visit frequency and category breadth per week?
WITH window_txn AS (
    SELECT t.household_key, t.BASKET_ID, t.SALES_VALUE, p.COMMODITY_DESC, t.DAY
    FROM transactions t
    JOIN products p USING (PRODUCT_ID)
    WHERE t.DAY < (SELECT MIN(START_DAY) FROM campaign_desc)
),

hh AS (
    SELECT household_key,
           SUM(SALES_VALUE)               AS spend,
           COUNT(DISTINCT BASKET_ID)      AS visits,
           COUNT(DISTINCT COMMODITY_DESC) AS categories,
           ((SELECT MIN(START_DAY) FROM campaign_desc) - MIN(DAY)) / 7.0 AS weeks
    FROM window_txn
    GROUP BY household_key
),

labelled AS (
    SELECT hh.*,
           spend  / weeks AS spend_pw,
           visits / weeks AS visits_pw,
           CASE WHEN EXISTS (SELECT 1 FROM campaigns c
                             WHERE c.household_key = hh.household_key)
                THEN 'targeted' ELSE 'never_targeted' END AS grp
    FROM hh
)

SELECT grp,
       COUNT(*) AS n,
       ROUND(MEDIAN(spend_pw), 2) AS med_spend_pw,
       ROUND(QUANTILE_CONT(spend_pw, 0.25), 2) AS q1_spend_pw,
       ROUND(QUANTILE_CONT(spend_pw, 0.75), 2) AS q3_spend_pw,
       ROUND(MEDIAN(visits_pw), 2) AS med_visits_pw,
       ROUND(MEDIAN(categories), 2) AS med_categories
FROM labelled
GROUP BY grp;
-- Targeted households spend more, visit more often and buy across more categories than never-targeted households before any campaign started.

-- Checking the number of houses
SELECT COUNT(DISTINCT (household_key)) AS total_houses 
FROM transactions; 
-- 1583 + 913 = 2496, which does not match the 2500 households in transactions

-- Checking that 4 houses made purchases after the first campaign started 
SELECT d.household_key,
       MIN(t.day) AS first_day,
       MAX(t.day) AS last_day
FROM dim_household d
JOIN transactions t USING (household_key)
WHERE NOT EXISTS (
    SELECT 1
    FROM transactions p
    WHERE p.household_key = d.household_key
      AND p.day < (SELECT MIN(start_day) FROM campaign_desc)
)
GROUP BY d.household_key
ORDER BY first_day;
-- 4 households made their first purchase after the first campaign started. Only 1 of them (1581) was targeted by a campaign.

-- 5. Do all redemptions in `coupon_redempt` have a matching row in `campaign_table`? Can each one be matched to a transaction line?

-- How many coupons were not redeemed? 
SELECT COUNT(a.coupon_upc) AS num_coupons_not_redeemed 
FROM (SELECT DISTINCT  COUPON_UPC FROM coupons) a 
LEFT JOIN coupon_redeem b 
  ON b.COUPON_UPC = a.COUPON_UPC 
WHERE b.COUPON_UPC IS NULL; 
-- 579 coupons were never redeemed.

-- How many coupons are there? A coupon can be used on multiple products 
SELECT COUNT(DISTINCT(COUPON_UPC)) AS total_coupons
FROM COUPONS;  
-- 1135 different coupons in total.

-- are coupons unique to a campaign
SELECT COUNT(DISTINCT(COUPON_UPC, CAMPAIGN)) AS unique_coupons 
FROM COUPONS; 
-- 1,397 unique coupon/campaign pairs from 1,135 coupons, so some coupons are used in more than one campaign.

-- Are all coupons redeemed 
SELECT COUNT(*) AS total_pairs,
       COUNT(*) FILTER (WHERE NOT EXISTS (
           SELECT 1 FROM coupon_redeem b
           WHERE b.COUPON_UPC = a.COUPON_UPC AND b.CAMPAIGN = a.CAMPAIGN)) AS not_redeemed,
       ROUND(100.0 * not_redeemed / total_pairs, 1) AS pct_not_redeemed
FROM (SELECT DISTINCT COUPON_UPC, CAMPAIGN FROM coupons) a;
-- 54% of of unqiue coupons were not redeemed 

-- Checking for redemptions without coupons 
SELECT COUNT(COUPON_UPC) FROM coupon_redeem r
WHERE NOT EXISTS (SELECT 1 FROM coupons c WHERE c.COUPON_UPC = r.COUPON_UPC);
-- 0 redemptions without coupons

-- What is the spread of redemptions across campigns and campaign types
SELECT a.CAMPAIGN,
       d.DESCRIPTION AS campaign_type,
       COUNT(b.COUPON_UPC) AS redemptions
FROM (SELECT DISTINCT COUPON_UPC, CAMPAIGN FROM coupons) a
LEFT JOIN coupon_redeem b USING (COUPON_UPC, CAMPAIGN)
LEFT JOIN campaign_desc d ON d.CAMPAIGN = a.CAMPAIGN
GROUP BY a.CAMPAIGN, d.DESCRIPTION
ORDER BY redemptions DESC;
-- Type A coupons have a larger number of redeemed coupons than Type B and Type C coupons (however Type B and C may still have a higher redemption rate) 

-- Do all redemptions link to a transaction 
CREATE OR REPLACE TABLE redemption_checks AS
WITH r AS (
    SELECT ROW_NUMBER() OVER (ORDER BY household_key, DAY, COUPON_UPC, CAMPAIGN) AS redemption_id, *
    FROM coupon_redeem
),

checks AS (
    SELECT r.*,
-- 1. EXACT MATCH (strongest evidence)
    EXISTS (SELECT 1 FROM coupons c JOIN transactions t USING (PRODUCT_ID)
            WHERE c.COUPON_UPC = r.COUPON_UPC AND c.CAMPAIGN = r.CAMPAIGN
              AND t.household_key = r.household_key AND t.DAY = r.DAY
              AND t.COUPON_DISC < 0)                         AS exact_match,

    -- 2. NEAR-DAY MATCH
    -- Same as exact_match, but allows the purchase to be up to 1 day either side,
    -- in case the redemption and purchase dates are recorded differently.
    EXISTS (SELECT 1 FROM coupons c JOIN transactions t USING (PRODUCT_ID)
            WHERE c.COUPON_UPC = r.COUPON_UPC AND c.CAMPAIGN = r.CAMPAIGN
              AND t.household_key = r.household_key
              AND ABS(t.DAY - r.DAY) <= 1
              AND t.COUPON_DISC < 0)                         AS near_day_match,

    -- 3. ANY COUPON DISCOUNT THAT DAY
    -- Ignores the product. Did the household get any coupon discount on that day?
    -- Catches basket-level coupons or discounts recorded on a different line.
    EXISTS (SELECT 1 FROM transactions t
            WHERE t.household_key = r.household_key AND t.DAY = r.DAY
              AND t.COUPON_DISC < 0)                         AS any_disc_that_day,

    -- 4. ANY PURCHASE THAT DAY
    -- Weakest check. Did the household buy anything at all that day?
    -- FALSE means the redemption has no transaction to link to.
    EXISTS (SELECT 1 FROM transactions t
            WHERE t.household_key = r.household_key AND t.DAY = r.DAY) AS any_txn_that_day,

    -- 5. BOUGHT AN ELIGIBLE PRODUCT (discounted or not)
    -- Same product link as exact_match, but without the discount condition.
    -- Separates "bought the product, discount on another line" from
    -- "never bought a product this coupon covers".
    EXISTS (SELECT 1 FROM coupons c JOIN transactions t USING (PRODUCT_ID)
            WHERE c.COUPON_UPC = r.COUPON_UPC AND c.CAMPAIGN = r.CAMPAIGN
              AND t.household_key = r.household_key AND t.DAY = r.DAY) AS bought_eligible,

    -- 6. MATCH DISCOUNT THAT DAY
    -- Was a COUPON_MATCH_DISC (store matching a manufacturer coupon) applied that day? 
    -- Tests whether missing discounts were recorded in this column.
    EXISTS (SELECT 1 FROM transactions t
            WHERE t.household_key = r.household_key AND t.DAY = r.DAY
              AND t.COUPON_MATCH_DISC < 0)                   AS any_match_disc
    FROM r
)
SELECT * FROM checks; 

-- Group breakdowns plus flags 
SELECT
    CASE WHEN exact_match       THEN '1 exact match'
         WHEN near_day_match    THEN '2 off by a day'
         WHEN any_disc_that_day THEN '3 discount, wrong product'
         WHEN any_txn_that_day  THEN '4 shopped, no discount'
         ELSE                        '5 no transaction that day'
    END AS outcome,
    bought_eligible,
    any_match_disc,
    COUNT(*) AS n,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct
FROM redemption_checks
GROUP BY outcome, bought_eligible, any_match_disc
ORDER BY outcome, bought_eligible DESC, any_match_disc DESC;
-- bought_eligible: they bought, on the redemption day, a product covered by the specific coupon redeemed in that row (that code and that campaign, according to the coupons table). 
-- any_match_disc: The store contributed to the coupon offer (for a £1 coupon manufacturer may pay 75p and the store 25p) 
-- 1,277 of 2,318 redemptions (55%) match a discounted purchase of an eligible product. 
-- None were off by a day, and every redemption has a transaction on that day.

-- group summary 
SELECT CASE
         WHEN exact_match         THEN 'linked'
         WHEN NOT bought_eligible THEN 'Q1 no eligible product'
         WHEN any_disc_that_day   THEN 'Q2 discount other line'
         ELSE                          'Q3 eligible, no discount'
       END AS grp,
       COUNT(*) AS n,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct
FROM redemption_checks
GROUP BY grp
ORDER BY grp;
-- 315 redemtpions where the product does not match the coupons stated product 
-- 581 redemptions had a discount on another product that day, but not the coupon's product 
-- 145 had an eligible product but did not get a discount 
-- The rest all had linked transactions with coupon redemtions

-- Investigating No eligible products bought 
-- outcome 3 + false/true (192), outcome 3 + false/false (101), outcome 4 + false/false (22)
-- did the household ever buy one of the coupon's products, on any day?

SELECT EXISTS (SELECT 1 FROM coupons c JOIN transactions t USING (PRODUCT_ID)
               WHERE c.COUPON_UPC = rc.COUPON_UPC AND c.CAMPAIGN = rc.CAMPAIGN
                 AND t.household_key = rc.household_key) AS ever_bought_eligible,
       COUNT(*) AS n
FROM redemption_checks rc
WHERE NOT bought_eligible
GROUP BY ALL;
-- For 207 redemptions the household bought an eligible product on another day. For 108 it never bought one.e

-- for the 207, how far was the nearest eligible purchase from the redemption day? 
WITH gaps AS (
    SELECT rc.redemption_id,
           MIN(ABS(t.DAY - rc.DAY))                     AS days_to_nearest,
           ARG_MIN(t.DAY - rc.DAY, ABS(t.DAY - rc.DAY)) AS signed_gap   -- negative = bought before redeeming
    FROM redemption_checks rc
    JOIN coupons c ON c.COUPON_UPC = rc.COUPON_UPC AND c.CAMPAIGN = rc.CAMPAIGN
    JOIN transactions t ON t.PRODUCT_ID = c.PRODUCT_ID
                       AND t.household_key = rc.household_key
    WHERE NOT rc.bought_eligible
    GROUP BY rc.redemption_id
)
SELECT CASE WHEN days_to_nearest <= 7  THEN '1 within a week'
            WHEN days_to_nearest <= 30 THEN '2 within a month'
            ELSE                            '3 over a month'
       END AS gap_band,
       COUNT(*) AS n,
       COUNT(*) FILTER (WHERE signed_gap < 0) AS bought_before
FROM gaps
GROUP BY gap_band
ORDER BY gap_band;
-- Of the 207, only 22 bought within a week of redeeming. 145 are more than a month away, and 105 of those bought before redeeming. 
-- This isn't a date-recording problem.

-- Are unlinked redemptions concentrated in a few campaigns, or spread across many? 
WITH q1 AS (
    SELECT rc.redemption_id,
           EXISTS (SELECT 1 FROM coupons c JOIN transactions t USING (PRODUCT_ID)
                   WHERE c.COUPON_UPC = rc.COUPON_UPC AND c.CAMPAIGN = rc.CAMPAIGN
                     AND t.household_key = rc.household_key) AS ever_bought_eligible
    FROM redemption_checks rc
    WHERE NOT rc.bought_eligible
)
SELECT rc.CAMPAIGN,
       d.DESCRIPTION                                   AS campaign_type,
       COUNT(*)                                        AS total_redemptions,
       COUNT(q1.redemption_id)                         AS q1_unlinked,
       COUNT(*) FILTER (WHERE NOT q1.ever_bought_eligible) AS never_bought,
       ROUND(100.0 * q1_unlinked / total_redemptions, 1)   AS pct_unlinked
FROM redemption_checks rc
LEFT JOIN q1 USING (redemption_id)
LEFT JOIN campaign_desc d USING (CAMPAIGN)
GROUP BY ALL
ORDER BY q1_unlinked DESC;
-- Most of the are Type A campaigns but still have lower rates in comparison to B and C campaign types 
-- B and C rates run between 20 and 35% but with 7-60 redemptions each, so the sample sizes are small.

-- Investigating discount on other products 
-- outcome 3 + true/true (389), outcome 3 + true/false (192)

WITH q2 AS (
    SELECT * FROM redemption_checks
    WHERE NOT exact_match AND bought_eligible AND any_disc_that_day
)
SELECT
    -- was the discounted line in the same category as a coupon product?
    EXISTS (
        SELECT 1
        FROM transactions t
        JOIN products pt USING (PRODUCT_ID)
        JOIN coupons c   ON c.COUPON_UPC = q2.COUPON_UPC AND c.CAMPAIGN = q2.CAMPAIGN
        JOIN products pc ON pc.PRODUCT_ID = c.PRODUCT_ID
        WHERE t.household_key = q2.household_key AND t.DAY = q2.DAY
          AND t.COUPON_DISC < 0
          AND pt.COMMODITY_DESC = pc.COMMODITY_DESC
    ) AS same_category,
    -- did they redeem more than one coupon that day?
    (SELECT COUNT(*) FROM coupon_redeem x
     WHERE x.household_key = q2.household_key AND x.DAY = q2.DAY) > 1 AS multi_redeem_day,
    COUNT(*) AS n
FROM q2
GROUP BY ALL
ORDER BY same_category DESC, multi_redeem_day;
-- 449 (77%) were on days when the household redeemed more than one coupon.
-- 105 are have differetn categories on different days so unexplainable 

-- 6. Is `BASKET_ID` + `PRODUCT_ID` unique in `transaction_data` to be used as a composite primary key? 

SELECT COUNT(*)                                AS total_rows,
       COUNT(DISTINCT (BASKET_ID, PRODUCT_ID)) AS distinct_pairs,
       total_rows - distinct_pairs             AS duplicate_rows
FROM transactions;
-- Unique across all transactions with no duplicates means 
-- use redemption as a household level treated flag 