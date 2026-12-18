# ADR-0015: The Consultant AIs ask how each limit moves with the terms; every option has its own price ZOPA

- **Status:** Accepted.
- **Date:** 2026-10-23
- **Decided by:** M
- **Code:** `llm_elicitation_enclave_v3.py` (`PRICE_TERM_QUESTIONS`, `elicit_price_terms`,
  `validate_price_terms`), `pricing_engine.py` (`option_floor`, `option_ceiling`),
  `gigos_market_runner.py` (`synthetic_price_terms`, `seat_price_terms`, `cmd_elicit`)

## Context

A matched pair can only be priced if the worker's floor lies below the hirer's ceiling. With one
fixed limit per side, every option on a shortlist has the same price ZOPA, so the options cannot
help to clear the price: a slower option the worker would accept for less, or a faster one the
hirer would pay more for, is priced exactly like the others. In MESO terms, the options were not
yet equivalent offers at different prices.

## Decision

- Each Consultant AI asks two private questions in €/h after the contract preferences:
  - hirer: how much more per hour for each week earlier than the posted deadline (a later
    delivery lowers the ceiling by the same), and for each revision round beyond those posted;
  - worker: how much less per hour for each extra week before the deadline (a tighter deadline
    raises the floor by the same), and for each extra milestone paid on delivery.
- A step larger than half of the person's own limit is re-asked. Zero means "no trade-off".
- For an option o: floor(o) = min rate − week step × weeks later − milestone step × extra
  milestones; ceiling(o) = max rate + week step × weeks earlier + revision step × extra rounds.
  The price ZOPA of o is [floor(o), ceiling(o)].
- The answers go only to the Pricing Engine, through its allow-list. The Option Generator stays
  price-blind (ADR-0010), and the matching engine never sees them.
- Synthetic seats answer from hidden values in `truth.json` (`price_terms`), drawn with their own
  random generator in half-euro steps: up to 10 % of the limit per week, 5 % per revision round,
  4 % per milestone. These ranges are assumptions of the generator. Earlier markets and every
  earlier evaluation number regenerate unchanged.
- Seats elicited before this change, and `--price-terms off`, use zero steps: fixed limits.

## Consequences

- With Fisher-Nash pricing, rejections fall from 28 % to 25 % of matched pairs and contracts per
  market rise from 1.41 to 1.46; for the midpoint they fall from 38 % to 33 %
  (`evaluate`, 200 markets, 5 × 5, seed 1).
- The effect is small because the Option Generator's options differ by at most about a week in
  deadline and two milestones, and the generator's limits are drawn independently of each other.
  The answers matter more where options differ more; a human study would measure real steps.
- The interview grows by two questions per side, both numeric.
- `pricing.json` shows that an option did not clear, never which side's limit failed.
