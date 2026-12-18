# ADR-0034: Every matching epoch is recorded in full, and the data it rests on is versioned, so the market can be evaluated over time

- **Status:** Accepted (built). Partly supersedes ADR-0033
  (decision 3: public tables are no longer reloaded; the elicitation run id includes the data).
- **Date:** 2026-11-10
- **Decided by:** M (the ten evaluation questions; epochs entered later by a UI or a robot to
  simulate scenarios); the record layout below fills in the rest
- **Code:** `matching_service/` (`engine_adapter.py`, `core.py`, `service.py`, `repository.py`,
  `matching_analytics.py`, `review.py`, `__main__.py`), `elicitation_mock/db.py` (new tables, upsert,
  migration), `elicitation_mock/common.py` (`ensure_epoch`, `load_public`, `run_id`),
  `test_matching_service.py`, `test_docs_schemas.py`
- **Formats:** [`schema-phase3-matching.md`](../architecture/schema-phase3-matching.md);
  the questions: [ADR-0006 addendum](0006-matching-engine-integration.md)

## Context

The matching step must answer ten questions (ADR-0006 addendum): market thickness, fairness
between the sides, concentration, persistent exclusion, the cost of interview error, the effect of
the rules, the funnel to contracts, churn, manipulation signals and auditability. Almost all of
them are about **change across epochs**, not one run: the same agents over time, the same data
under different rules, an epoch re-derived later. Later, a UI and a test robot will enter new
postings, profiles and answers to simulate scenarios, so epochs will differ in who takes part.

Two properties of the Phase 2 store (ADR-0033) prevent this:

1. Its `run_id` is a hash of the settings and mock parameters only. New data under the same
   settings gets the same id, and the rerun **replaces** the previous epoch's vectors.
2. Each run **deletes and reloads** `hirers`, `jobs` and `workers`. Once matches refer to them,
   a reload either fails on the foreign keys or, without them, loses the profiles of agents who
   have left.

A matching result alone is also not enough: questions 1, 4 and 9 need what was *submitted* (who
took part, every list entry), not only what matched.

## Decision

0. **Reuse the Layer 3.3 core, nothing else.** `matching-engine/gigos/matching` (ingestion,
   Phase I, sequencer, proposal–rejection loop, capacity manager, Stability Resolver, emitter) is
   called through one adapter, `matching_service/engine_adapter.py`, with explicit parameters
   (proposing side, ascending round order, no re-match). The policy harness (`policy.json`,
   scoring, predicates, generator, pipeline) is not used: preferences come from the elicited
   vectors (ADR-0013). Review: the core imports only `canon` and `errors` (enforced by its
   architecture test), validates its input strictly, re-checks every result for stability and
   raises otherwise, issues a certificate and an audit digest, and passes its 112 tests; the
   ADR-0006 `verify.py` defect no longer exists. Gaps handled in the adapter: ids outside the
   epoch are filtered, hirers need capacity ≥ 1, the worker side's remaining capacity and the
   reasons for being unmatched are computed outside the engine, and the engine version (a content
   hash) is recorded with each run.
1. **Scenarios and epochs are first-class.** `gigos.scenarios` (a named experiment: baseline, a
   rule variant, a robot script) and `gigos.epochs` (scenario, sequential `epoch_no`, data source
   `import | ui | robot`, the elicitation run it uses). Phase 2 creates the epoch of each run.
2. **One run log for every step.** `gigos.pipeline_runs` (step, epoch, parameters, status
   `running → succeeded | failed`, timing, summary, error) — what a UI button starts and polls.
   The run id is a hash of step, epoch and parameters, so the same request returns the stored
   result unless forced; a run stuck in `running` for 15 minutes counts as failed.
3. **The submitted input is frozen per run.** `epoch_participants` (side, capacity, list length,
   hash of the list, hash of the public profile, vector digest) and `epoch_preferences` (every list
   entry with `in_market` and `mutual` flags) make the run replayable (`verify`) and answer
   questions 1, 4, 9 and 10 even after vectors change.
4. **Four kinds of output.** `matches` (hirer, worker, each side's rank of the other, a stable
   `match_id` for later phases — no job: that is the next phase's step); `unmatched` (every agent
   with capacity left and its reason, stored so the reason stays as decided at the time);
   `matching_evaluations` (counts, mean ranks, checks, the other proposing side's result,
   certificate, audit digest, input hash, versions); and the pipeline run.
5. **Evaluation under the truth stays private.** `gigos_private.match_evaluation_truth` holds the
   matching true lists would give, its blocking pairs, partner agreement and welfare; only for
   seats with a hidden truth. Phase 2 stores the outside option's feature values (`ref_values`)
   so the true BATNA can be rebuilt.
6. **The data under the epochs is versioned, not reloaded.** Public profiles and picks are
   upserted and never deleted, with `first_seen_epoch` and `last_seen_epoch`; the elicitation
   `run_id` includes the hash of the processed data it read; an existing database is migrated in
   place (missing columns added).
7. **Records are append-only across runs.** A forced rerun replaces only its own rows.

## Consequences

- Each of the ten questions maps to stored items (ADR-0006 addendum) and is computed by
  `matching_service/matching_analytics.py`; first results (baseline epoch 1): 19 matches, unique stable
  matching, workers get their first choice (mean rank 1.05) and hirers about their sixth (5.9),
  Gini 0.87, no loss under the true preferences, replay identical.
- The store grows per epoch by about the size of the submitted lists (≈ 5,000 rows for the current
  market) plus the matches; small for MySQL.
- Phase 2 changed: `load_public` is an upsert, the `run_id` takes the data hash, the public
  tables have epoch columns. An existing database migrates in place; its earlier run stays,
  outside any epoch, and the next Phase 2 run becomes `baseline:1`.
- The UI and the robot only have to create an epoch and write raw records; every later step runs
  per epoch through `pipeline_runs` the same way.
- Question 7 (funnel) is answered only when the later phases reference `match_id`; their designs
  must do so.
- Hashes and the frozen input make an epoch auditable off chain now and committable on chain later
  (ADR-0021) without a format change.
