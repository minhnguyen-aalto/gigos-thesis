# ADR-0055: Delivery is simulated from a seeded, private schedule, step by step with the pipeline clock

- **Status:** Accepted (built, Phase 7 step 2). Evaluation only, labelled SIMULATED.
- **Code:**
  - `delivery_service/simulate.py`;
  - `run --simulate` in the CLI, `simulate: true` in `POST /delivery/run`;
  - table `gigos_private.delivery_schedule`;
  - `test_sim_delivery.py`.
- **Date:** 2026-11-12
- **Decided by:** M (Phase 7 plan, Q1 and Q2).

## Context

- There are no real workers and hirers to make the delivery calls of ADR-0054.
- The file runner already simulates delivery with `contracting_engine.DeliveryModel` and `delivery_plan` (ADR-0018), and with a hidden per-worker risk (ADR-0027 item 7). It runs every plan at once on an in-memory ledger.
- On the persisted ledger that is not possible: the clock may not run ahead of the pipeline (ADR-0054).

## Decision

1. **Schedule.** Every LOCKED escrow without a plan gets one from `delivery_plan`, seeded by the docHash.
   - **Model:** the ADR-0018 `DeliveryModel`, i.e. 30 % of milestones late by 1–6 days, 25 % of final milestones early, 35 % revision requests, 30 % released by the oracle, 5 % silent hirer, 4 % disputed (the arbiter splits 0, 50 or 100 %), 3 % abandoned.
   - **Per-worker risk:** the model is scaled by a MOCKED risk, uniform on [0.2, 1.8] and fixed per worker id. Late, abandoned and disputed outcomes are that many times as likely, as in `gmr.risky_model`.
   - **Storage:** the plan is stored in `gigos_private.delivery_schedule`. It is private because it is the simulation's hidden truth.
2. **Execution with the clock.** `run_delivery(as_of, simulate=True)` executes every pending step due by `as_of`, in time order across contracts. Each step is called as its role (ADR-0054) at its own time, or at the ledger's time if that is later.
   - A step the escrow refuses is marked `refused`, with the reason (for example, a timeout came first).
   - After the keeper sweep, steps left for an escrow that is already final are marked `skipped`.
3. **Fast-forward only on a copy.** An evaluation runs to a far `as_of` on a copy of the database. On the live database, runs follow the real time.
4. **The run record says SIMULATED.** The run's parameters set `simulate: true`, and its summary carries the label and the counts.

## Results (copy of the local database, `baseline:5`, run to 2027-12-31)

- **Steps:** 81 escrows scheduled, 707 steps done, none refused.
- **Escrows:** 77 RESOLVED, 4 SLASHED, every one with a zero balance; `verify` passes.

**Outcomes:**

| Outcome | Contracts |
|---|---|
| on time | 44 |
| late | 32 |
| disputed | 1 |
| slashed | 4 |

**Money:**
- €73,165.62 in milestone payments;
- €842.06 in late penalties;
- €189.35 in early bonuses;
- €5,850.30 for extra revision rounds;
- €1,637.80 back to hirers from slashed contracts.

**Reliability (ADR-0053) after this run:** the market rate is 0.543 and the factors range from 0.87 to 1.77, with 5 workers below average.

## Consequences

- The reliability record now has outcomes to learn from. Step 4 can measure its effect on matching.
- Outcome shares come from the model's assumptions, not from data (as in ADR-0018). The thesis reports them as a simulation.
- **Next:** step 3. Settlement moves finished pairs to `done`; an abandoned job reopens for matching (Q3); verified skills are recorded.

## Re-run after the ADR-0051 amendment (2026-11-12)

The worker's stake changed every SLA's hash, which seeds its plan. With the same model, the run to 2027-12-31 gives:
- **Steps:** 719 done.
- **Escrows:** 79 RESOLVED and 2 SLASHED.
- **Outcomes:** 41 on time, 33 late, 5 disputed.
- **Money:**
  - €72,774.17 in milestone payments;
  - €1,165.23 in late penalties;
  - €103.39 in early bonuses;
  - €6,783.25 for extra revision rounds;
  - €814.11 back to hirers from disputes;
  - €981.15 back to hirers from slashed contracts, including the forfeited stakes.
- **Stakes:** returned to the workers of every resolved contract.
- **Reliability:** market rate 0.525, factors 0.88–1.82.

The shares stay within the model's sampling range.
