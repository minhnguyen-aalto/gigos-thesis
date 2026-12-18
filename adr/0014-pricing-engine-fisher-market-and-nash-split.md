# ADR-0014: One Fisher market sets each worker's bargaining power; the rate is split inside the price ZOPA

- **Status:** Accepted.
- **Date:** 2026-10-23
- **Decided by:** M
- **Code:** `pricing_engine.py` (`build_market`, `solve`, `check_equilibrium`,
  `bargaining_power`, `option_rate`, `price_pair`, `PricingEngine`, `PricedGenerator`),
  `gigos_market_runner.py` (`pricing_terms`, `cmd_price`, `review_slas`, `pricing_review`)

## Context

Layer 3.5 turns the Option Generator's un-priced shortlists into priced Draft SLAs. The design
calls for a Fisher market. Matching has already paired the agents one to one (ADR-0004), and a
Fisher market solved per pair is degenerate: with one job and one worker the price is always the
job's budget over the supply, whatever the utilities, so the hirer always pays its maximum and
the RV check can never fail on the hirer's side.

## Decision

1. **One Fisher market over the whole market**, solved once per epoch. Each job brings a budget,
   workers' capacity is the goods, and only mutually acceptable (job, worker) edges count. A job's
   budget is its public offer (posted rate × weekly hours); its utility for a worker is the utility
   its hirer's Consultant AI computed. A worker sells at most the hours her acceptable jobs ask for in total
   (`--supply demand-capped`); two other supply rules are kept as sensitivity cases.
2. **Solver:** the Eisenberg-Gale program by proportional-response dynamics, in plain Python and
   deterministic. It stops when the prices have settled and the three equilibrium conditions
   (supply clearing, budget exhaustion, buying only best value per euro) hold to 0.01 %, below the
   cent to which rates are quoted. The output is the competitive equilibrium for the reported
   utilities; it is not called a NESP, which in Adsul et al. (2010) is the Nash equilibrium of the
   reporting game.
3. **The rate is not the Fisher price.** A Fisher market has passive sellers: the worker's minimum
   never shapes the price. Measured on 200 synthetic markets, the Fisher price fell outside the
   two hidden limits for 69 % of matched pairs, against 38 % for the old midpoint placeholder, and
   neither a larger market (10 × 10, 20 × 20) nor another supply rule fixed it. Instead the
   Fisher price sets the worker's **bargaining power** β = p_w / (p_w + p_ref), where p_ref is the
   market's average price per hour, and the rate is the asymmetric Nash bargaining solution inside
   each option's price ZOPA: rate = floor + β (ceiling − floor). An average worker splits the gap
   in half; a worker many hirers compete for gets more of it. `--rule fisher` keeps the pure Fisher
   price for comparison.
4. **Selection and re-match.** Every shortlisted option is priced; the options whose rate lies in
   their own price ZOPA clear. Among them the lowest sum of the two private ranks wins (ties: the
   cheaper). A pair with no clearing option goes back to the matching engine through the Option
   Generator's sink with the reason `no_price` only, so the engine never learns which limit failed.
5. **Privacy.** The engine accepts exact field sets (`ALLOWED_JOB`, `ALLOWED_W`). `pricing.json`
   holds rates, prices, the Draft SLAs and the per-worker Fisher prices and β; never a reservation
   value, price term, utility or the equilibrium allocation. After pricing, each enclave checks its
   own side of the SLA again (`review --price-rule fisher`).
6. **Model assumptions,** stated as such: every revision round adds 15 % of the base hours as
   rework; contingency terms are 1 % of the price per late day (cap 10 %), 0.5 % per early day
   (cap 5 %), and one round's rework at the agreed rate per extra revision round.

## Consequences

- With fixed limits, Fisher-Nash rejects 28 % of matched pairs, against 69 % for the pure Fisher
  price and 38 % for the midpoint; after the re-match loop a market ends with 1.41 contracts on
  average against 0.62 with the pure Fisher price (`evaluate`, 200 markets, 5 × 5, seed 1).
- The remaining rejections are pairs whose hourly limits do not overlap in any option. Matching
  ignores price by design (ADR-0004), so they can only be re-matched; ADR-0015 widens the zone.
- Workers receive about 52 % of the gap between the limits, close to the midpoint's 50 %: the
  rule does not push rates down to the worker's floor, which bears on the price-minimisation
  hypothesis.
- The thesis has to say that the Fisher market sets bargaining power, not the final price, and why.
- 94 % of matched pairs lie on an edge the competitive allocation also uses: the stable matching and
  the Fisher allocation mostly agree, which `evaluate` reports.

## Note (2026-11-11): the market's agents are jobs

The code and this record call the budget holders **jobs**, not buyers or hirers: one hirer can post several
jobs (ADR-0035), and each job brings its own budget, utilities and terms. `check_hirer` became
`check_job`, `ALLOWED_H` became `ALLOWED_JOB`, `PricingEngine(job_terms, …, job_rankers, …)`,
`engine.jobs`, `PricedPair.job`. The Draft SLA's `task_id` is the job and its `hirer_id` the hirer who
posted it (`PricingEngine(job_hirers=…)`; without it, as in the file-based runner, the job id). What
belongs to the person keeps the name hirer: the hirer's maximum rate, its price-for-terms steps and
the hirer side of selection and choice. The maths is unchanged.
