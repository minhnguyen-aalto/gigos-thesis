# ADR-0009: The delivery clock is fixed before matching, coupled to the revision rounds

- **Status:** Accepted.
- **Date:** 2026-10-17
- **Decided by:** M
- **Code:** `llm_elicitation_enclave_v3.py` (`TimeRules`, `timeline_required_days`,
  `timeline_conflicts`, `validate_timeline`, `elicit_hirer_timeline`, `elicit_worker_timeline`),
  `gigos_market_runner.py` (`--timeline on|off`, `timeline_conflict_pairs`)

## Context

The on-chain escrow moves from LOCKED through EVALUATE to RESOLVED or SLASHED, and keepers call a
timeout. That needs dates, not intentions: a deadline, and a review window after which a
delivery counts as accepted. The scope stage (ADR-0008) fixes how many revision rounds are
included, but each round takes time, so a scope that is acceptable on its own can still be
impossible to deliver by the date.

## Decision

- A hirer publishes a review window (whole days, at least 1) and the delivery date to write into
  the contract. That date may be earlier than the hirer's private latest acceptable delivery,
  never later. The enclave asks again if the hirer's own reviews would fill the schedule, and
  warns if they take more than half of it.
- A worker states privately the days to a first delivery and the days of work for one revision
  round. In the runner, the days to a first delivery are the public lead time from the listing.
- Feasibility is one rule, used by every layer:
  first delivery + (rounds + 1) × review + rounds × revision work ≤ contract date.
  It counts the job's revision rounds even when the scope stage is off, because they take time.
- A job that fails the rule is rejected in the worker's enclave (`timeline: ...`) and never
  reaches the list. `matching.json` carries each pair's review days, contract date and
  first-delivery days, never the worker's turnaround.
- Like the scope stage, it can be switched off (`--timeline off`), and the choice is stored.

## Consequences

- With the stage on, no matched pair misses its date; without it, 37 % of pairs would
  (scope stage on, 100 synthetic 5×5 markets). With both stages on, a 5×5 market keeps about 1.7
  matched pairs instead of 3.8, and about one market in ten ends empty. These figures come from the
  generator's timing assumptions.
- Pressing Enter at the contract-date question publishes the hirer's private latest date. The
  interview says so, but it is a privacy cost of the default.
- The contract gets a deadline and a review window that are known to fit the revision rounds.
  Milestone dates and late-delivery rules are left to the Option Generator and the Contracting
  Engine.
