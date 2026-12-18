# ADR-0042: Every matched pair carries an engagement status; busy jobs and workers sit out the next matching run, and pairs that refused each other never meet again (amended by ADR-0046: after a cooldown)

- **Status:** Accepted; amended by ADR-0046 (cooldown), ADR-0056 (status `abandoned`: a slashed escrow reopens its job) and ADR-0066 (jobs are the matching seats: a busy job sits out as a seat; a hirer is no longer a capacity unit). Built in Phase 5 step 2 ( `matching_service/engagements.py`, matching and options runs, CLI `engagement`, API `/engagements`; `test_engagements.py`).
- **Date:** 2026-11-11
- **Decided by:** M. The rules:
  - The next run considers pairs in pricing and contracting. Matching updates the job and worker status.
  - The next run uses only new jobs and workers, plus done workers and released ones.
  - Done jobs are never matched again.
  - Pricing prices only new pairs; pairs in negotiation count as priced.
  - No options found or no price: release both; the pair may meet again.
  - Options are offered one after another, and the negotiation expires after one week.
  - Track which option was contracted.
  - Pairs that cannot agree are released and never matched again as a pair.
  - A worker with room for more gigs stays free.
- **Formats:** [`schema-phase5-pricing.md`](../architecture/schema-phase5-pricing.md) §2–§3, §5

## Context

Each run of Phases 3–5 is a snapshot chained to the one before (pricing → options → matching → epoch). Nothing recorded what happened to a pair afterwards. A new matching run could therefore match a job or a worker that was already being priced or contracted. It could also match again a pair that had refused each other.

## Decision

1. **One engagement per match** (`gigos.engagements`) is the source of truth.
   - **Statuses:** `matched`, `options_ready`, `no_options_found`, `priced`, `no_price_found`, `negotiation`, `contracted`, `rejected`, `expired`, `done` (pricing statuses named by M on 2026-11-11: a pair with prices is `priced`, one without is `no_price_found`; `negotiation` starts when Phase 6 opens offer 1).
   - Every change is appended to `gigos.engagement_events` (actor, run, reason, time).
   - The current status is copied, in the same transaction, to `gigos.job_status` and `gigos.worker_status`. These are separate tables, so the Phase 2 upserts of `jobs` and `workers` never touch them.
2. **Who sets what:**

   | Step | Sets |
   |---|---|
   | Matching | `matched` |
   | Options | `options_ready`, or `no_options_found` for `no_option_above_rv` and `empty_zopa` |
   | Pricing | `priced` (at least one option has a price) or `no_price_found` (none has) |
   | Offers (Phase 6) | `negotiation` when offer 1 opens; `contracted`, or `rejected` when every offered option is refused |
   | Expiry | `expired` |
   | Escrow (Phase 7) | `done` |

   Until Phases 6–7 exist, a manual command and an API call record offer decisions and `done`.
3. **Availability for matching:**
   - A job is free when its status is `new`, `no_options_found`, `no_price_found`, `rejected` or `expired`; a `done` job never comes back.
   - A worker is free while its active pairs (`matched` to `contracted`) number fewer than `max_gigs`.
   - Busy ids are dropped from the signed lists the same way ids outside the epoch already are. No signature changes.
   - A hirer's capacity is its number of free jobs.
   - The excluded ids are frozen in the run's input, so `verify` replays it exactly.
4. **Blocked pairs:** `rejected` and `expired` set `blocked`. Matching removes each side of a blocked pair from the other's list. `no_options_found` and `no_price_found` do not block, because the job or the RVs may change by the next run.
5. **Negotiation:**
   - Pricing orders the priced options: the selected (most balanced) option first, then from most to least balanced. It writes them as offers 1, 2, 3 with status `pending`.
   - Phase 6 opens offer 1 (`negotiation`), and each rejection opens the next. An acceptance ends the negotiation as `contracted`, with `contracted_option_id` and `contracted_quote_id` stored.
   - A pair still `priced` or in `negotiation` 7 days after pricing (`negotiation_days`, a setting) expires. Expiry is checked at the start of every matching and pricing run against the run's `as_of` time.
6. **Guard:** `--force` on a matching, options or pricing run whose pairs have moved past it is refused.

## Consequences

- Each matching run uses only the market that is really free.
- The thesis can count how pairs end (contracted, rejected, expired, no price), and these counts become part of the evaluation.
- The status is mutable state beside immutable runs. Replays rely on the frozen excluded ids and `as_of`, not on the current status.
- Phase 6 inherits the offer table and the transitions. Only who decides (people, agents) changes.

## Amendment (2026-11-11, ADR-0046)

Decision 4 changed: a `rejected` or `expired` (job, worker) pair is no longer blocked for good. It sits out matching for a cooldown: 30 days after the first refusal of the same pair, 90 after the second, and for good after the third (`engagements.refusals`, `blocked_until`). Each matching run reports the pairs that would block it if the cooldowns were lifted.
