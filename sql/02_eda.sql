-- How many campaigns of each type are there, how long does each run, and how many households did each target?

SELECT * FROM campaign_desc
ORDER BY CAMPAIGN ASC;

SELECT DESCRIPTION, COUNT(CAMPAIGN) as num_campiagns 
FROM campaign_desc 
GROUP BY DESCRIPTION; 

SELECT CAMPAIGN, 
(END_DAY - START_DAY) AS campaign_length_days, 
ROUND((END_DAY - START_DAY)/7, 1) AS campaign_length_weeks
FROM campaign_desc
ORDER BY CAMPAIGN ASC; 

SELECT CAMPAIGN, COUNT(household_key) AS num_houses 
FROM campaigns 
GROUP BY CAMPAIGN
ORDER BY CAMPAIGN ASC; 

-- How long is the pre-period for each campaign? 

SELECT CAMPAIGN, 
START_DAY AS start_day, 
ROUND((START_DAY - 1) /7, 1) AS weeks_before_campaign 
FROM campaign_desc 
GROUP BY CAMPAIGN, START_DAY
ORDER BY weeks_before_campaign ASC; 

-- How many households received more than one campaign at the same time?

SELECT COUNT(a.household_key)
FROM campaigns a
LEFT JOIN campaign_desc b ON a.CAMPAIGN = b.CAMPAIGN
JOIN campaign_desc c ON b.CAMPAIGN = c.CAMPAIGN
WHERE b.START_DAY <= c.END_DAY AND c.START_DAY <= b.END_DAY;

-- What share of households were never targeted, and how do they compare with targeted households on pre-period spend, visit frequency and category breadth?

SELECT COUNT(a.household_key) 
FROM (SELECT DISTINCT household_key FROM transactions) a
LEFT JOIN campaigns b
  ON b.household_key = a.household_key
WHERE b.household_key IS NULL;

WITH window_txn AS (
    SELECT t.household_key, t.BASKET_ID, t.SALES_VALUE, p.COMMODITY_DESC
    FROM transactions t
    JOIN products p USING (PRODUCT_ID)
    WHERE t.DAY < (SELECT MIN(START_DAY) FROM campaign_desc)
),

hh AS (
    SELECT household_key,
           SUM(SALES_VALUE)               AS spend,
           COUNT(DISTINCT BASKET_ID)      AS visits,
           COUNT(DISTINCT COMMODITY_DESC) AS categories
    FROM window_txn
    GROUP BY household_key
),

labelled AS (
    SELECT hh.*,
           CASE WHEN EXISTS (SELECT 1 FROM campaigns c
                             WHERE c.household_key = hh.household_key)
                THEN 'targeted' ELSE 'never_targeted' END AS grp
    FROM hh
),

SELECT grp,
       COUNT(*) AS n,
       ROUND(MEDIAN(spend), 2) AS med_spend,
       ROUND(QUANTILE_CONT(spend, 0.25), 2) AS q1_spend,
       ROUND(QUANTILE_CONT(spend, 0.75), 2) AS q3_spend,
       ROUND(MEDIAN(visits), 2) AS med_visits,
       ROUND(MEDIAN(categories), 2) AS med_categories
FROM labelled
GROUP BY grp; 

-- Do all redemptions in `coupon_redempt` have a matching row in `campaign_table`? Can each one be matched to a transaction line?
-- Is `BASKET_ID` + `PRODUCT_ID` unique in `transaction_data`? 