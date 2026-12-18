# ADR-0062: Inside the hirer's enclave, the reliability factors of a job's candidates are rescaled to average 1, so they only reorder them

- **Status:** Accepted (built). Completes ADR-0061: the public factor stays relative to a newcomer.
- **Code:**
  - `gigos_market_runner.factors_for_hirer`, called before the hirer's scoring in the file runner (`rank_counterparts`) and in a returning elicitation round (`elicitation_mock/hirers.py`);
  - `elicitation_mock.returning.SCORING_RULE` enters the run id;
  - `mapek_service.check` reports `hirer_accepts`;
  - ADR-0061's `normalise` option is removed (one rule);
  - tests in `test_market_runner.py`.
- **Date:** 2026-11-12
- **Decided by:** M: "dividing by the average estimate of each hirer's candidates, so the factors average 1 and only reorder them. I want to make it simple."

## Context

The factor multiplies a candidate's feature values **before** the hirer's BATNA test (Algorithm 12 line 18). Any factor that does not average 1 over a hirer's candidates also changes **how many** candidates pass, not only their order. ADR-0061 made a newcomer's factor 1, which shrank this level effect but did not remove it: the known workers' factors averaged 0.97.

## Decision

1. **One public number, unchanged.** `gigos.reliability.factor` stays the estimate over a newcomer's estimate (ADR-0061). It is published on the listing.
2. **One step in the hirer's enclave.** For each job:
   - take the candidates the hirer can score, i.e. those that pass the hard filters (skill overlap, lead time);
   - divide every candidate's factor by their average;
   - then score as before, including the BATNA test.

   The rescaled factors of the scorable candidates average exactly 1. Because the base cancels, only the ratios between workers matter, and κ decides those ratios.
3. **A rule change is a new run.** The scoring rule is part of a returning round's digest, so a different rule gives a different elicitation run id.

## Results (SIMULATED; copies of the local database, `baseline:5`; seed 1, 10 × 10 markets)

**Gate, against κ 1 in force.** κ 1 stays at both sample sizes.

| Markets × rounds | κ 0 | κ 2 |
|---|---|---|
| 4 × 6 | rejected: realised 79 % → 77 %, newcomers 19 % → 17 % | rejected: 79 % → 74 % |
| 8 × 8 | rejected: 80 % → 79 % | rejected: 80 % → 78 % |

**Database check, κ 1: the next round with the factor off and on.**

| Rule | Hirers' accepted entries | Matches | Realised share | Newcomers | Failed | Result |
|---|---|---|---|---|---|---|
| estimate / m (ADR-0027 as first built) | 8,492 → 9,166 (+7.9 %) | 33 → 38 | 69 % → 80 % | 4 % → 16 % | 4 % → 3 % | passes |
| estimate / newcomer (ADR-0061) | 8,492 → 8,255 (−2.8 %) | 33 → 31 | 69.1 % → 68.7 % | 3.6 % → 3.7 % | 3.6 % → 3.7 % | fails |
| **per-hirer average 1 (this ADR)** | 8,492 → 8,327 (−1.9 %) | 33 → 31 | 69.1 % → 68.6 % | 3.6 % → 3.7 % | 3.6 % → 14.8 % | **fails** |

**The same check over 10 delivery draws** (`--delivery-seeds 10`). The matching and contracts are identical; only the SIMULATED delivery plans are redrawn, and the workers' hidden risks stay fixed.

| | Off | On |
|---|---|---|
| Realised share, mean | 69.0 % | 69.4 % |
| Realised share, per draw | 63.7–71.5 % | 67.1–70.3 % |
| Failed share, mean | 6.4 % | 8.5 % |
| Newcomers' share | 3.6 % | 3.7 % |
| **Result (on the means)** | | **passes** |

The on − off difference in realised share is +0.4 points on average. Across draws it has a standard deviation of 2.7 points (−2.8 to +6.7), so its standard error is about 0.8 points.

**What this shows.**
- **On this market the factor is neutral within the noise.** One draw failed the check by 0.5 points, while the mean of ten draws passes by 0.4. Neither result is a real difference. The strict "realised share does not fall" criterion decides on noise again, here in the delivery draws rather than in the held-out markets.
- **The level effect is nearly gone.** The acceptable set changes by 1.9 %, against +7.9 % under the first rule. It is not exactly zero because reordering around the BATNA moves some candidates over it and others under it.
- **The matching is the same as under ADR-0061.** The round's matched pairs, and so the matched share (78.2 %), are identical.
  - The failed share differs only through the SIMULATED delivery draws, which are seeded by the contracts' hashes. Those hashes change with the run id.
  - So a single round's failed share is noise of several points. Here 3 disputes arrived instead of 0.
- **On this market the factor's reordering neither helps nor hurts** measurably (+0.4 ± 0.8 points over 10 draws).
- **The first rule's apparent gain came from inflating every factor.** That is now ruled out by design.

## Consequences

- The rule is simple and has one definition everywhere:
  - public factor = estimate / newcomer's estimate;
  - the hirer's enclave rescales its own candidates' factors to average 1.
- κ now only decides how much a newcomer is preferred over a known average worker.
- **Open for M:**
  - ~~repeat the database check with several delivery seeds~~ (done: `--delivery-seeds`, default 10);
  - whether the gate's criteria should allow for noise, for example a tolerance on the realised share or a paired test over the draws, since the strict rule now flips on noise in both layers;
  - ~~ADR-0027's file-runner tables should be re-run under this rule~~. They were re-run: the loop is close to neutral on surplus, still lowers failures (8 % → 6–7 %) and widens access (newcomers 23 % → 26 % at 10 × 30). The gate keeps κ 1. See ADR-0027.
