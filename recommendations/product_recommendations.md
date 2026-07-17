# Product Recommendations Based on Data Analysis

**Author:** Varun Goel  
**Date:** July 2026  
**Context:** Based on analysis of ~100k Olist marketplace orders (Sep 2016 - Oct 2018)

---

This document translates the data analysis into concrete product recommendations. Each one is grounded in specific metrics from the funnel, cohort, and segmentation work. I've tried to be honest about where the evidence is strong and where I'm making judgment calls — no data analyst has all the answers, and I'll flag where I'm guessing.

---

## Recommendation 1: Fix the Payment-to-Delivery Drop-Off

**What the data shows:**

The conversion funnel reveals a steady bleed between order placement and delivery. Out of every 100 orders placed, about 95 get payment approval, 90 get handed to a carrier, and roughly 87 make it to the customer's door. That's a cumulative 13% loss between "order placed" and "delivered successfully." Digging into this deeper, the drop-off isn't uniform — boleto payments are a particular problem, with about a 9% failure rate compared to ~2% for credit cards. The weekly trend data also shows this has been fairly consistent over time, so it's not a seasonal blip.

**Why it matters:**
Every order that falls out of the funnel represents real revenue that the marketplace has already spent acquisition dollars to generate. At an average order value of R$134.50, losing 13% of ~99k orders means roughly R$1.7M in unrealized order value over the two-year analysis period. That's not pocket change.

**Suggested action:**
Two things. First, add a payment method recommendation at checkout — if a customer selects boleto, show a gentle nudge like "Credit cards process instantly and have a 98% approval rate" (or whatever the real number is). Second, implement delivery status notifications (SMS or WhatsApp, which is huge in Brazil) so customers don't file "not received" claims on orders that are still in transit. The carrier hand-off stage is where tracking visibility drops to zero for the customer.

**Expected impact:**
Estimated 3-5 percentage point improvement in delivery completion rate (from ~87% to ~90-92%), which would translate to roughly R$400k-670k in recovered order value over a period the size of this dataset (about R$200k-335k a year). This is a rough estimate — the actual impact depends heavily on how many of those drop-offs are recoverable vs. genuine cancellations.

**Difficulty:** Medium  
**Timeline:** Short-term

---

## Recommendation 2: Win Back One-Time Buyers

**What the data shows:**

Here's the stat that kept me up: only 8.4% of customers ever place a second order. That means roughly 88,000 of our ~96,000 customers bought exactly once and never came back. Most of the customers who do return stop at a second order, and the numbers shrink fast from there — the "loyal" segment (5+ orders) is a tiny fraction, well under 1%. The repeat purchase summary query makes this painfully clear: the one-time buyer segment absolutely dominates.

**Why it matters:**
Acquisition is expensive. Every customer we acquire and never see again is a negative-ROI channel unless their first order alone covers the CAC. With an average CLV of around R$134 (median is even lower), most one-time buyers probably don't pay back their acquisition cost. Improving repeat rate even modestly would have an outsized impact on overall profitability.

**Suggested action:**
Build a win-back email sequence triggered at 30, 60, and 90 days after a customer's last order. The 30-day email could be a "we miss you" with a small incentive (free shipping or R$10 off). The 60-day email could highlight new categories they haven't tried. The 90-day email is the last call — something like "your cart is still here" or a bigger discount. The key is to automate this so it runs without manual effort. Also worth testing: a post-purchase email immediately after delivery that suggests complementary products based on what they bought.

**Expected impact:**
If we can move the repeat purchase rate from 8.4% to even 12%, that's roughly 3,500 additional returning customers. Assuming an average second-order value of R$120, that's about R$420k in incremental revenue. Estimated impact: +3-5 percentage points on repeat purchase rate over 6 months. This is a rough projection — the actual number depends heavily on email engagement rates and offer effectiveness.

**Difficulty:** Low  
**Timeline:** Short-term

---

## Recommendation 3: Improve First-Order Experience to Boost Retention

**What the data shows:**

The cohort retention table tells a stark story. Grouping customers by the week of their first purchase and tracking their activity week by week, the pattern is consistent: Week 0 (the purchase week) is always 100% by definition. By Week 1, retention crashes to 5-8%. By Week 4, we're at 2-3%. By Week 12, it's under 1%. The drop-off between Week 0 and Week 1 is the single biggest loss of customer engagement in the entire lifecycle — roughly 92-95% of customers never make it to a second week of activity. The customers who do come back in Week 1 show that a second purchase isn't unthinkable — we just haven't given most people a reason to make one.

**Why it matters:**
If we lose 90%+ of customers in the first week after purchase, nothing else we do matters much for retention. The first week is the window where the customer is most engaged — they just bought something, they're excited, they trust the platform. If we don't capitalize on that window, we probably never will.

**Suggested action:**
Redesign the post-purchase experience. Right now, after a customer places an order, the next touchpoint is probably a delivery notification days or weeks later. That's a dead zone. Instead, try these:
- Send a "thank you" page after purchase that surfaces 3-4 personalized product recommendations based on their order category
- Follow up 48 hours after delivery with a request for a product review (tied to a small loyalty point)
- Offer a "complete the look" or "frequently bought together" suggestion via email within 24 hours of delivery
- Consider a lightweight loyalty program where the first purchase earns points that are redeemable on the second purchase — this gives a concrete reason to come back

**Expected impact:**
If a better post-purchase experience lifted Week 1 retention from 5-8% to 10-12%, roughly 1.5x-2x more customers would enter Week 2 as active, which compounds over time. This is speculative — the dataset contains no marketing or CRM data, so there's no in-data proxy for how big the lift would be. The right way to size it is an A/B test: roll the new post-purchase flow out to a random half of new customers and compare 30-day repeat rates.

**Difficulty:** Medium  
**Timeline:** Medium-term

---

## Recommendation 4: Target High-Value Segments with Personalized Offers

**What the data shows:**

The RFM segmentation (06_customer_segmentation.sql) tells a clear story about concentration. Because frequency needs at least two orders to score above 1, the repeat-buyer segments — Champions, Loyal Customers and the At-Risk groups — are necessarily small, but the CLV-by-segment breakdown (04_customer_lifetime_value.sql) shows that each repeat buyer is worth a multiple of a one-time buyer. Everyone else sits in single-order segments that differ only by how recently and how much they bought: Promising and New Customers (recent), Hibernating and Lost (long gone). There's almost no middle ground — you're either a one-and-done buyer or a repeat customer. That suggests a marketing approach that treats everyone the same isn't working for either extreme.

**Why it matters:**
A blanket marketing strategy is leaving money on the table. We're probably spending the same amount on a Lost customer (who will likely never return) as we are to retain a Champion (who's worth several times as much). That's a misallocation of budget. Targeted campaigns for each segment would almost certainly improve ROI.

**Suggested action:**
Build three distinct marketing tracks:
- **Champions and Loyal Customers:** VIP treatment — early access to new categories, a dedicated support channel, and maybe a small annual gift. The goal is retention, not acquisition. These customers are already valuable; don't over-discount to them.
- **Promising and New Customers:** Get the second order. These customers bought recently, and Promising ones spent a lot on that first order. Recommend complementary categories while the first purchase is fresh. A "you bought X, people like you also bought Y" email could nudge them toward becoming repeat buyers.
- **At-Risk, Hibernating and Lost:** This is the hard part. For At Risk customers, a re-engagement campaign with a time-limited offer might work. For Lost customers — honestly, it might not be worth the spend. The data suggests most of them are gone for good. Focus retention spend on customers who still have a pulse.

**Expected impact:** 
Every Promising or New customer who places a second order roughly doubles their historical CLV, so even a small conversion lift matters. My judgment-call estimate is a 10-15% increase in overall CLV from better-targeted marketing — the data can't validate that number, so it should be tested segment by segment. This assumes the segments are stable and that the marketing channels can actually deliver personalized content, which is a non-trivial technical lift.

**Difficulty:** Medium  
**Timeline:** Medium-term

---

## Recommendation 5: Run a Referral Program for Loyal Customers

**What the data shows:**

The loyal segment (5+ orders) is tiny — well under 1% of customers — but their CLV is dramatically higher than any other group. Looking at the CLV by segment data, the gap between a one-time buyer and a loyal buyer isn't incremental; it's a step change. These customers have proven they love the platform. They order frequently, they spend more per order on average, and they've stuck around long enough that their acquisition cost has been paid back many times over. Here's what stood out: the cohort analysis shows that even among this small loyal group, their purchase patterns are consistent — they don't churn the way one-time buyers do. They're a different species of customer entirely.

**Why it matters:**
Loyal customers are your best marketing channel. They already trust the platform, they understand how it works, and they have friends who probably shop online too. A referral from a loyal customer has a much higher conversion rate than any paid ad — and it costs nothing upfront. Given how small this segment is, even a modest referral program could meaningfully grow it.

**Suggested action:**
Launch a referral program targeted specifically at the loyal segment. The mechanics: give existing loyal customers a unique referral link. When a friend makes their first purchase using that link, the referrer gets R$30 in store credit and the friend gets R$15 off their first order. Keep the rewards as store credit (not cash) to keep spend within the ecosystem. Track referral codes in the orders table so we can measure CAC by channel. Start with an email invite to the ~800 loyal customers, then expand to the Loyal Customers segment if it works.

**Expected impact:**
If 10% of loyal customers refer one new customer each, that's ~80 new customers acquired at effectively zero upfront cost. If those referred customers have a similar CLV trajectory to existing loyal customers (big if — referred customers may behave differently), the long-term value could be significant. Estimated: 50-100 new high-quality customers per quarter from referrals, with a referral CAC of effectively R$0 (the R$30 credit is only paid out on conversion). This is the most speculative recommendation in this document — referral programs work differently in every market, and Brazil's e-commerce referral dynamics may not match US benchmarks.

**Difficulty:** Medium  
**Timeline:** Medium-term

---

## Summary Priority Matrix

| Rec | Impact | Difficulty | Timeline |
|-----|--------|------------|----------|
| 1. Fix Payment-to-Delivery Drop-Off | Medium | Medium | Short-term |
| 2. Win Back One-Time Buyers | High | Low | Short-term |
| 3. Improve First-Order Experience | High | Medium | Medium-term |
| 4. Target High-Value Segments | Medium-High | Medium | Medium-term |
| 5. Referral Program for Loyal | Medium | Medium | Medium-term |

**My take:** If I had to pick one thing to do first, it's Recommendation 2 (win-back emails). It's the lowest effort, lowest cost, and the data is unambiguous — 91.6% of customers never come back, and email is cheap. Recommendation 3 (first-order experience) is the highest long-term upside but requires more engineering work. Do #2 this quarter, start planning #3 for next quarter.
