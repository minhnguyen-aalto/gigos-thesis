# ADR-0057: The reliability factor can re-rank hirers' lists in matching (off by default, gated)

- **Status:** **Superseded by ADR-0059** (2026-11-12, M: the factor acts inside the hirer's scoring in a returning elicitation round; the re-ranking below and its gate were removed). Kept as history.
- **Code:**
  - `matching_service/reliability_rank.py` (`factors`, `rerank`, `gate`);
  - `MatchingRequest(reliability=True)`, `matching_service run --reliability`, `matching_service reliability-gate`;
  - `test_reliability_matching.py`.
- **Date:** 2026-11-12
- **Decided by:** M (Phase 7 plan, Q5): off by default, on only for evaluation runs, behind ADR-0027's gate.

## Context

- **ADR-0027** multiplies a hirer's utility for a worker by the worker's public reliability factor. The file runner did that.
- **ADR-0053** computes the factor on the database, and after delivery (ADR-0055, ADR-0056) it varies: on `baseline:5` from 0.87 to 1.77.
- **The database matching** ranks with the lists frozen in Phase 2 and ignored the factor.

## Decision

1. **Re-ranking.** With `reliability` on, each hirer's ranked list is re-sorted by the hirer's best accepted utility for the worker (from its enclave scores, `candidate_scores`) times the worker's factor.
   - A worker without a record gets ADR-0027's no-history factor, estimate / m with prior Beta(2m, 2(1 − m)). It is optimistic, so newcomers are not pushed down.
   - The set of acceptable workers does not change, only their order.
   - Ties and workers without a utility keep the signed order.
   - Workers' lists and the Gale-Shapley engine are unchanged.
2. **Frozen and replayable.**
   - The digest of the factors used is a run parameter, so a run with the factor on is a different run from the same market with it off.
   - The re-ranked lists are the run's frozen input (`epoch_preferences`), so `verify` replays it.
   - The signed vectors (ADR-0028) are verified as submitted. The re-ranking is a public, deterministic step on top of them, stated in the parameters.
3. **Gate (ADR-0027 item 6).** `reliability-gate` runs the next matching twice, as check runs without engagements, with the factor off and on. It reports:
   - matches;
   - newcomers' share of the matched workers, where a newcomer is a worker with no locked contract;
   - the mean factor of the matched workers;
   - matched workers below average;
   - pairs changed.

   It passes if newcomers' share does not fall by more than 2 points.

## Results (copy of the local database, `baseline:5`, after simulated delivery to 2027-12-31; next matching as of 2028-01-01)

| | Factor off | Factor on |
|---|---|---|
| Matches | 86 | 87 |
| Newcomers' share of matched workers | 3.5 % | 11.5 % |
| Mean factor of matched workers | 1.42 | 1.46 |
| Matched workers below average | 9 | 6 |

14 pairs changed. Newcomers' share **rose** by 8 points, so the gate passes. Both runs replay.

**Why newcomers gain.** ADR-0027's exploration gives a worker with no history the most optimistic estimate (factor 1.58 here). That is above workers whose record holds a late or abandoned contract. As in ADR-0027's results, exploration keeps access open, while workers below average lose places.

## Consequences

- The outer MAPE-K loop of ADR-0027 now closes on the real-data pipeline: delivery outcomes → reliability → the next matching. It stays off by default.
- Switching it on for the live matching is M's decision after the gate. The measured effect comes from simulated delivery (ADR-0055), not from real conduct.
- Verified skills in matching (ADR-0025) remain off, recorded only (ADR-0056).

## Re-run after the ADR-0051 amendment (2026-11-12)

| | Factor off | Factor on |
|---|---|---|
| Matches | 86 | 86 |
| Newcomers' share | 3.5 % | 10.5 % |
| Mean factor of matched workers | 1.43 | 1.48 |
| Matched workers below average | 7 | 4 |

21 pairs changed. The gate passes, because newcomers' share rose by 7 points.
