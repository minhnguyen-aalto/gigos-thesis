# ADR-0046: A refused (job, worker) pair sits out a cooldown that grows with each refusal, instead of a permanent block

- **Status:** Accepted (built, Phase 5b item C: `matching_service/engagements.py`
  (`COOLDOWN_DAYS`, `cooldown_until`, `availability(as_of)`), `matching_service/service.py`
  (`cooldown_blocking`); `test_cooldown.py`). **Amends ADR-0042** decision 4.
- **Date:** 2026-11-11
- **Decided by:** M (issue 1 of the market-dynamics review: allow rejected or expired pairs to
  re-enter the market after a cooldown so blocking pairs can resolve over time; cooldown 30 days,
  then 90, then permanent after the third refusal; the blocked pair is a job–worker pair, not a
  hirer–worker pair).
- **Plan:** `claude/phase5b-market-dynamics-plan.md` §C. Formats:
  [`schema-phase5-pricing.md`](../architecture/schema-phase5-pricing.md) §2, §5.

## Context

ADR-0042 blocked a `rejected` or `expired` pair for good. Over many rounds that freezes out pairs
whose RVs, jobs or circumstances change. It also leaves pairs that would block the stable
matching on the full lists, and those could never resolve.

## Decision

1. **The block is on the (job, worker) pair**, never on the (hirer, worker) pair. The hirer can
   still reach the worker through any other free job that accepted it (as in ADR-0042).
2. **Cooldown by refusal number.** Each `rejected` or `expired` outcome of the same (job, worker)
   pair counts as a refusal (`engagements.refusals`):
   - the 1st blocks the pair for 30 days;
   - the 2nd for 90 days;
   - the 3rd and later for good (`blocked_until = 9999-12-31T23:59:59+00:00`).

   `COOLDOWN_DAYS = (30, 90)` is a setting.
3. **Matching** drops the pair only while `blocked_until` is later than the run's `as_of`. The
   cooldown ends by itself; the next run's input changes, so it is a new round. Pairs blocked before
   this record have no `blocked_until`; they get 30 days from their last status change.
4. **Measure** (`matching_evaluations.cooldown_blocking_pairs`, `n_cooldown_blocking`). Each run
   recomputes the same market with every refused pair put back on the lists. The (hirer, worker)
   pairs that would block its result are the price of the cooldowns, and they go to zero once the
   cooldowns end.

## Consequences

- A pair that refused each other can meet again, but only after a waiting time that rises with
  repeated refusals.
- Malicious or strategic refusals become costly through reputation, which is item D of the plan;
  the cooldown alone does not judge intent.
- Matching is stable on the lists it is given. With cooldowns, the thesis reports stability on the
  full lists separately: blocking pairs exist only while a cooldown runs.
- **Test case:** a refused pair matched nobody during its cooldown, with 1 cooldown-blocking pair
  reported. After 30 days it was matched again and 0 were reported.
