# ADR-0061: The reliability factor is relative to a newcomer's estimate, so κ does not inflate every factor

- **Status:** Accepted (built). Amends ADR-0027 item 4 (the normalisation) and the results recorded under it in ADR-0059 and ADR-0060. **Completed by [ADR-0062](0062-reliability-factors-average-one-per-hirer.md):** the hirer's enclave rescales its candidates' factors to average 1; the `normalise` option below was removed.
- **Code:**
  - `gigos_market_runner.newcomer_estimate`, `reliability_base`, `reliability_estimates(…, normalise=None)`;
  - `RELIABILITY_NORMALISE = "newcomer"` (default), with `"market"` for ADR-0027 as first built;
  - `elicitation_mock/returning.factors` (the newcomer factor uses the same base);
  - the gate and the check record the normalisation in their `setup`;
  - `test_market_runner.py::test_the_factor_is_relative_to_a_newcomer_so_kappa_does_not_inflate_it`.
- **Date:** 2026-11-12
- **Decided by:** M, after the review of the exploration bonus: "fix the normalisation and re-run the gate and the database check".

## Context

- **The rule as first built.** ADR-0027 sets estimate = min(1, mean + κ·sd) and factor = estimate / m. Its stated intent is "an average worker keeps its utility and only the differences move the ranking".
- **The intent holds only at κ = 0.** For κ > 0 the bonus is added to everyone's estimate but the divisor stays m, so almost every factor rises above 1:
  - newcomers get 1.55 at κ 1 and 1.90 at κ 2 (m = 0.525);
  - even a worker with 1 success in 3 contracts gets 1.16 at κ 1.
- **Why that matters.** In a returning round the factor multiplies the hirer's feature values **before the BATNA test** (ADR-0059). Inflated factors push more candidates over hirers' BATNAs whatever their record. So κ mixed two effects:
  - **reallocation:** who ranks above whom;
  - **a level effect:** how many candidates are acceptable at all.

## Decision

1. **The factor is the estimate over a newcomer's estimate.** The newcomer's estimate is e₀ = min(1, m + κ·√(m(1 − m)/(s + 1))), with prior strength s = 2.
   - **Newcomers.** A worker with no history has factor 1 for every κ.
   - **Experienced workers.** A worker with a record has factor > 1 only if its own optimistic estimate exceeds a newcomer's. An exactly average worker with a long record falls below 1 once κ > 0: this is the exploration (an unknown is given the benefit of the doubt over a known average).
   - **κ = 0.** e₀ = m, so nothing changes from the first rule.
2. **One definition everywhere.** The same function serves the file runner, the database record (`gigos.reliability`), the newcomer factor of a returning round and the gate's synthetic markets. `normalise="market"` keeps the first rule for comparison only.
3. **Scope.** The estimate itself, the prior, κ and the gate's criteria are unchanged.

## Results (SIMULATED; copies of the local database, `baseline:5`; seed 1, 10 × 10 markets)

**Gate, against κ 1 in force.**

| Markets × rounds | κ 0 | κ 2 | κ in force after |
|---|---|---|---|
| 4 × 6, first rule (ADR-0060) | accepted | accepted | 2 |
| 8 × 8, first rule (ADR-0060) | accepted | rejected | 0 |
| 4 × 6, **this rule** | rejected: realised 80 % → 79 %, newcomers 19 % → 17 % | rejected: 80 % → 76 % | **1** |
| 8 × 8, **this rule** | rejected: 80 % → 78 % | rejected: 80 % → 79 % | **1** |

**What changed.**
- **The baseline.** κ 1's realised share on the held-out markets rises from 78 % to 80 %.
- **The verdict is now stable.** Both sample sizes keep κ 1.

**Database check: the next round with the factor off and on.**

| Rule | κ | Matches (off → on) | Realised share | Newcomers | Failed | Mean factor (on) | Result |
|---|---|---|---|---|---|---|---|
| first (ADR-0060) | 1 | 33 → 38 | 69 % → 80 % | 4 % → 16 % | 4 % → 3 % | 1.44 | passes |
| **this rule** | 1 | 33 → 31 | 69.1 % → 68.7 % | 3.6 % → 3.7 % | 3.6 % → 3.7 % | 0.97 | **fails** (realised share falls) |
| **this rule** | 2 (set by hand on a scratch copy; the gate rejects it) | 33 → 30 | 69 % → 64 % | 4 % → 4 % | 4 % → 12 % | 0.97 | fails |

**What this shows.**
- **The earlier gain was the level effect, not better targeting.** With the factor relative to a newcomer, the round's matches, realised share and newcomers' share hardly move at κ 1.
- **The first rule's gain.** It came from lifting almost every worker over hirers' BATNAs: 33 → 38 matches, newcomers 4 % → 16 %.
- **The factor's targeting.** On this market, after one SIMULATED delivery round, it does not improve the outcome.
- **The gate keeps the factor off.** The database check fails by 0.4 points of realised share, so returning rounds should not be switched on for this market on this evidence.
- **The level effect is smaller but not zero.** Experienced workers' factors now average a little below 1 (0.97 on the copy), so a few fall below hirers' BATNAs (33 → 31 matches). Only a factor whose average over the candidates is exactly 1 would leave the acceptable set's size unchanged.

## Consequences

- κ now changes the ranking between known and unknown workers, not how many candidates pass. The gate's verdict on κ no longer flips with the sample size on these markets.
- The results recorded in ADR-0059 (accepted entries 8,492 → 9,166) and ADR-0060 (the first rule's rows) were measured with the first rule. They stay as history.
- ADR-0027's own file-runner tables were measured with the first rule. `scripts/simulate_adaptation.py` now uses this rule; re-running them is open.
- **Open for M:**
  - whether to normalise by the average estimate of the round's candidates instead, which would remove the level effect entirely (newcomers would then sit above 1);
  - whether to accept that, on this market, the gate keeps the factor off.
