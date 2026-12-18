# ADR-0040: Phase 4 builds at least three un-priced option bundles per matched pair through one round of POTE, with R1 checked inside the worker's enclave

- **Status:** Accepted (built). Extends ADR-0010 and ADR-0011 to the real-data path; uses the
  elicited RVs of ADR-0039.
- **Date:** 2026-11-11
- **Decided by:** M (goal: for each matched pair in the database, un-priced bundles of
  milestones, revision rounds, due day and review days that trade these terms against each other,
  at least three per pair, saved for Pricing; the parties' agents share only what is needed
  (Partial Open Truthful Exchange, Raiffa 2007); R1: no option whose value to the worker falls
  below the worker's RV; R1 at the hirer's ceiling; staged milestones; weekly due days; review
  days ± 2; pairs below the minimum stored with a status, no re-match; enumerator, LLM optional)
- **Code:** `option_service/` (`service.py`, `repository.py`, `pote.py`, `review.py`,
  `__main__.py`), `option_generator.py` (`GridConfig`, `check_hirer_terms`,
  `structural_zopa_grid`, `milestone_plans`, `due_grid`, `enumerate_grid`, `valid_grid`,
  `pareto_layers`, `shortlist_min`), `llm_elicitation_enclave_v3.py` (`rank_contract_terms`,
  `REVIEW_SIGN`), `elicitation_mock/db.py` (four tables); `test_option_service.py`
- **Formats:** [`schema-phase4-options.md`](../architecture/schema-phase4-options.md)

## Context

The Option Generator existed only inside the file-based runner (ADR-0010, ADR-0011): a price-blind
core with allow-listed inputs, a coupled structural ZOPA, enumerated templates, private rankings
and a three-option Pareto shortlist. On the 17–19 matched pairs of the real data it could not meet
the goal: every job has one deliverable (no milestone choice), the review window was fixed, the
due days were only the two ends of each window (1–4 templates per pair), the shortlist returned *at
most* three, R1 was not checked (price only entered at Pricing), and nothing read the matches or
wrote options to the database.

## Decision

1. **A service per matching run** (`option_service`), built like Phase 3: a `pipeline_runs` row
   with step `options`, an idempotent run id from (step, matching run, parameters), status,
   failures recorded, `verify` by replay, callable from a UI button. It refuses an epoch whose
   elicitation run is older than mock version 3 (RV not elicited).
2. **Job of each pair** = `matches.ranked_for_job_id` (the job through which the hirer listed the
   worker); for scenario data, the hirer's first job. This is the job assignment deferred from
   Phase 3.
3. **POTE as one recorded round per pair:**
   - *Partial:* the worker's enclave discloses `max_hours, lead_days, turnaround_days,
     max_revisions`; the hirer's enclave `deliverables, hours_per_week, min_revisions,
     review_days, review_days_min, review_days_max, max_deadline_days`. Anything else refuses the
     message. Each disclosure is signed with the seat key and stored (`pote_disclosures`).
   - *Open:* the Option Generator builds every feasible template and both sides see the same set.
   - *Truthful:* the limits come from the enclave state that produced the Phase 2 vector.
4. **Wider template space:** review days within the hirer's bounds (posted ± 2, at least 1; the
   timeline rule couples them with the due day); due days at the earliest and latest feasible day
   and every 7 days between; milestones as every ordered split of the deliverables, and a single
   deliverable also in 2 or 3 stages (draft → final, draft → revised draft → final); revision
   rounds over the feasible range.
5. **R1 inside the enclaves, one bit per template:** the worker's floor for the template (its
   elicited RV and price-for-terms steps, ADR-0015) is at most the hirer's ceiling for it (the
   job's elicited RV and steps). Only the bit leaves; templates without it are dropped. The
   comparison stands in for a two-party protocol (both enclaves run in one process); the two
   numbers are kept in `gigos_private.option_assessments` for evaluation only.
6. **Private ranking with the review window:** each enclave ranks the passing templates under its
   contract-term importances (time, revisions, milestones) plus review days (hirer: more is
   better; worker: fewer is better; weight = an equal share until the interview asks it). Only
   ranks leave.
7. **At least three options:** the Pareto front's two ends and the Kalai-Smorodinsky point
   (ADR-0011), then filled from the rest of the front and the next Pareto layers, the most
   balanced first. Status per pair: `ok` (≥ 3), `fewer_than_min`, `no_option_above_rv`,
   `empty_zopa`. No re-match: Phase 3 is recorded and closed.
8. **Outputs:** `gigos.option_sets`, `gigos.options` (labels A, B, C…, terms and why each was
   chosen; no price, no rank), `gigos.pote_disclosures`, `gigos_private.option_assessments`, and
   `options_review_YYYYMMDD.xlsx`.

## Consequences

- `baseline:3`, matching run `Pc129669826410c7`, options run `P14c179aafc5c072`. Of 19 pairs:
  - **7 ok** (5 of 17 Freelancer, 2 of 2 Upwork), 23 options;
  - 1 `fewer_than_min` (2 of its 45 templates meet R1);
  - **11 `no_option_above_rv`**, all flagged `price_risk` in Phase 3;
  - 0 `empty_zopa`.
- 810 templates were built; 329 meet R1. Every saved option meets R1. Replay is identical.
- Every option has three staged milestones: both sides prefer more milestones (the hirer more
  checkpoints, the worker payment per delivery), so milestones do not trade against each other.
  The trade-offs are due day, review days and revision rounds. A worker who dislikes the
  overhead of milestones would need a new interview question.
- Most pairs fail R1 because Freelancer hirers' RVs come from a cheaper market than the Upwork
  workers' (ADR-0037). More Upwork jobs (the Apify export) are the expected remedy.
- The LLM proposer (ADR-0010) is not wired into the service yet; the enumerator is
  deterministic.
- `python3 -m option_service simulate-r1` reruns the R1 comparison (structural / posted /
  ceiling) read-only on any matching run, so new data can be checked before Phase 4 runs.
- Pricing (Phase 5) reads `options` by `match_id`; Q7 can count priced options from then on.
