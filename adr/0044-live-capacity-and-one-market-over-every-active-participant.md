# ADR-0044: Capacity is tracked in hours, every change is an event, and one Fisher market over every active participant is re-solved after events

- **Status:** Accepted (built, Phase 5b item A: `matching_service/engagements.py` (ledger, events),
  `pricing_service/market.py` (watcher), `pricing_service/service.py` (holistic market),
  `pricing_engine.solve(start_prices=…)`; `test_live_market.py`).
- **Date:** 2026-11-11
- **Decided by:** M (issues 2 and 6 of the market-dynamics review: solve the Fisher market across
  all active participants including those in negotiation; asynchronous updates so the solver reflects
  real-time status changes; real-time worker and job availability; the solver uses the latest
  capacity and budget data). Decision (a) of the equilibrium check: q_i = the worker's hours on sale,
  capped by the hours its acceptable jobs ask for; the thesis says "sellable capacity".
- **Plan:** `claude/phase5b-market-dynamics-plan.md` §A. Formats:
  [`schema-phase5-pricing.md`](../architecture/schema-phase5-pricing.md) §5.

## Context

After ADR-0042 and ADR-0043 the Fisher market used only free and newly matched agents. Pairs being
priced, negotiated or contracted vanished from the prices of the next pairs. Availability was
counted in gigs, not hours. Budgets and capacities came from the epoch snapshot only, and nothing
re-solved the market when something changed.

## Decision

1. **Capacity ledger** (`gigos.capacity_ledger`).
   - Per worker: capacity hours (elicited, or the last `capacity_changed` event), the hours of its
     active pairs' jobs, contracted hours, remaining hours.
   - Per job: hours and posted rate (the listing, or an event), budget, open or closed.
   - It is refreshed in the same transaction as every status change and every event.
   - Matching keeps the max-gigs rule and adds the hours rule: a job is offered to a worker only
     if its weekly hours fit in the worker's remaining hours; at zero the worker sits out.
2. **Events** (`gigos.market_events`, an outbox). Every pair status change, and every posted
   change, is appended in order:
   - job: `hours_changed`, `rate_changed`, `closed`, `reopened`;
   - worker: `capacity_changed`, `unavailable`, `available`.

   They come from the CLI or `POST /market/events`. No database triggers: their syntax differs
   between SQLite and MySQL and the logic would exist twice; writing the event in the same
   application transaction gives the same guarantee.
3. **One market over every active participant.** It includes:
   - every job that is open and not contracted or done (so `matched`, `options_ready`, `priced`
     and `negotiation` jobs keep their budgets on the market);
   - every available worker with hours on sale (capacity − contracted hours);
   - minus blocked pairs.

   Quotes already made never change: a market move affects only pairs priced later.
4. **Watcher.** `python3 -m pricing_service watch` (or `POST /market/solve`):
   - it reads events after the last watcher snapshot;
   - it re-solves warm, from bids proportional to utility per € at the last prices; the
     equilibrium is the same as from equal bids, typically in fewer rounds;
   - it stores a row in `gigos.market_snapshots`.

   Pricing runs solve cold (equal bids), so they replay exactly. They also store a snapshot, and
   their stored document carries the hours on sale and any posted job terms.

## Consequences

- Prices of new pairs reflect the whole active market, including demand still in negotiation.
- A worker's hours, not only its number of gigs, limit what it is offered.
- The watcher is polling (an interval); it is near-real-time, with no message broker in the prototype.
- A replay of an older pricing run still uses its own frozen market (documents without hours fall
  back to the elicited capacity).
