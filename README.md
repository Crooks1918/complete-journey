# Campaign Effectiveness Analysis: dunnhumby The Complete Journey 

## Stakeholder brief

**From:** Head of CRM & Loyalty

**To:** Data Analyst, Customer Insight team

**Subject:** Which of our coupon campaigns actually worked?

### Background
Over the last two years we have run 30 direct marketing campaigns to our
loyalty households, ranging from personalised coupon mailings (Type A) to
broader coupon drops (Types B and C). We currently judge campaigns on coupon
redemption rate, and by that measure most of them look like a success.

I'm not convinced. A lot of the coupons seem to go to customers who already
buy those products every week, so we may be giving away margin for sales we
would have made anyway. Before we set next year's CRM budget, I need to know
which campaigns genuinely changed what customers spent.

### The ask
Tell me which campaigns were effective, meaning they drove spend we would not
otherwise have had, and whether that extra spend justified the discounts we
gave away.

Specifically:
1. Did households that received a campaign spend more than they would have
   without it? By how much, per campaign and per campaign type?
2. What did each campaign cost us in discounts, and what did we get back for
   every £1 of discount?
3. Which types of household respond to campaigns, and which just redeem
   coupons without changing their behaviour?
4. Does any uplift last after a campaign ends, or do customers simply bring
   forward purchases they were going to make anyway?

### Decisions this will inform
- Which campaign types to keep, cut or redesign next year
- Whether to change who we target, and how
- Whether redemption rate should remain our headline KPI

### What's available
- Two years of transaction data for 2,500 loyalty households
- Campaign membership, campaign dates, coupon details and redemptions
- Product hierarchy, plus in-store display and weekly mailer flags
- Demographics for roughly a third of households

### Known constraints
- We do not have product margin or cost data. Where profit matters, state
  your assumptions clearly.
- Manufacturer coupons are reimbursed by the manufacturer; our own cost is
  the coupon-match and loyalty discounts. Be explicit about which cost you use.
- Campaign targeting was not random, so a simple before-and-after comparison
  won't convince the board. I need to know how confident we can be in each number.

### Deliverables
1. A short written summary with a clear recommendation per campaign type
2. An interactive dashboard my team can use to compare campaigns, filter by
   household segment and see cost against return
3. Reproducible SQL so the analysis can be rerun on future campaigns
