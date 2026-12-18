# Phase 3 — matching per epoch: input, output, and how the records answer the evaluation questions

> Purpose of every table and column, in one list: [data dictionary](data-dictionary.md).
> **Status: built** (`matching_service/`). Decision: [ADR-0034](../adr/0034-every-matching-epoch-is-recorded.md).
> **Seats (ADR-0066):** the hiring seats are **jobs** (capacity 1, the list in `gigos.job_vectors`), so `epoch_participants.side` and `epoch_preferences.owner_side` are `job` or `worker`, a match's `ranked_for_job_id` is its seat and `hirer_id` the job's owner. Hand-written scenarios and runs before ADR-0066 keep hirer seats. See [ADR-0066](../adr/0066-jobs-are-the-matching-seats.md).
> Goal, process and the ten questions: [ADR-0006 addendum](../adr/0006-matching-engine-integration.md).
> Previous phase: [`schema-phase2-elicitation.md`](schema-phase2-elicitation.md). Running it:
> `operations.md`. Machine-readable: the DDL in
> [`mysql_schema.sql`](../schemas/phase2/mysql_schema.sql) and the JSON columns in
> [`json_columns.schema.json`](../schemas/phase2/json_columns.schema.json), both checked by
> `test_docs_schemas.py`.
> Scenario markets: [ADR-0036](../adr/0036-scenario-markets-for-testing-the-matching.md),
> format [`scenario.schema.json`](../schemas/phase3/scenario.schema.json). How this phase was built:
> implementation history.

## 1. What the step does

For one **epoch** (a round of the market inside a **scenario**), Phase 3 reads the epoch's signed
vectors from the database, verifies every signature, and computes the stable many-to-many matching
with capacities using the Layer 3.3 core `matching-engine/gigos/matching` (reused as is through
`matching_service/engine_adapter.py`; the policy harness is not used). It checks the result three
ways (the engine's Stability Resolver, the runner's `stability_report`, the reference engine), runs
the **other proposing side** for comparison, classifies every unmatched agent, judges the matching
under the hidden true preferences (synthetic seats), and records everything per run.
**Job assignment is not part of this step**: it belongs to the next phase (the Option Generator),
which refers to the matches by `match_id`.

```
UI button / CLI / Python ─▶ matching_service.service.run_matching(MatchingRequest)
                               │  pipeline_runs: queued → running → succeeded | failed (idempotent)
                               ├─ repository.load_vectors   (gigos.*_vectors, signatures verified)
                               ├─ core.match                (pure; engine_adapter → gigos.matching)
                               ├─ core.evaluate_truth       (gigos_private, evaluation only)
                               └─ repository.write_result   (one transaction)
```

## 2. Input (database only)

| Table | Used for |
|---|---|
| scenarios, epochs | Which epoch; its `elicitation_run_id` |
| hirer_vectors, worker_vectors (that run) | Ranked lists and capacities; every ADR-0028 signature verified, a failure stops the run |
| gigos_private: candidate_scores, seat_private, hirer_job_private | Evaluation under the truth only (Q5): feature values, hidden θ, reference values |

Rules: a hirer needs capacity ≥ 1 (the engine's rule for tasks); list entries naming an agent
outside the epoch are dropped; a pair can match only if each lists the other.

Parameters (`MatchingRequest`): `scenario` (default `baseline`), `epoch_id` (default the latest
of the scenario), `proposer` (`hirers` default, `workers`), `force`, `evaluate_truth`,
`requested_by` (`cli`, `api`, `ui`, `robot`).

## 3. Output — four kinds of record

| Output | Tables |
|---|---|
| **Pipeline runs** | `pipeline_runs` (+ `scenarios`, `epochs` it belongs to) |
| **Matches** | `matches` |
| **Unmatched** | `unmatched` |
| **Evaluations** | `matching_evaluations` (public), gigos_private.match_evaluation_truth (private) |
| *Recorded input* (needed by Q1, Q4, Q9, Q10) | `epoch_participants`, `epoch_preferences` |

### `gigos.scenarios`

| Column | Type | Meaning |
|---|---|---|
| `scenario_id` | VARCHAR(40) PK | e.g. `baseline`, `scope-off`, `robot-churn-01` |
| `description` | TEXT \| NULL | What the scenario tests |
| `created_at` | VARCHAR (ISO, UTC) | |

### `gigos.epochs`

| Column | Type | Meaning |
|---|---|---|
| `epoch_id` | VARCHAR(40) PK | `<scenario_id>:<epoch_no>` |
| `scenario_id` | FK → scenarios | |
| `epoch_no` | INT | 1, 2, … within the scenario: the time axis of Q3, Q4, Q8, Q9 |
| `data_source` | VARCHAR | `import`, `ui` or `robot` |
| `elicitation_run_id` | VARCHAR(40) | The vectors of this epoch |
| `created_at` | VARCHAR | |
| `note` | TEXT \| NULL | What changed in this epoch |

Phase 2 creates the epoch (`--scenario`, `--data-source`, `--note`); `matching_service
epoch-create` puts an existing elicitation run into another scenario (e.g. to compare rules on the
same data).

### `gigos.pipeline_runs`

| Column | Type | Meaning |
|---|---|---|
| `pipeline_run_id` | VARCHAR(40) PK | `P` + hash of (step, epoch, parameters): the same request gets the same id |
| `epoch_id` | FK → epochs | |
| `step` | VARCHAR | `matching` (later `options`, `pricing`, …) |
| `params` | JSON `{proposer, engine}` | |
| `params_sha` | VARCHAR(64) | Hash of `params` |
| `status` | VARCHAR | `running`, `succeeded`, `failed` (`queued` reserved for an asynchronous API) |
| `requested_by` | VARCHAR | `cli`, `api`, `ui`, `robot` |
| `started_at`, `finished_at` | VARCHAR \| NULL | ISO, UTC |
| `summary` | JSON \| NULL | Headline numbers for a UI (matches, unmatched, mutual edges, checks, certificate) |
| `error` | TEXT \| NULL | Message of a failed run |

A second identical request returns the stored result (`reused: true`) unless `force`; a run left
`running` for more than 15 minutes counts as failed.

### `gigos.epoch_participants`

| Column | Type | Meaning |
|---|---|---|
| `pipeline_run_id` | PK, FK → pipeline_runs | |
| `agent_id` | PK | Hirer or worker |
| `side` | VARCHAR | `hirer` / `worker` |
| `capacity` | INT | From the vector, cut to what is free in this round (ADR-0042: a worker's max gigs minus its active pairs; a hirer's free jobs); 0 when it sat out |
| `n_acceptable` | INT | Length of the submitted list |
| `list_sha` | VARCHAR(64) | Hash of the ordered list (Q9) |
| `profile_sha` | VARCHAR(64) | Hash of the public profile (Q9) |
| `vector_digest` | VARCHAR | The signed digest (ADR-0028) |
| `signature_ok` | TINYINT(1) | Always 1 in a succeeded run |
| `availability` | VARCHAR \| NULL | `free`, `reduced` or `busy` (sat out; not in the engine input) — ADR-0042; NULL before it |
| `excluded` | JSON \| NULL | Counterparts removed from the signed list this round: `[{id, why: busy \| no free job \| blocked \| not enough hours}]` (hours: ADR-0044) |

### `gigos.epoch_preferences`

| Column | Type | Meaning |
|---|---|---|
| `pipeline_run_id` | PK | |
| `owner_id` | PK | Whose list |
| `owner_side` | VARCHAR | `hirer` / `worker` |
| `pref_rank` | PK INT | 1 = best |
| `counterpart_id` | VARCHAR(40) | Listed agent |
| `in_market` | TINYINT(1) | Both are in the epoch, so the entry reached the engine |
| `mutual` | TINYINT(1) | The counterpart lists the owner too |

### `gigos.matches`

| Column | Type | Meaning |
|---|---|---|
| `match_id` | VARCHAR(40) PK | `M` + hash of (run, hirer, worker): what later phases refer to (Q7) |
| `pipeline_run_id` | FK → pipeline_runs | |
| `hirer_id` | FK → hirers | |
| `worker_id` | FK → workers | |
| `hirer_rank` | INT | Where the hirer ranked this worker (Q2) |
| `worker_rank` | INT | Where the worker ranked this hirer (Q2) |
| `ranked_for_job_id` | VARCHAR(40) \| NULL | The job through which the hirer listed this worker (from its Phase 2 scores). Describes the ranking; it is **not** a job assignment (the next phase assigns) |
| `job_rank` | INT \| NULL | The worker's position on that job's own list (the job's accepted candidates, by the hirer's utility). For a one-job hirer it equals `hirer_rank`; a hirer with several jobs merges their lists, so `hirer_rank` can exceed 5 while `job_rank` stays small |
| `job_pick_rank` | INT \| NULL | Position among the job's saved top-5 picks; NULL when the worker entered as an applicant (it picked the job) |
| `price_risk` | TINYINT(1) \| NULL | ADR-0039: either side's enclave flagged a price risk for the job that put the pair on its list (the worker's asking rate above the job's elicited RV, or the posted rate below the worker's elicited RV). A one-bit warning from inside each enclave; no rate leaves. NULL for scenario data |

### `gigos.unmatched`

Every agent with capacity left after the matching, with the reason fixed at the time of the run.

| Column | Type | Meaning |
|---|---|---|
| `pipeline_run_id` | PK | |
| `agent_id` | PK | |
| `side` | VARCHAR | |
| `capacity`, `filled` | INT | `filled < capacity` |
| `n_acceptable` | INT | Usable list length |
| `n_mutual` | INT | Mutually acceptable partners |
| `reason` | VARCHAR | `capacity unfilled` (filled > 0), `empty list`, `no mutual partner`, `outcompeted` (had mutual partners, all filled with agents they preferred) |

### `gigos.matching_evaluations`

| Column | Type | Meaning |
|---|---|---|
| `pipeline_run_id` | PK | |
| `epoch_id`, `elicitation_run_id` | VARCHAR(40) | |
| `proposer`, `engine` | VARCHAR | |
| `engine_version` | VARCHAR | Content hash of the engine core (Q10: replay with the same code) |
| `code_version` | VARCHAR | Content hash of `matching_service` |
| `input_sha256` | VARCHAR(64) | Hash of the canonical engine input (Q10; ready for an on-chain commitment, ADR-0021) |
| `context` | JSON | Context passed to the engine (part of the certificate) |
| `certificate` | VARCHAR | The engine's stability certificate |
| `audit_digest` | VARCHAR | Digest of the full proposal history |
| `rounds`, `proposals`, `evictions` | INT | Engine work |
| `n_hirers`, `n_workers` | INT | Seats in the market |
| `n_hirers_with_list`, `n_workers_with_list` | INT | Seats with a non-empty list |
| `n_mutual_edges` | INT | Usable edges |
| `hirer_capacity`, `worker_capacity` | INT | Total capacity per side |
| `n_matches` | INT | |
| `mean_hirer_rank`, `mean_worker_rank` | DOUBLE \| NULL | Q2 |
| `blocking_pairs`, `ir_violations` | JSON arrays | On the submitted lists (always empty for a stable result) |
| `reference_agrees` | TINYINT(1) | Same pairs as the reference engine |
| `other_side_n_matches` | INT | Matches when the other side proposes |
| `other_side_pairs_differ` | INT | Pairs in one result only (0 = the stable matching is unique) |
| `signatures_verified` | INT | Vectors verified |
| `cooldown_blocking_pairs`, `n_cooldown_blocking` | JSON \| NULL, INT \| NULL | ADR-0046: (hirer, worker) pairs that would block this matching if the refused pairs in their cooldown were put back on the lists |

### `gigos_private.interest_signals`

PRIVATE (US-43/44, interest-signals plan): a hirer's or a worker's hidden mark on a candidate pair.
Append-only; the latest row per (party, job, worker) is in force. Only the matching engine reads it,
and only from the next round; it never breaks the rate band or a capacity. Written by the admin
console (`POST /signals`), never served by `gigos_api`.

| Column | Type | Meaning |
|---|---|---|
| `seq` | PK INT | Order of the mark (append-only) |
| `party_id` | ID | Who marked: the hirer of the job, or the worker |
| `side` | STR | `hirer` or `worker` |
| `job_id` | ID | The job of the pair |
| `worker_id` | ID | The worker of the pair |
| `mark` | STR | `interested`, or `withdrawn` (cancels an earlier mark); the admin console's API calls it `signal` (SIGNAL is a reserved word in MySQL) |
| `at` | STR | When (UTC) |
| `epoch_seen` | ID, null | The latest epoch when the mark was made |

### `gigos_private.match_evaluation_truth`

Evaluation only; exists for seats with a hidden truth (synthetic or mocked).

| Column | Type | Meaning |
|---|---|---|
| `pipeline_run_id` | PK | |
| `n_seats_with_truth` | INT | |
| `n_true_matches` | INT | Matches when every seat submits its true list (same candidates and hard filters, ranked by true θ against the true BATNA) |
| `true_pairs` | JSON | Those pairs |
| `blocking_true` | JSON | Pairs of the actual matching that block under the true preferences |
| `n_blocking_true` | INT | |
| `partner_agreement` | DOUBLE | Share of agents with the same partners in both matchings |
| `welfare_actual`, `welfare_true` | DOUBLE | Sum of both sides' true utilities in each matching |

## 4. The ten questions (`matching_service/matching_analytics.py`)

| # | Function | Computed from |
|---|---|---|
| 1 | `q1_thickness` | `matching_evaluations`, `matches`: lists, mutual edges, matched shares, capacity fill |
| 2 | `q2_fairness` | mean ranks; pairs differing between the two proposing sides |
| 3 | `q3_concentration` | matches per worker over the scenario's epochs (participants as denominator): Gini, top-10 % share, never matched |
| 4 | `q4_exclusion` | `unmatched` with `filled = 0` in consecutive epochs, by reason |
| 5 | `q5_interview_error` | `match_evaluation_truth` |
| 6 | `q6_rules` | runs across scenarios with the elicitation settings and the matching parameters |
| 7 | `q7_funnel` | matched count per run; priced/signed/delivered once later phases reference `match_id` |
| 8 | `q8_churn` | pairs repeated from the previous epoch |
| 9 | `q9_list_changes` | seats whose `list_sha` changed while `profile_sha` did not |
| 10 | `q10_audit` | `verify`: replay from `epoch_participants` + `epoch_preferences`; same input hash, certificate, matches and engine version |

`python3 -m matching_service analytics` prints them; the review workbook
`matching_review_YYYYMMDD.xlsx` has a "10 Questions" sheet and one sheet per question.

## 5. Results, scenario `baseline`

**Epoch 4** (current; ADR-0039 amendments: hirer RV ≥ posted rate, workers reject jobs posted
more than 25 % below their RV; run `P843c14cc71874a8`): 1,391 hirers, 132 workers, 11 mutual
edges, **8 matches** (6 Freelancer, 2 Upwork; unique stable matching, 0 blocking), mean rank hirer
/ job / worker 2.0 / 2.0 / 1.0, highest hirer rank 4, 1 match flagged `price_risk`, under the
true preferences 8 of 8 with agreement 1.00, all 8 pairs repeat from epoch 3, replay identical.
The 11 pairs of epoch 3 that could not be priced are gone and none replaces them: each worker's
candidates are only its top-5 picks by skill overlap (Phase 1).

Epoch 3 (2026-11-11): Upwork jobs added (ADR-0037), RV elicited and BATNA
fixed (ADR-0039). Epoch 2 is after [ADR-0035](../adr/0035-clients-without-reviews-are-not-grouped.md)
(clients without reviews no longer grouped); epoch 1 is the first run. Both proposing sides give
the same matching in every epoch.

| Measure | Epoch 3 (run `Pc129669826410c7`) | Epoch 2 | Epoch 1 |
|---|---|---|---|
| Seats | 1,391 hirers (169 Upwork jobs), 132 workers | 1,254 hirers, 132 workers | 871 hirers, 132 workers |
| Mutual edges | 23 | 21 | 21 |
| Matches | **19** (17 Freelancer, 2 Upwork; unique stable matching) | 17 | 19 |
| Blocking pairs / IR / reference agrees | 0 / 0 / yes | same | same |
| Mean rank hirer / job / worker | 3.00 / 2.84 / 1.05 | 3.06 / 2.88 / 1.06 | 5.9 / – / 1.05 |
| Highest hirer rank / job rank | 9 / 6 | 9 / 6 | 30 / – |
| `price_risk` flagged | **13 of 19** (all Freelancer; neither Upwork match) | – | – |
| Worker RV ≤ hirer RV (private check, evaluation only) | 7 of 19 (both Upwork matches) | 5 of 17 | – |
| Concentration (all epochs) | Gini 0.87; top 10 % of workers hold 76 % of matches; 85 % never matched | Gini 0.88, 78 % | Gini 0.87, 74 % |
| Unmatched reasons | hirers: 1,339 no mutual partner, 33 empty list, 3 capacity unfilled; workers: 110 empty list, 11 capacity unfilled, 4 outcompeted | hirers: 1,236 / 1 / 2; workers: 112 / 9 / 4 | |
| Under the true preferences | 18 true matches, 0 blocking, partner agreement 0.999 | 16, 0.999 | 19, 1.00 |
| Churn | 17 of 19 pairs repeat from epoch 2 | 6 of 17 from epoch 1 | |
| Replay (`verify`) | identical input hash, certificate, matches | same | same |

A job rank above 5 is possible: a job's list holds its 5 saved picks **plus** the workers who
picked the job, so an applicant can be 6th. A hirer rank above the job rank means the hirer has
several jobs and their lists are merged.

Workers get their first choice almost always: worker lists are short (the bottleneck found in
Phase 2), so which side proposes makes no difference here. Q7 now reports the matches that carry
a price-risk flag; priced, signed and delivered fill in with Phases 4–6. Most Freelancer matches
are flagged because those hirers' rates come from a cheaper market than the Upwork workers
(ADR-0037); a larger Upwork job export would change this.

## 6. Example queries

```sql
-- matches with each side's rank, latest matching run of an epoch
SELECT m.* FROM gigos.matches m JOIN gigos.pipeline_runs r USING (pipeline_run_id)
WHERE r.epoch_id = 'baseline:1' AND r.status = 'succeeded';
-- unmatched by reason
SELECT side, reason, COUNT(*) FROM gigos.unmatched WHERE pipeline_run_id = ? GROUP BY 1, 2;
-- churn between consecutive epochs of a scenario (Q8)
SELECT e.epoch_no, COUNT(p.match_id) AS repeated
FROM gigos.matches c JOIN gigos.pipeline_runs r ON r.pipeline_run_id = c.pipeline_run_id
JOIN gigos.epochs e ON e.epoch_id = r.epoch_id
JOIN gigos.epochs pe ON pe.scenario_id = e.scenario_id AND pe.epoch_no = e.epoch_no - 1
JOIN gigos.pipeline_runs pr ON pr.epoch_id = pe.epoch_id AND pr.params_sha = r.params_sha
LEFT JOIN gigos.matches p ON p.pipeline_run_id = pr.pipeline_run_id
     AND p.hirer_id = c.hirer_id AND p.worker_id = c.worker_id
GROUP BY e.epoch_no;
```

## 7. Changes to Phase 2 made for this phase (ADR-0034)

- `hirers`, `jobs`, `workers` and both pick tables gain `first_seen_epoch` and `last_seen_epoch`
  (profiles also `data_source`); rows are upserted, never deleted.
- The elicitation `run_id` includes a hash of the Phase 1 files read, so new data makes a new run;
  `MOCK_VERSION` 2.
- `seat_private.ref_values` (workers) and `hirer_job_private.ref_values` hold the outside option's
  feature values, so Q5 can rebuild the true BATNA.
- An existing database is migrated in place when a program connects (missing columns added); its
  old run stays, outside any epoch.

## 8. Scenario markets (ADR-0036)

A scenario file describes a small market by labels and, optionally, the answer worked out by hand.
Format: [`scenario.schema.json`](../schemas/phase3/scenario.schema.json), checked for every file in
`matching_service/scenarios/` by `test_docs_schemas.py`.

```json
{"scenario": "hand-case-01", "description": "...",
 "epochs": [{"note": "single epoch",
             "hirers":  {"H1": {"capacity": 1, "prefs": ["WA", "WB"]}, "...": {}},
             "workers": {"WA": {"capacity": 1, "prefs": ["H1", "H2", "H3"]}, "...": {}}}],
 "expect": [{"epoch": 1,
             "matching": {"hirers": [["H1", "WA"], ["H2", "WC"], ["H3", "WB"]], "workers": []},
             "unique_stable_matching": true,
             "unstable_examples": [{"pairs": [["H1", "WA"], ["H2", "WB"]], "blocking": [["H2", "WC"]]}]}]}
```

| What is written | Value for a scenario epoch |
|---|---|
| scenario / epoch | `scenarios` row with the description; epoch `<scenario>:<k>`, `data_source = robot` |
| Hirers | id `C-<label>`, random but seeded country, rating 4.0–5.0, 1–40 reviews, `fingerprint_reliable = true` |
| Jobs | one per unit of hirer capacity, id `J-<label>-<k>`, title and skills from a small catalogue, hourly EUR rate, synthetic logistics |
| Workers | id `W-<label>`, mock name ending in `(<label>)`, the skills of the jobs it picks plus one, `max_gigs` = capacity |
| Picks | job → worker and worker → job in the given order (`pref_rank`), so every pick has a skill overlap |
| Elicitation run | id `S` + hash of (scenario, epoch, content), `mock_version = scenario`, equal weights, ranked lists = the given preferences, signed |
| Matches | as for real data; `ranked_for_job_id`, `job_rank`, `job_pick_rank`, `price_risk` are NULL (no Phase 2 scores) |
| Truth evaluation (Q5) | skipped (no private truth) |

Mock ids always contain a dash; real ids never do (`C` / `W` / `J` + hex or a project number), so a
query can separate them with `LIKE 'C-%'`. Commands:
`python3 -m matching_service scenario-load FILE [--run]` (also writes the mock records as Phase 1
JSON under `rawdata/scenarios/<name>/epoch_<k>/`, not committed) and
`python3 -m matching_service check --epoch E --pairs H1:WA,H2:WB`.

## 9. Notes for reading the records

- `pipeline_runs.status` is `running`, `succeeded` or `failed` today. `queued` is reserved for an
  asynchronous API (a UI button that returns at once); no code writes it yet.
- The run made before epochs existed (Phase 2 run `fd082d4a274816ca`) is kept in the vector tables
  but belongs to no epoch, so matching never reads it.
- Epoch `baseline:1` (5,037-hirer grouping) is kept after ADR-0035 for comparison; `baseline:2` is
  the current data. Analytics across epochs therefore mix the two hirer rules: hirer ids of clients
  without reviews differ between them, so Q8 (churn) counts those pairs as new.

