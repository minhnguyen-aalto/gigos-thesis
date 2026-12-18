# ADR-0006: Integrate the matching engine through its deferred-acceptance core, with independent checks

- **Status:** Accepted. Partly superseded by ADR-0007 once the runner calls the policy pipeline.
- **Date:** 2026-10-17
- **Decided by:** M
- **Code:** `gigos_market_runner.py` (`resolve_engine`, `match_pairs`, `load_gigos_engine`,
  `load_legacy_engine`, `run_matching`, `stability_report`); `test_market_runner.py`

## Context

The matching engine moved from the single file `matching_engine_simulation_v2.py` to the
configuration-driven package in `matching-engine/gigos/`. The package's `engine.py` is a generic
many-to-many deferred acceptance over proposer and acceptor preference lists, and `verify.py` is a
stability oracle that shares no code with it. The old file is still in the folder, so the runner
had silently kept using it.

## Decision

- The runner calls `gigos.engine.deferred_acceptance` and checks every result with
  `gigos.verify.violations`. `--engine auto` (the default) selects the gigos package if
  `matching-engine/gigos/` is present, otherwise the legacy file, otherwise the built-in reference
  engine. `--engine gigos | legacy | reference` forces a choice.
- Hirers (tasks) propose by default, as in `policy.matching.proposing_side = "task"`.
- Two independent references are kept: a built-in deferred acceptance (`run_matching`) and the
  runner's own stability check (`stability_report`).

## Consequences

- The thesis engine's output equals the reference engine's on 150 random many-to-many instances
  and on 100 generated 5 × 5 markets, each matched with both proposer sides. Since deferred acceptance with a fixed
  proposer side has a unique outcome, this is independent evidence that the engine returns the
  proposer-optimal stable matching.
- The two stability oracles agree on 200 random matchings, stable and unstable, restricted to
  mutually acceptable pairs (the inputs `verify.py` is defined for).
- **Bug found in `gigos/verify.py`.** If a matching contains a pair that is not mutually
  acceptable, `wants()` raises `KeyError` instead of reporting it, because it looks up the rank of
  a held partner that has none. The engine never produces such pairs, so no results are affected,
  but an independent oracle should report bad input rather than crash. Fix at line 39:
  `worst = max(rank_map[agent].get(h, float("inf")) for h in held)`. A test marked `xfail` tracks
  this; it will show as `xpassed` once the fix is applied.
- This integration uses only the engine's core. The engine's own preference pipeline
  (predicates, ontology, QoS, attested negotiation seeds) is bypassed, because the consultants
  supply finished ranked lists. ADR-0007 resolves this.

## Addendum 2026-11-10 — the matching step on the real-data path: goal, input, output, and what it must let us evaluate

*Added by M; this ADR's decision above is unchanged. The recording design is
[ADR-0034](0034-every-matching-epoch-is-recorded.md); the formats and results are in
[`schema-phase3-matching.md`](../architecture/schema-phase3-matching.md). Built in
`matching_service/`.*

### Goal

Turn the signed preference vectors of one market epoch into a **stable many-to-many matching**
with capacities, and record the epoch in full so that the market can be evaluated across epochs,
settings and scenarios. Matching sees only ordered lists and capacities: no prices (ADR-0004), no
private values. Tying a matched pair to one job is **not** part of this step; the next phase
(the Option Generator) does it, referring to each match by its `match_id`.

### Input (per epoch, from the database)

- The epoch's hirer and worker vectors (`gigos.hirer_vectors`, `gigos.worker_vectors`): ranked
  acceptable lists and capacities, each **signature verified** before use (ADR-0028).
- Parameters: proposing side (hirers by default, as decided above), scenario and epoch.
- For evaluation only: the hidden truth of synthetic seats (`gigos_private`).

### Process and why the output is what it is

1. **Mutual acceptability** — a pair can match only if each lists the other; list entries naming
   an agent outside the epoch are dropped. *Reason:* individual rationality.
2. **Deferred acceptance with capacities** by the reused core `matching-engine/gigos/matching`,
   hirers proposing. *Reason:* the result is stable and optimal for the proposing side among
   stable matchings; with a fixed proposer it is unique, so it can be re-derived.
3. **Independent checks** — the engine's Stability Resolver, the runner's `stability_report` and
   the reference engine; the **other proposing side** is also run. *Reason:* evidence of
   correctness without trusting one implementation; the two sides coincide exactly when the stable
   matching is unique, which measures how much the choice of proposer matters (question 2).
4. **Classify the unmatched** — every agent with capacity left gets a reason: empty list, no
   mutual partner, outcompeted, capacity unfilled. *Reason:* exclusion has different causes with
   different remedies (question 4).
5. **Evaluate under the truth** (synthetic seats) — the matching that true lists would give, its
   blocking pairs, partner agreement and welfare. *Reason:* the cost of interview error
   (question 5).
6. **Record the epoch** — who took part and every list as submitted, the parameters, the result
   with each side's rank of its partner, the checks, hashes and versions. *Reason:* the ten
   questions below need exactly these items, per epoch.

### Output

- **Pipeline runs** (`gigos.pipeline_runs`): the run log a UI button starts and polls.
- **Matches** (`gigos.matches`): hirer, worker, each side's rank of the other, and a stable
  `match_id` that later phases (options, pricing, contracts, escrow) refer to.
- **Unmatched** (`gigos.unmatched`): every agent with capacity left, with its reason.
- **Evaluations**: `gigos.matching_evaluations` (counts, ranks, checks, other side, certificate,
  input hash, versions) and `gigos_private.match_evaluation_truth` (under the truth).
- Recorded input: `gigos.epoch_participants`, `gigos.epoch_preferences`.

### What the recorded epochs must let us evaluate

| # | Question | Measure | Data items recorded per epoch | Where |
|---|---|---|---|---|
| 1 | Is the market getting thicker or thinner? | share of seats matched; share of empty lists; mutual edges; capacity filled | participants with capacity and list length; every list entry with mutual flag; matches | `epoch_participants`, `epoch_preferences`, `matches`, `matching_evaluations` |
| 2 | Is the result fair to both sides? | mean rank each side gets; pairs that differ between hirer- and worker-proposing results; unique stable matching yes/no | `hirer_rank`, `worker_rank` per match; the other proposing side's result | `matches`, `matching_evaluations` |
| 3 | Is work concentrating on a few people? | Gini of matches per worker; share held by the top 10 % of workers; share never matched over N epochs | matches per worker per epoch; participants per epoch (the denominator) | `matches`, `epoch_participants`, `epochs` (order) |
| 4 | Who is persistently left out, and why? | agents unmatched in k consecutive epochs, by reason | unmatched agents with reason, per epoch | `unmatched` |
| 5 | How much does interview error cost? | blocking pairs and partner agreement under the hidden true preferences; welfare lost | the matching under true lists, its blocking pairs, agreement, welfare | `gigos_private.match_evaluation_truth` (synthetic seats only) |
| 6 | Do the market rules help? | questions 1–5 compared across settings on the same data | elicitation settings (skill model, scope, timeline) and matching parameters, with a scenario | `epochs`, `pipeline_runs.params`, `elicitation_runs.settings_json` |
| 7 | Does matching lead to contracts? | funnel matched → priced → signed → delivered → disputed | a stable `match_id` that the later phases reference | `matches.match_id` (later phases add the rest) |
| 8 | Stable partnerships or churn? | share of pairs repeated from the previous epoch | matches in epoch order within a scenario | `matches`, `epochs.epoch_no` |
| 9 | Signs of manipulation? (ADR-0024) | seats whose list changes between epochs while their public profile does not | per seat per epoch: hash of the list, hash of the public profile, vector digest | `epoch_participants` |
| 10 | Can anyone audit an epoch? (ADR-0021) | re-running the epoch from its recorded input gives the same input hash, certificate and matches | canonical input hash, certificate, audit digest, engine and code version, parameters, the submitted lists | `matching_evaluations`, `epoch_preferences`, `epoch_participants` |
