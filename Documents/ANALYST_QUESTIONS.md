# Analyst questions

Breakdown of the stakeholder brief into answerable, SQL-testable questions.
Each section maps to a question in the brief.

## 0. Data foundations (answer before any analysis)
0.1 How many campaigns of each type are there, how long does each run, and
    how many households did each target?
0.2 Which campaigns start late enough to allow an 8-week pre-period, and
    which end early enough to allow a 4-week post-period?
0.3 How many households received more than one campaign at the same time?
0.4 What share of households were never targeted, and how do they compare
    with targeted households on pre-period spend, visit frequency and
    category breadth?
0.5 Do all redemptions in `coupon_redempt` have a matching row in
    `campaign_table`? Can each one be matched to a transaction line?
0.6 Is `BASKET_ID` + `PRODUCT_ID` unique in `transaction_data`?

## 1. Did campaigns change spend? (Brief Q1)
1.1 For each campaign, what is the average weekly spend per targeted
    household in the pre-period and during the campaign?
1.2 What is the same figure for a control group of untargeted households
    matched on pre-period spend and frequency?
1.3 What is the difference-in-differences lift per household per week,
    and in total, for each campaign?
1.4 Were targeted and control spend trends parallel in the pre-period?
1.5 Is the lift visible in total basket spend, or only in spend on
    coupon-eligible products?
1.6 How does lift differ across campaign types A, B and C?

## 2. Was it worth the cost? (Brief Q2)
2.1 What was the total discount per campaign, split into manufacturer
    (`COUPON_DISC`) and retailer (`COUPON_MATCH_DISC`) funding?
2.2 How much incremental revenue did each campaign generate per £1 of
    retailer-funded discount, and per £1 of total discount?
2.3 What gross margin would each campaign need in order to break even?
2.4 Does ranking campaigns by incremental return give a different order
    from ranking them by redemption rate?

## 3. Who responds? (Brief Q3)
3.1 How does lift vary by pre-period spend band, shopping frequency and
    history of using coupons before?
3.2 What share of redemptions were for products the household already
    bought in the pre-period (subsidised) versus new products (trial)?
3.3 Which segments redeem heavily but show no lift ("deal capturers")?
3.4 For the ~800 households with demographics, does lift differ by
    income or household composition? (Exploratory only, as this is a
    biased subsample.)

## 4. Does the effect last? (Brief Q4)
4.1 How does targeted-minus-control spend compare in the 4 weeks after a
    campaign ends?
4.2 Net of any dip after the campaign, what is each campaign's total lift
    (during + after)?

## 5. Recommendation
5.1 Applying the rule "keep if lift > 0 with confidence AND break-even
    margin < assumed margin", which campaign types should be kept, cut or
    redesigned?

## Open decisions
- [ ] Pre-period and post-period window lengths (default 8 and 4 weeks; check against campaign lengths in 0.1)
- [ ] Rule for households in overlapping campaigns (0.3)
- [ ] Control-group matching variables and method (1.2)
- [ ] Uncertainty method: bootstrap in DuckDB or standard error (5.1)
- [ ] Assumed gross margin for the break-even comparison (2.3)
