# ADR-0004: Match first, price second; the reservation value is checked after pricing

- **Status:** Accepted. Refined by ADR-0007 (the ZOPA predicate). The placeholder midpoint price
  is replaced by the Pricing Engine (ADR-0014); the re-match path exists (`price`). **Amended
  2026-11-11 by ADR-0039 amendment B:** on the real-data path a worker already rejects, at
  acceptance, a job posted more than 25 % below its own RV (see below).
- **Date:** 2026-10-17
- **Decided by:** M
- **Code:** `gigos_market_runner.py` (`market_hirer_features`, `market_worker_features`,
  `price_risk`, `cmd_review`)

## Context

GIG-OS runs Gale-Shapley matching first and Fisher-market pricing second. At elicitation time no
price exists yet, only posted and asking rates. If a consultant treated "rate below my reservation
value" as a hard constraint, it would be filtering on a number the protocol has not produced.

## Decision

- Before matching, price is a *ranking signal*, not a constraint. Posted and asking rates feed the
  cost and pay terms of the utility.
- Candidates whose indicative terms already conflict with the hidden RV stay acceptable but are
  flagged as a price risk in the private state, never in the public vector.
- Non-price constraints stay hard before matching: skill overlap, deadline versus lead time,
  weekly capacity.
- After pricing, each consultant's Local Utility Evaluator accepts or rejects the price against
  its hidden RV (`review`). Only the decisions are written out; RVs stay in `private/`. This is the
  asynchronous "MESOs + draft SLA → accept / reject" loop in both L3 diagrams.

## Consequences

- Some matched pairs are rejected after pricing. With a *placeholder* midpoint price, about 35 % of
  matched pairs fail an RV check, and that share is the same even under perfect preferences. It is
  therefore a cost of matching before pricing, not of elicitation error. The real figure depends on
  the Fisher prices, which `review --prices` accepts once they exist.
- Rejected pairs need a re-match path. The MAPE-K edge in the diagrams ("recalibrate RV") and an
  eject-and-rematch step in the matching engine are the natural places for it.
- ADR-0007 adopts the matching engine's ZOPA predicate (worker RV × effort ≤ hirer budget). That
  predicate checks that a deal *can* exist before matching, without setting a price, which is
  stronger than the soft signal described here and still consistent with this decision.

## Amendment (2026-11-11, ADR-0039 amendment B)

The real data showed what "price only after matching" costs: worker RVs (Upwork asks) far above
the posted rates of the jobs they were matched to (up to 10x), so 11 of 19 matched pairs could
never be priced, and those seats were taken from pairs that could. A worker now rejects, when it
builds its list, a job whose **posted rate is more than 25 % below its own RV**. Only the worker's
own private limit and a public rate are compared, inside its enclave, so nothing private leaves;
the 25 % margin leaves room for the price-for-terms steps and the Pricing Engine to close a small
gap. The match-then-price order stays: the price itself is still set after matching, and the
hirer side is unchanged. The rule is a setting (`MockConfig.worker_rate_tolerance`, default 0.25
on the real-data path; `None` = off). The synthetic markets of the file-based runner keep the
old behaviour, so earlier evaluations are unchanged.

