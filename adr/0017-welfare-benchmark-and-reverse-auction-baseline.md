# ADR-0017: Allocation and price claims are measured against a full-information optimum and a price-only reverse auction

- **Status:** Accepted.
- **Date:** 2026-10-24
- **Decided by:** M
- **Code:** `benchmarks.py` (`hungarian_max`, `max_weight_assignment`, `reverse_auction`,
  `share`), `gigos_market_runner.py` (`option_surplus`, `welfare_benchmark`, `auction_review`,
  `pricing_review`)

## Context

The thesis makes two claims about the pipeline: it allocates the market well, and it stops the
price minimisation of conventional platforms. Without yardsticks neither can be tested: a count of
contracts says nothing about their value, and a worker share of about 50 % is close to what the
Nash split builds in, so on its own it could be read as circular.

## Decision

1. **Joint surplus of a contract** is (ceiling(o) − floor(o)) × hours(o) under the hidden limits,
   with the price-for-terms answers (ADR-0015): the money value of the deal to both sides
   together, whatever the rate.
2. **Best allocation (upper bound).** A planner with full information assigns hirers to workers,
   capacities respected, over the pairs both list as acceptable under their true preferences,
   each pair on its best template in the structural ZOPA. Solved exactly by the Hungarian method
   (capacities as copies). `evaluate` reports the surplus of the contracts the `price` loop ends
   with as a share of this optimum.
3. **Cost of fairness.** The surplus of the selected Kalai-Smorodinsky option as a share of the
   best option on the same shortlist.
4. **Price-only baseline.** A conventional platform on the same markets: each job, in posting
   order, runs a sealed-bid second-price reverse auction on its posted terms among the workers
   both sides accept. Bids are the hidden floors (truthful, a dominant strategy in a second-price
   auction); the reserve is the hirer's ceiling. Reported: contracts, welfare share, and the
   worker's share of the gap, overall and for contested jobs (two or more bidders).

## Consequences

200 synthetic markets, 5 × 5, seed 1, elicited preferences (20 × 20: 30 markets):

| | GIG-OS | Reverse auction |
|---|---|---|
| Contracts per market | 1.46 (20 × 20: 9.03) | 1.39 (9.20) |
| Surplus, share of the best allocation | 81.6 % (73.0 %) | 73.2 % (64.9 %) |
| Worker's share of the gap | 52.4 % (54.5 %) | 32.9 % on contested jobs (28.9 %) |

- Allocation: GIG-OS realises more of the attainable surplus than the price-only platform with
  about the same number of contracts. Most of the advantage comes from the options: with fixed
  limits (price-for-terms off) the two are close (85.5 % against 83.2 %), because the auction's
  posted terms are then worth as much as any option.
- Price: where workers compete, the auction pays them about a third of the gap; GIG-OS about
  half, and more to scarce workers. This is the evidence for "stops price minimisation".
- In thin markets most auctions have a single bidder (61 % at 5 × 5, 30 % at 20 × 20), who is
  paid the reserve, so the auction's overall worker share (73 %) is not the comparison to use.
  That case rests on an assumption, a reserve equal to the hirer's true maximum, which real
  platforms do not have.
- Choosing the balanced Kalai-Smorodinsky option costs about 10 % of the best option's surplus on
  the same shortlist.
- The auction does not model underbidding out of desperation or opaque reputation, which drive
  real races to the bottom; it is a conservative baseline.
- The optimum is computed over pairs acceptable under true preferences; contracts made on
  elicited lists can, in principle, include pairs outside them.
