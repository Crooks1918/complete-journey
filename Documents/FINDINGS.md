# Findings

Answers to the four questions in the stakeholder brief (`README.md`), using the question numbers in `ANALYST_QUESTIONS.md`.
Evidence: `sql/02_eda.sql` (section 0) and `sql/03_effect_of_campaign.sql` (section 1).

**Last updated:** 22 December 2026

| Brief question | Status |
|---|---|
| 1. Did campaigns change spend? | First results, not final: the control group is not matched yet |
| 2. Was it worth the cost? | Not started |
| 3. Who responds? | Not started |
| 4. Does the effect last? | Not started |

## Summary so far

- **There is no reliable evidence yet that campaigns raised spend.** Only 2 of 30 campaigns (18 and 20) show a clear positive lift, 4 show a clear negative one and 24 are inconclusive. None of the 6 clear results survives correction for testing 30 campaigns.
- **No campaign type shows a positive lift overall.** Types A and C are close to zero and Type B is negative.
- **These lifts could be biased.** Targeted households were already spending 1.7 to 6.5 times as much as control households before the campaigns started.
- **It is too early to recommend keeping or cutting any campaign type.** The next step is a matched control group.

## 0. Data foundations

### 0.1 Campaigns
There are 30 campaigns: 5 Type A, 19 Type B and 6 Type C. Most run for about 5 to 9 weeks. Campaign 15 is the outlier at 162 days (23 weeks).

Campaign size varies widely, from 12 to 1,133 households. Campaigns 8, 13 and 18 (all Type A) each targeted more than 1,000. Campaigns 1, 3, 15, 27 and 28 targeted fewer than 20 each, so their results are very uncertain.

### 0.2 Time before and after campaigns
The first campaign starts on day 224, so there are almost 32 weeks of transactions before any campaign. Every campaign has enough history for a pre-period as long as the campaign itself.

The data ends on day 711. Campaign 24 is scheduled to end on day 719, so its last 8 days are missing. Campaign 15 ends on day 708, leaving only 3 days afterwards. Neither can be used to test whether an effect lasts.

### 0.3 Overlapping campaigns
884 of the 1,584 targeted households (56%) were in more than one campaign at the same time. A change in their spend cannot be credited to one campaign alone.

### 0.4 Targeted and never-targeted households
916 of 2,500 households (37%) were never targeted. The two groups were very different before any campaign started:

| Median per household, before the first campaign | Targeted | Never targeted |
|---|---|---|
| Weekly spend | £34.36 | £8.09 |
| Weekly visits | 1.23 | 0.36 |
| Product categories bought | 79 | 31 |

This covers 2,496 households. The other 4 made their first purchase after the first campaign started.

**What it means:** campaigns went to customers who were already more engaged. Comparing the two groups directly would make campaigns look far more effective than they were.

### 0.5 Coupon redemptions
- 54% of coupon and campaign combinations (754 of 1,397) were never redeemed.
- Every redeemed coupon exists in the coupon table.
- Only 55% of the 2,318 redemptions link to a discounted purchase of a product that coupon covers:

| Outcome on the redemption day | Redemptions | Share |
|---|---|---|
| Linked to a discounted eligible product | 1,277 | 55.1% |
| Bought an eligible product, but the discount was on another product | 581 | 25.1% |
| No eligible product bought | 315 | 13.6% |
| Bought an eligible product, no coupon discount that day | 145 | 6.3% |

**What it means:** redemption is safer as a household-level flag (redeemed or not) than as a link to a specific purchase. This will limit how precisely discount cost can be assigned to campaigns in Brief Q2.

### 0.6 Transaction key
`BASKET_ID` + `PRODUCT_ID` is unique across all 2,595,732 rows, so it can be used as the key.

## 1. Did campaigns change spend?

### Method
Difference-in-differences: the change in weekly spend for targeted households, minus the change for control households over the same dates.

- **Targeted:** households sent that campaign.
- **Control:** households sent no campaign of any kind during that campaign or its pre-period.
- **Pre-period:** the same number of days as the campaign, ending the day before it starts.
- **Uncertainty:** 95% confidence intervals from standard errors.

### 1.1 and 1.2 Spend before and during campaigns
Average weekly spend per household, from 1.6. Campaigns are weighted by the number of households they targeted.

| Type | Group | Baseline (days 1 to 223) | Pre-period | During |
|---|---|---|---|---|
| A | Targeted | £39.49 | £55.95 | £56.58 |
| A | Control | £12.16 | £17.44 | £18.42 |
| B | Targeted | £49.44 | £80.00 | £78.91 |
| B | Control | £12.16 | £17.56 | £18.32 |
| C | Targeted | £53.34 | £83.74 | £84.96 |
| C | Control | £10.29 | £13.87 | £15.46 |

**What it means:** the large rise in spend comes before the campaigns, not during them, and it happens in both groups. Comparing baseline with campaign spend would wrongly credit campaigns with growth that had already happened.

### 1.3 Lift per campaign
Six campaigns have a 95% interval that excludes zero:

| Campaign | Type | Weekly lift per household | 95% interval | Total lift |
|---|---|---|---|---|
| 20 | C | +£5.27 | £0.45 to £10.09 | £13,039 |
| 18 | A | +£1.81 | £0.02 to £3.60 | £16,412 |
| 11 | B | -£5.15 | -£9.96 to -£0.34 | -£7,399 |
| 9 | B | -£6.45 | -£11.54 to -£1.36 | -£5,352 |
| 25 | B | -£7.17 | -£13.93 to -£0.41 | -£6,323 |
| 15 | C | -£18.55 | -£35.02 to -£2.09 | -£7,300 |

- With 30 campaigns, one or two would look significant by chance. None of these six survives correction for that.
- Campaign 18 has the larger total because it reached 1,133 households. Its lift per household is small and its interval only just excludes zero.
- Campaign 15 targeted only 17 households.
- The negative results do not prove that campaigns reduced spend. Households may have been targeted after a spell of unusually high spending and then returned to normal.

### 1.4 Were the groups comparable?
**Not on spending levels.** Before each campaign, targeted households spent 1.7 to 6.5 times as much per week as control. In 25 of 30 campaigns it was at least double.

Most of the gap comes from shopping more often: 1.6 to 2.8 trips a week for targeted households, against 0.4 to 1.1 for control. Basket values are much closer.

**Still open:** whether the two groups were on parallel trends. The current query compares levels, not trends.

### 1.5 Total spend or coupon-eligible products?
Measured per basket, for households that shopped both before and during the campaign.

- **Campaign 19** is the only one with a clear rise in total (+£5.62), coupon-eligible (+£0.46) and other products (+£5.16). 92% of its lift is from products without a coupon.
- **Campaigns 14 and 16** show clear falls in total spend per basket (-£3.27 and -£5.35), all from other products.
- **Campaign 13** shows a clear rise in other products only (+£1.10).
- No other campaign shows a clear change in coupon-eligible spend.

**What it means:** there is little sign that coupons raised spending on the products they covered. Campaign 19's rise is in spend per basket. Its weekly lift in 1.3 was inconclusive.

### 1.6 Lift by campaign type
Change from pre-period to during, per household per week:

| Type | Targeted change | Control change | Lift |
|---|---|---|---|
| A | +£0.63 | +£0.98 | -£0.35 |
| B | -£1.09 | +£0.76 | -£1.85 |
| C | +£1.22 | +£1.59 | -£0.37 |

**What it means:** no type shows a positive lift. Differences between types also reflect who was targeted, how long campaigns ran and when, so they are not purely the effect of campaign type.

## 2. Was it worth the cost?
Not started.

## 3. Who responds?
Not started.

## 4. Does the effect last?
Not started.

## Limitations
1. **The control group is not matched.** Control households spend far less, so they may not show what targeted households would have done without a campaign.
2. **Targeting was not random.** The retailer chose who to target.
3. **Campaigns overlap.** Targeted households may have been in other campaigns at the same time.
4. **Many comparisons were made.** Single significant results should be treated with caution.
5. **Lift is sales, not profit.** Discounts and margin are not included yet.

## Next steps
1. Match control households to targeted households on pre-period spend and trips, then rerun 1.3, 1.5 and 1.6.
2. Test whether pre-period trends were parallel (1.4).
3. Calculate discount cost and return per £1 for each campaign (Brief Q2).
