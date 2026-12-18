# ADR-0060: The MAPE-K assessment gate on the database: kappa on held-out synthetic markets, the returning factor checked on database copies

- **Status:** Accepted (built; MAPE-K fixes M2a and M2b). **Amended 2026-11-12** (M): a 1-point tolerance on the realised share; see the end.
- **Code:**
  - `mapek_service/gate.py` (`run_gate`, `judge`, `kappa_in_force`, `decisions`, `record`), wrapping `scripts/simulate_adaptation.gate`;
  - `mapek_service/check.py` (`prepare`, `next_round`, `measure`, `run_check`);
  - `python3 -m mapek_service gate | check | kappa | decisions`;
  - `contracting_service.reliability.refresh` and `elicitation_mock.returning.factors` read the kappa in force;
  - `matching_service.core.true_utilities`, `pair_welfare` (factored out of the truth evaluation);
  - table `gigos.mapek_gate_decisions`;
  - `test_mapek_gate.py`.
- **Date:** 2026-11-12
- **Decided by:** M (MAPE-K fixes plan, Q3): kappa is decided on synthetic held-out markets; the database copy check is the evidence before switching the returning factor on, labelled SIMULATED.

## Context

- **Algorithm 12 line 19** (ADR-0027): a proposed (eta, kappa) applies only if, on held-out markets, the realised share of the full-information optimum does not fall **and** newcomers' share does not fall by more than 2 points.
- **Before:** the gate existed only as a script (`simulate_adaptation.py --gate`). Its decisions were not recorded, and nothing tied the kappa used on the database to a decision. ADR-0057's gate, now removed, compared off and on for one matching on newcomers' share only.
- eta (learning from picks) has nothing to act on in the database path, since there are no picks (the choice stage, P7). So only kappa is proposed; eta stays at its default.

## Decision

1. **The gate on held-out synthetic markets (M2a).** `python3 -m mapek_service gate --kappa K1 K2 …` runs `simulate_adaptation.gate` with the full outer loop. Each proposed kappa is tried against the kappa in force, on the same markets (seeds drawn from `--seed`).
   - **Two criteria** (`gate.judge`):
     - the realised share must not fall at all;
     - newcomers' share must not fall by more than the tolerance (0.02).
   - **Every decision is recorded,** accepted or rejected, in `gigos.mapek_gate_decisions` (kind `synthetic`, proposal `kappa`). Each record holds both runs' figures, the reasons, the markets and seeds, and the label SIMULATED.
   - **The kappa in force** is the `proposed_kappa` of the latest accepted synthetic decision, or ADR-0027's default (1) before any. This is the only way it changes.
     - Proposals in one run are each judged against the kappa in force when the run started. If several are accepted, the last one given is put in force.
     - When the kappa changes, the reliability record is refreshed. The public factors and the newcomer factor of the next returning round (ADR-0059) then follow it.
2. **The database check (M2b).** `python3 -m mapek_service check` runs on a SQLite database and works on copies only.
   1. **Base copy.** Whatever is priced is contracted. Its SIMULATED delivery (ADR-0055) runs to the end, so every worker who delivered has a record.
   2. **Two copies of the base.** In each, the next round runs: matching with the truth evaluation, then options, pricing, contracting and SIMULATED delivery to the end.
      - **Off:** the round runs on the current epoch.
      - **On:** a returning elicitation round comes first (ADR-0059).
   3. **Judged under the hidden truth.**
      - **Realised share:** the true surplus of the round's RESOLVED contracts, divided by the round's full-information optimum. Slashed contracts count as lost.
      - **Newcomers' share:** the share of the round's contracts that go to workers who had never locked a contract before.
      - **Failed share:** slashed or disputed contracts, divided by locked ones.
      - The true surplus uses the base epoch's candidate scores, because the factor is a hirer's belief and does not change the work. The optimum is the off round's, since the same seats are available in both copies.
   - **Several delivery draws** (`--delivery-seeds N`, default 10; ADR-0062). The contracts of both copies are delivered N times, each time with a different draw of the SIMULATED plans. The workers' hidden risks stay fixed. Both criteria are applied to the means, and each draw is kept in the report.
   - **Recording.** The check passes under the same two criteria. Its decision (kind `database`, proposal `returning_factor`) is written to the database it was run from. It **never** changes the kappa in force.
3. **Nothing else changes.** The loop never changes limits, BATNAs or reservation values (Algorithm 12 line 20), and nothing on chain changes.

## Results (SIMULATED; copies of the local database, `baseline:5`)

> **Measured with the first normalisation** (factor = estimate / m). [ADR-0061](0061-reliability-factor-relative-to-a-newcomer.md) changes it to estimate / a newcomer's estimate and re-runs both tables: the gate then keeps κ 1 at both sample sizes, and the database check **fails** at κ 1 (realised share 69.1 % → 68.7 %). The tables below stay as history.

**Gate (M2a)**, against kappa 1 in force, at two sample sizes (seed 1, 10×10 markets):

| Markets × rounds | kappa 0 | kappa 2 | kappa in force after |
|---|---|---|---|
| 4 × 6 | accepted: realised 78 % → 79 %, newcomers 19 % → 17 % | accepted: 78 % → 80 %, 19 % → 18 % | 2 |
| 8 × 8 | accepted: 78 % → 78 %, 18 % → 19 % | **rejected** (realised share falls): 78 % → 78 %, 18 % → 17 % | 0 |

**What this shows.** Within this range of kappa the differences are a point or two. The "does not fall" criterion then decides on sampling noise, so the decision flips with the number of markets. A decision meant to stand needs more markets (the script's default is 10 × 10 per shape, which takes minutes) or a tolerance on the realised share too. That change would be to Algorithm 12 itself and is left to M.

**Database check (M2b).** Base round: 81 contracts locked and delivered (78 done, 3 abandoned; 62 workers with a record; market rate 0.586). Next round as of 2028-01-03, delivered to 2029-12-31:

| kappa in force | | matches | locked | RESOLVED | slashed | disputed | matched share | realised share | newcomers | failed | mean factor | result |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 (default) | off | 33 | 28 | 27 | 1 | 0 | 81 % | 69 % | 4 % | 4 % | 1.40 | |
| | on | 38 | 32 | 32 | 0 | 1 | 92 % | 80 % | 16 % | 3 % | 1.44 | passes |
| 2 | off | 33 | 28 | 27 | 1 | 0 | 81 % | 69 % | 4 % | 4 % | 1.62 | |
| | on | 38 | 33 | 30 | 3 | 2 | 91 % | 75 % | 15 % | 15 % | 1.63 | passes |
| 0 | off | 33 | 28 | 27 | 1 | 0 | 81 % | 69 % | 4 % | 4 % | 1.02 | |
| | on | 31 | 27 | 27 | 0 | 1 | 78 % | 70 % | 4 % | 4 % | 1.07 | passes |

- **The off round is the same in every row.** Off does not read the factor, and the runs are deterministic.
- **With kappa ≥ 1 the factor helps.** Newcomers get an optimistic factor (1.55 at kappa 1), which lifts many of them above hirers' BATNAs. More pairs match (33 → 38), and the round reaches more of the optimum (realised 69 % → 80 % at kappa 1). Newcomers' share of contracts rises from 4 % to 16 %.
- **kappa 2 passes too, but 15 % of its contracts fail** (3 slashed, 2 disputed), against 3 % at kappa 1. The failed share is reported but is not one of Algorithm 12's two criteria.
- **kappa 0 changes little.** Newcomers get factor 1, and the factor only separates workers with a record.
- **Caveats:**
  - This is one round on one market, with delivery SIMULATED and per-worker risk MOCKED (ADR-0055). It is evidence for the design, not a measurement of a real market.
  - Off and on are not quite the same comparison. The on round is a new elicitation run, so its RVs are read at the new round's time (none were refined here).

## Amendment (2026-11-12, decided by M): a small tolerance on the realised share

- **Why.** Algorithm 12 line 19 says the realised share must "not fall". After ADR-0061 and ADR-0062, the differences κ makes are a point or two. The strict rule then decided on noise in both layers:
  - in the held-out markets, the verdict flipped with the sample size;
  - on the database, one delivery draw failed the check by 0.5 points while the mean of 10 draws passed by 0.4. The per-draw spread of the difference was −2.8 to +6.7 points.
- **Decision.** A proposal is rejected only if the realised share falls by **more than 1 point** (`REALISED_TOLERANCE = 0.01`; `--realised-tolerance`). Newcomers' tolerance stays at 2 points.
  - The rule is the same in `gate.judge` (both layers) and in `scripts/simulate_adaptation.gate`.
  - Both tolerances are recorded in each decision's `criteria`.
- **Re-run** (SIMULATED; same markets and seeds).
  - **Gate:** κ 1 stays at both sample sizes.
    - At 8 × 8: κ 0 is 80.3 % → 78.6 % and κ 2 is 80.3 % → 78.5 %. Both fall by more than a point.
    - At 4 × 6, κ 0 also cuts newcomers' share.
  - **Database check at κ 1** (10 draws): it passes, at 69.0 % → 69.4 %.
  - **ADR-0027's gate table:** unchanged.
- **Future work:** test whether the **failed share** (slashed or disputed) is critical to the result, and so whether it should become a third criterion. M decided not to add it now. At κ 2 under the first normalisation it reached 15 %. Under ADR-0062 at κ 1, it is 6.4 % → 8.5 % over 10 draws.

## Consequences

- Algorithm 12's Assess step now exists on the database path:
  - the kappa in force has a recorded, reproducible decision behind it;
  - switching the returning factor on has a recorded database check behind it.
- Open (for M):
  - the size of the held-out sample for a decision meant to stand;
  - whether the realised-share criterion needs a tolerance;
  - whether the failed share should become a third criterion.
- The check runs on SQLite copies. On MySQL, copy the database first (for example with `mysqldump`), then run it on a SQLite export.

## Amendment (2026-11-27, decided by M): the database check runs on the database's own scenario

- **Why.** The check was hard-wired to the scenario `baseline` (dataset 1) in three places: the
  base epoch (`_epoch`), the next round's matching, options and pricing (default requests), and the
  returning elicitation round (default `MockConfig`, which reads dataset 1's processed folder). On
  a dataset 2 database (`upwork-2024`, ADR-0069/0070) it stopped with "no epoch in scenario
  'baseline'". So the check had only ever run on dataset 1 (the results above: copies of
  `baseline:5`).
- **Decision.**
  - `run_check(…, scenario=None)` takes the scenario (default: the elicitation settings' scenario,
    else `baseline`) and uses it for the base epoch, matching, options, pricing and the returning
    round. Settings for another scenario are refused.
  - CLI: `python3 -m mapek_service check --scenario upwork-2024`; the returning round's processed
    folder comes from the dataset registry (`input_data_transformation.datasets`), or
    `--processed`.
  - The returning round's elicitation log is written into the work copy, no longer into the
    dataset's processed folder.
  - Nothing else changes: same steps, criteria, tolerances, delivery draws and recording.
- **Test:** `test_mapek_gate.py::test_database_check_runs_on_the_scenario_of_the_database`.
- **Results on dataset 2** (SIMULATED; a SQLite copy of dataset 2 built with `scripts/arm.py`,
  epoch `upwork-2024:1`, κ 1 in force, 10 delivery draws; `results/d2-sqlite/mapek_check.json`):

  | | matches | locked | RESOLVED | slashed | disputed | matched share | realised share | newcomers | failed | mean factor |
  |---|---|---|---|---|---|---|---|---|---|---|
  | off | 32 | 26 | 24.8 | 1.2 | 0.9 | 101 % | 80 % | 4 % | 8 % | 0.924 |
  | on | 33 | 27 | 26.7 | 0.3 | 1 | 101 % | 84 % | 11 % | 5 % | 0.986 |

  The check **passes**: realised share 80.5 % → 83.6 % (the on round is at least as high in 9 of
  10 draws), newcomers' share 4 % → 11 %, failed share 8 % → 5 %.
- **What the "optimum" is.** The denominator (`welfare_true` of the off round) is the summed true
  utility of the **stable matching under the hidden true preferences** (`core.evaluate_truth`),
  not a welfare-maximising assignment. A matching can therefore exceed it, as here (matched share
  101 %). The sections above call it the "full-information optimum"; read it as this benchmark.
