# Phase 4 — option generation: input, output, and how one round of POTE is recorded

> Purpose of every table and column, in one list: [data dictionary](data-dictionary.md).
> **Status: built** (`option_service/`). Decision: [ADR-0040](../adr/0040-option-generation-on-matched-pairs.md);
> the core's rules: [ADR-0010](../adr/0010-option-generator-deterministic-core.md),
> [ADR-0011](../adr/0011-pareto-over-private-rankings.md); the RVs it uses:
> [ADR-0039](../adr/0039-rv-elicited-batna-hard-coded-reference.md). Previous phase:
> [`schema-phase3-matching.md`](schema-phase3-matching.md). Running it: `operations.md`.
> DDL: [`mysql_schema.sql`](../schemas/phase2/mysql_schema.sql). How it was built:
> implementation history.

## 1. What the step does

For each match of one matching run: take the job the hirer ranked the worker through; let each
side's enclave disclose its allow-listed non-financial limits; build every feasible template
(milestones, revision rounds, due day, review days); keep the templates that meet R1 (one bit
from the enclaves: the worker's floor ≤ the hirer's ceiling); let each enclave rank them
privately; keep the Pareto front's ends and the Kalai-Smorodinsky point, filled to at least three
from the next layers. Nothing priced, nothing private leaves.

```
matches (Phase 3) ──▶ job, worker, enclave inputs ──▶ disclosures (signed) ──▶ templates ──▶ R1 bits ──▶ private ranks ──▶ shortlist ≥ 3
                                                         pote_disclosures        option_assessments (PRIVATE)              option_sets, options
```

## 2. Input (database only)

| Input | Table | Used for |
|---|---|---|
| The matching run and its matches | `gigos.pipeline_runs` (step `matching`), `gigos.matches` | pairs, `ranked_for_job_id`, `price_risk` |
| Elicitation version | `gigos.epochs`, `gigos.elicitation_runs.mock_version` | must be ≥ 3 (RV elicited) |
| Job | `gigos.jobs` | deliverables, hours/week, included revisions, review days, due day, platform |
| Worker (public) | `gigos.workers` | lead time |
| Worker's enclave | `gigos_private.seat_private` (`private_inputs`, `struct_importance`) | capacity, turnaround, max revisions; elicited RV and price-for-terms steps (R1); importances (rank) |
| Hirer's enclave | `gigos_private.hirer_job_private`, `seat_private.struct_importance` | latest day; the job's elicited RV and steps (R1); importances (rank) |

Parameters (recorded in `pipeline_runs.params`): `matching_run_id`, `min_options` (3), `due_step`
(7 days), `review_window` (2 days), `stage_single` (true), `r1`.

## 3. Output

### `gigos.option_sets`

| Column | Type | Meaning |
|---|---|---|
| `pipeline_run_id` | VARCHAR(40) PK, FK → pipeline_runs | The options run |
| `match_id` | VARCHAR(40) PK | The match (Phase 3) |
| `matching_run_id` | VARCHAR(40) | Its matching run |
| `job_id` | VARCHAR(40) | The job of the pair (`ranked_for_job_id`; the hirer's first job for scenario data) |
| `hirer_id`, `worker_id` | VARCHAR(40) | The pair |
| `platform` | VARCHAR \| NULL | `freelancer` / `upwork` |
| `price_risk` | TINYINT(1) \| NULL | Copied from the match |
| `status` | VARCHAR | `ok` (≥ `min_options`), `fewer_than_min`, `no_option_above_rv`, `empty_zopa` |
| `reason` | TEXT \| NULL | Why, when not `ok` |
| `zopa` | JSON \| NULL | `{review_days: [min, max], windows: [{review_days, revisions, due_days: [earliest, latest]}]}` |
| `n_candidates` | INT | Templates built |
| `n_meet_rv` | INT | Templates meeting R1 |
| `n_pareto` | INT | Pareto front size (over the R1 templates) |
| `n_options` | INT | Options saved |
| `proposer` | VARCHAR | `enumerator` |
| `regenerations`, `fallback` | INT, TINYINT(1) | Proposer re-drafts and fallback (0 / false with the enumerator) |

### `gigos.options`

| Column | Type | Meaning |
|---|---|---|
| `option_id` | VARCHAR(40) PK | `O` + hash of (run, match, label) |
| `pipeline_run_id` | VARCHAR(40) FK → pipeline_runs | |
| `match_id` | VARCHAR(40) | |
| `label` | VARCHAR | `A`, `B`, `C`, … in the hirer's order |
| `milestones` | JSON array of arrays | Deliverables (or stages) per milestone, in order |
| `n_milestones` | INT | |
| `revisions` | INT | Revision rounds |
| `due_days` | DOUBLE | Due day (days from the start) |
| `review_days` | INT | Days the hirer has to review each delivery |
| `selection` | VARCHAR | `hirer_end`, `worker_end`, `ks`, `spread`, `fill` |

No price, no rank, no RV: Pricing (Phase 5) prices these by `match_id`.

### `gigos.pote_disclosures`

| Column | Type | Meaning |
|---|---|---|
| `pipeline_run_id`, `match_id`, `side` | PK | `side` = `worker` / `hirer` |
| `party_id` | VARCHAR(40) | Worker or hirer id |
| `fields` | JSON | Exactly the allow-listed fields shared (worker: `max_hours`, `lead_days`, `turnaround_days`, `max_revisions`; hirer: `deliverables`, `hours_per_week`, `min_revisions`, `review_days`, `review_days_min`, `review_days_max`, `max_deadline_days`) |
| `digest`, `signer`, `signature` | VARCHAR | Signed with the seat key (ADR-0028); `verify` checks them |

### `gigos_private.option_assessments`

PRIVATE, evaluation only: what each enclave computed for every template.

| Column | Type | Meaning |
|---|---|---|
| `pipeline_run_id`, `match_id`, `template_id` | PK | |
| `milestones`, `revisions`, `due_days`, `review_days` | JSON, INT, DOUBLE, INT | The template |
| `worker_floor` | DOUBLE | The worker's minimum €/h for this template (elicited RV and steps) |
| `hirer_ceiling` | DOUBLE | The hirer's maximum €/h for this template |
| `meets_rv` | TINYINT(1) | R1: floor ≤ ceiling (the only bit that left) |
| `hirer_rank`, `worker_rank` | INT \| NULL | Private ranks among the R1 templates (NULL if dropped) |
| `pareto_layer` | INT \| NULL | 1 = Pareto front |
| `chosen_label` | VARCHAR \| NULL | The option label, if chosen |

## 4. Results

**`baseline:4`** (after ADR-0039 amendments A and B; options run `Pf612ac1e1401ec4`): 8 pairs
(6 Freelancer, 2 Upwork), **8 `ok`**, 24 options (8 `hirer_end`, 8 `worker_end`, 8 `ks`); 362 of
384 templates meet R1; replay identical. The worker price check removed, before matching, the 11
pairs that had no option above the worker's RV.

**`baseline:3`** (options run `P14c179aafc5c072`, 2026-11-11):

| Measure | Value |
|---|---|
| Pairs | 19 (17 Freelancer, 2 Upwork) |
| `ok` | **7** (5 Freelancer, 2 Upwork), 23 options: 8 `hirer_end`, 8 `worker_end`, 7 `ks` |
| `fewer_than_min` | 1 (2 of 45 templates meet R1) |
| `no_option_above_rv` | 11 (all flagged `price_risk` in Phase 3) |
| `empty_zopa` | 0 |
| Templates built / meeting R1 | 810 / 329 |
| Options failing R1 | 0 |
| Terms that vary across options | due day, review days (1–4), revision rounds (0–3); milestones always 3 stages (both sides prefer more) |
| Replay (`verify`) | identical options, statuses and R1 bits; disclosures signed and inside the allow-lists |

## 5. R1 simulation (read-only)

`python3 -m option_service simulate-r1 [--epoch E | --matching-run R] [--min-options 3]`
(`option_service/r1_simulation.py`) builds the same templates as Phase 4 for one matching run and
counts what R1 keeps under three readings: `structural` (no price check), `posted` (worker floor
≤ the job's posted rate) and `ceiling` (worker floor ≤ hirer ceiling, the Phase 4 rule). It writes
nothing to the database, works on older epochs too (`rv_source = drawn` before mock version 3),
and writes `r1_simulation_YYYYMMDD.xlsx` (Summary; Pairs with both RVs; Templates (PRIVATE) with
floor, posted rate and ceiling). Its `ceiling` counts equal `n_meet_rv` and the `ok` pairs of a
Phase 4 run on the same matching run (tested).

| Epoch | RVs | Pairs | Templates | Reaching 3 options: structural / posted / ceiling |
|---|---|---|---|---|
| `baseline:2` | drawn | 17 | 630 | 17 / 5 / 5 |
| `baseline:3` | elicited | 19 | 810 | 19 / 7 / 7 (329 templates kept by `ceiling`) |
| `baseline:4` | elicited; hirer RV ≥ posted; worker price check | 8 | 384 | 8 / 7 / 8 (362 kept by `ceiling`) |

## 6. Review workbook

`python3 -m option_service review` writes `rawdata/processed/options/options_review_YYYYMMDD.xlsx`:
Summary, Option_Sets (one row per pair, with job, worker name, status and counts), Options (the
saved options next to the posted terms), Assessments (PRIVATE: floor, ceiling, R1 bit, ranks,
layer, label for every template) and Disclosures.
