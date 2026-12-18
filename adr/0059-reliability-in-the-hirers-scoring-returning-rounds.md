# ADR-0059: The reliability factor acts inside the hirer's scoring, in a returning elicitation round; it supersedes ADR-0057

- **Status:** Accepted (built; MAPE-K fix M1). **Supersedes ADR-0057**: the re-ranking of signed lists in matching is removed.
- **Code:**
  - `elicitation_mock/returning.py` (`factors`, `carried_limits`, `load`, `run_round`, `returning_config`);
  - `--returning` on `python3 -m elicitation_mock.hirers` and `python3 -m elicitation_mock.workers`;
  - hirer listings carry `reliability_factor` (`elicitation_mock/hirers.py`);
  - `elicitation_runs.returning_round`;
  - delivery runs refresh the reliability record after settlement;
  - `test_returning_round.py`.
  - **Removed:** `matching_service/reliability_rank.py`, `MatchingRequest.reliability`, `matching_service run --reliability`, `reliability-gate`, `test_reliability_matching.py`.
- **Date:** 2026-11-12
- **Decided by:** M (MAPE-K fixes plan):
  - Q1: a new elicitation run per epoch for returning seats;
  - Q2: withdraw ADR-0057;
  - Q5: workers only.

## Context

- **What Algorithm 12 specifies** (ADR-0027, lines 17–18): returning seats rank the **new** round's listings with the beliefs their enclave holds. Each worker listing carries its public reliability factor, and the hirer's enclave multiplies the worker's **feature values** by it (`gmr.market_hirer_features`) **before** comparing with its BATNA.
- **What ADR-0057 did instead:** it only re-ordered the hirers' already-signed lists, so it could neither drop a worker nor add one. Keeping both would have counted the factor twice.

## Decision

1. **A returning round.** `rt.run_round` (or the elicitation programs with `--returning`) elicits the same seats again with the same hidden truth and seed, so the interview answers and importances are the same. Two things are carried from the database:
   - **the reliability factors** (`gigos.reliability`, ADR-0053), with the newcomer factor for workers without a record;
   - **the RVs a party refined** (ADR-0047). The party's own latest refined value is its answer in the new round, and the loop never changes a limit.
2. **The factor sits inside the hirer's enclave.** Hirers score worker listings with `market_hirer_features`, the file runner's function, which multiplies the feature values by the factor before the BATNA test. Workers' scoring is unchanged.
3. **A new run and epoch.** The digest of the factors and carried limits enters the run id, so the round is a new elicitation run and a new epoch (ADR-0034).
   - Every vector is signed for that run (ADR-0028).
   - `elicitation_runs.returning_round` records the digest, κ, market rate, newcomer factor and counts, never a per-worker factor or a limit.
   - Matching on the new epoch is unchanged and replays.
4. **Refresh after settlement.** A delivery run that settles contracts refreshes the reliability record, so the next round reads the latest outcomes.

## Results (copy of the local database, `baseline:5`, after SIMULATED delivery to 2027-12-31)

| | Value |
|---|---|
| Reliability record | 64 workers; market rate 0.525; factors 0.88–1.82; newcomer factor 1.55 |
| Returning round | run `27d7900b880a33a8`, epoch `baseline:6`: 1,512 hirer and 132 worker vectors, 0 carried limits (none refined) |
| Hirers' accepted (seat, worker, job) | 8,492 → 9,166 (23 dropped, 697 added) |
| Next matching (as of 2028-01-01) | 38 matches; 74 busy (done) jobs and 2 blocked pairs sit out; replays |

**Newcomers gain.** ADR-0027's optimism gives every worker without a record a factor above 1 (1.55 here). That lifts many of them above hirers' BATNAs, which is why 697 entries were added. This is the exploration ADR-0027 intends, and its size depends on κ, which M2's gate decides (ADR-0060).

## Consequences

- Algorithm 12's Execute step now runs on the database as designed.
- ADR-0057's results stay in that ADR as history, measured with the withdrawn re-ranking.
