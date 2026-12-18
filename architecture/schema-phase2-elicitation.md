# Phase 2 — mocked elicitation into MySQL: input and output formats

> Purpose of every table and column, in one list: [data dictionary](data-dictionary.md).
> Code: `elicitation_mock/`. Decision:
> [ADR-0033](../adr/0033-elicitation-results-in-mysql.md). Machine-readable:
> [`mysql_schema.sql`](../schemas/phase2/mysql_schema.sql) (generated from `elicitation_mock/db.py`),
> [`json_columns.schema.json`](../schemas/phase2/json_columns.schema.json) (every JSON column),
> [`elicitation_log.schema.json`](../schemas/phase2/elicitation_log.schema.json); all checked by
> `test_docs_schemas.py`. How to run it: `operations.md`.

> **Changed for Phase 3 (ADR-0034):** public profile tables are versioned (upserted, never
> deleted, with `first_seen_epoch`/`last_seen_epoch`), the elicitation `run_id` includes the
> processed data, and each run belongs to a scenario epoch (`--scenario`, `--data-source`,
> `--note`). See [`schema-phase3-matching.md`](schema-phase3-matching.md).

Phase 2 takes the Phase 1 output, simulates each person's elicitation and stores the results in
MySQL. **Only the interview answers are mocked** (a scripted persona answers 1–5 from hidden
importances θ). The interview, contract-preference block, Consultant AI scoring, hard filters,
BATNA, ranked list, vector validation and ADR-0028 signature are the existing enclave code
(`llm_elicitation_enclave_v3` via `gigos_market_runner`).

```
rawdata/processed/*.json ─▶ python3 -m elicitation_mock.hirers  ─┐      MySQL gigos            (public)
   (Phase 1 output)     └─▶ python3 -m elicitation_mock.workers ─┼────▶ MySQL gigos_private    (enclave)
                                                                  ├────▶ rawdata/processed/elicitation/elicitation_log.json
                                  python3 -m elicitation_mock.review ──▶ …/elicitation_review_YYYYMMDD.xlsx
```

## 1. Input

| From Phase 1 | Fields used |
|---|---|
| `settings.json` | `skill_model`, `scope_stage`, `timeline_stage`, `seed`, `ref_skill_overlap_hirer/_worker`, `ref_asking_rate`, `ref_posted_rate`, `source_*.sha256` |
| `jobs.json` | `job_id`, `hirer_id`, `project_id`, `title`, `required_skills`, `rate_type`, `currency`, `avg_price`, `posted_rate_eur`, `market_eligibility`, `platform`, `rate_imputed`, `rate_source`, `project_type`, `workload` |
| `hirers.json` | all fields |
| `workers.json` | `worker_id`, `name`, `country`, `locality`, `title`, `skills`, `hourly_rate`, `currency`, `asking_rate_eur`, `within_rate_band`, `job_success`, `total_jobs`, `total_hours` |
| `job_worker_preferences.json`, `worker_job_preferences.json` | all fields |

### Selection rules (what enters the database)

| Set | Rule | Rows (2026-11-11) |
|---|---|---|
| Workers | all | 132 |
| Worker → job picks | picks whose job eligibility is `ok` or `rate outside…` | 103 (95 before ADR-0037) |
| Jobs | `market_eligibility = ok`, plus the jobs those picks point to | 1,472 (1,460 + 12; 169 Upwork) |
| Hirers | the hirers of those jobs | 1,391 (1,254 before ADR-0037, 871 before ADR-0035) |
| Job → worker picks | picks of those jobs | 7,030 |

### What is mocked (seeded by `(seed, purpose, entity id)`)

| Mocked | Hirer / job | Worker |
|---|---|---|
| Public logistics (flag `logistics_synthetic`) | hours/week 5–30 (Upwork: within the posting's workload band); deadline 7–21 d (= contract due date); 0–4 included revisions; unpaid test 25 %; review 1–2 d capped to fit; deliverables: one named after the job, or for Upwork by project type (one-time 1, ongoing 2, complex 3 staged deliveries) (ADR-0039) | lead time 2–10 d; max gigs 1–2 |
| Hidden truth (`synthetic_truth`, evaluation only) | θ skill/speed/cost ~ U(0.05, 0.95); contract θ (time = speed); per job: max rate = posted × U(1.0, 1.3) (at least the posted rate; U(0.9, 1.3) before mock version 4), latest day = deadline + 0–7, price-for-terms | θ skill/workload/pay; min rate = ask × U(0.75, 1); capacity {15,20,25,30,40} h; max revisions 0–4; unpaid test 30 %; turnaround 1–3 d; price-for-terms; delivery risk U(0.2, 1.8) |
| Answers | rating = round(1 + 4θ + N(0, 0.5)) clipped to 1–5 | same |
| Setup answers (ADR-0039) | per job: RV answer = hidden max rate × (1 + N(0, 0.05)), €0.50 steps; with probability 0.03 a daily amount (× 8) first, asked again; an answer below the job's posted rate is asked again and answered with the hidden value rounded up (amendment A); price-for-terms steps as hidden, lowered to half the RV if the enclave re-asks | RV answer = hidden min rate × (1 + N(0, 0.05)), same rules |

### Processing rules

- **Hirer** (one interview per hirer): each job's candidates = the workers the job picked + the
  workers who picked the job; each is scored against that job's context and BATNA. The ranked
  list holds each acceptable worker once, at its best job, by utility. Capacity = the hirer's jobs.
- **Worker** (one interview per worker): candidates = its picks, under its private scope,
  timeline and capacity limits. The ranked list holds **hirers**, each at its best acceptable job.
  Capacity = max gigs. Workers without picks still get a vector (empty list).
- **Setup block** (ADR-0039): after the interview the enclave asks the RV (`RV_QUESTIONS`: worker
  "Minimum acceptable hourly rate, €/h", hirer per job "Highest hourly rate you can pay for this
  job, €/h"), checks it (`validate_rv`: positive, within 5× of the public rate, else asked again at
  most twice), then asks the two price-for-terms questions (`elicit_price_terms`). The **answers**
  are the RV and steps used for scoring, `price_risk` and the later phases; the hidden values stay
  in `synthetic_truth`, and `rv_error` = answer − hidden.
- **Worker price check** (ADR-0039 amendment B, amends ADR-0004): a worker rejects a job whose
  posted rate is more than 25 % below its elicited RV (`MockConfig.worker_rate_tolerance`).
- **BATNA** (ADR-0039): the utility of a hard-coded reference counterpart (settings.json values and
  medians) moved inside the seat's own limits (a worker's reference job asks no more hours than
  the worker has, and from mock version 4 pays at least 75 % of the worker's RV; a hirer's
  reference worker delivers by the job's deadline), so it is never 0.
  `batna_rate` is that reference's rate in €/h.
- **Runs**: `run_id` = hash of the settings and mock parameters. A rerun replaces that run's rows;
  public tables are reloaded from Phase 1 each time.

## 2. Output: two MySQL schemas

`gigos` holds what may leave a person's device (profiles, picks, vectors); `gigos_private` holds
what an enclave keeps (limits, BATNA, transcript, scores). Types below are the MySQL types; the
SQLite test database uses TEXT/INTEGER/REAL with the same columns. Row counts are from run
`fd082d4a274816ca` (2026-11-10).

| Schema | Table | Key | Rows |
|---|---|---|---|
| gigos | elicitation_runs | run_id | 1 |
| gigos | hirers | hirer_id | 1,391 |
| gigos | workers | worker_id | 132 |
| gigos | jobs | job_id → hirers | 1,472 |
| gigos | job_worker_preferences | (job_id, worker_id) → jobs, workers | 7,030 |
| gigos | worker_job_preferences | (worker_id, job_id) → jobs, workers | 103 |
| gigos | hirer_vectors | (run_id, hirer_id) | 1,391 |
| gigos | worker_vectors | (run_id, worker_id) | 132 |
| gigos_private | seat_private | (run_id, seat_id) | 1,523 |
| gigos_private | hirer_job_private | (run_id, job_id) | 1,472 |
| gigos_private | candidate_scores | (run_id, seat_id, counterpart_id, job_id) | 7,153 |
| gigos_private | elicitation_dialogue | (run_id, seat_id, block, turn) | 20,369 (4,861 setup) |
| gigos_private | llm_calls | (run_id, seat_id, seq) | 0 (scripted runs; ADR-0065) |

### `gigos.elicitation_runs`

| Column | Type | Meaning |
|---|---|---|
| `run_id` | VARCHAR(40) PK | Hash of settings + mock parameters + the processed data read (ADR-0034) |
| `seed` | INT | Seed used |
| `noise` | DOUBLE | s.d. of the scripted answers |
| `max_turns` | INT | Interview turn budget |
| `sd_threshold` | DOUBLE | Interview stops when every belief s.d. is below it |
| `mock_version` | VARCHAR | Version of the mock rules |
| `settings_json` | JSON | The Phase 1 `settings.json` |
| `sources_json` | JSON | `{processed_dir, jobs_sha256, workers_sha256, processed_sha256}` (the last: hash of the Phase 1 files read, part of the run id) |
| `hirers_completed_at`, `workers_completed_at` | VARCHAR (ISO time, UTC) | When each program finished |
| `hirer_vectors`, `worker_vectors` | INT | Vectors written |
| `returning_round` | JSON \| NULL | A returning round ([ADR-0059](../adr/0059-reliability-in-the-hirers-scoring-returning-rounds.md), MAPE-K Execute): digest of the reliability factors and carried refined RVs, κ, market rate, newcomer factor, counts; NULL for a first round |

### `gigos.hirers`

| Column | Type | Meaning |
|---|---|---|
| `hirer_id` | VARCHAR(40) PK | From Phase 1 |
| `client_country`, `client_state` | VARCHAR \| NULL | |
| `client_average_rating` | DOUBLE \| NULL | |
| `client_review_count` | INT \| NULL | |
| `fingerprint_reliable` | TINYINT(1) | Client has reviews |
| `job_count` | INT | Jobs of this hirer **in the database** (its capacity) |
| `first_seen_epoch`, `last_seen_epoch` | VARCHAR(40) \| NULL | Epoch in which the row first and last appeared (ADR-0034) |
| `data_source` | VARCHAR \| NULL | `import`, `ui`, `robot` |
| `platform` | VARCHAR \| NULL | `freelancer` / `upwork` (ADR-0037) |

### `gigos.workers`

| Column | Type | Meaning |
|---|---|---|
| `worker_id` | VARCHAR(40) PK | From Phase 1 |
| `name`, `country`, `locality`, `title` | VARCHAR | |
| `skills` | JSON array of strings | Normalised skills |
| `hourly_rate`, `currency` | DOUBLE, VARCHAR | As listed (USD) |
| `asking_rate_eur` | DOUBLE | EUR/h |
| `within_rate_band` | TINYINT(1) | |
| `job_success`, `total_jobs`, `total_hours` | DOUBLE, INT, DOUBLE | Reputation |
| `lead_time_days` | INT | **Mocked**: days to first delivery |
| `max_gigs` | INT | **Mocked**: concurrent gigs (its capacity) |
| `logistics_synthetic` | TINYINT(1) | 1 = the two fields above are mocked |
| `first_seen_epoch`, `last_seen_epoch` | VARCHAR(40) \| NULL | Epoch in which the row first and last appeared (ADR-0034) |
| `data_source` | VARCHAR \| NULL | `import`, `ui`, `robot` |
| `field_sources` | JSON \| NULL | ADR-0047: `lead_time_days`, `max_gigs` → `mocked` |

### `gigos.jobs`

| Column | Type | Meaning |
|---|---|---|
| `job_id` | VARCHAR(40) PK | From Phase 1 |
| `hirer_id` | VARCHAR(40) FK → hirers | |
| `project_id`, `title` | VARCHAR, MEDIUMTEXT | |
| `required_skills` | JSON array of strings | |
| `rate_type`, `currency`, `avg_price` | VARCHAR, VARCHAR, DOUBLE | As posted |
| `posted_rate_eur` | DOUBLE | EUR/h |
| `market_eligibility` | VARCHAR | `ok` or `rate outside…` |
| `hours_per_week` | INT | **Mocked** |
| `deadline_days`, `due_days` | INT | **Mocked**; equal (deadline = contract due date) |
| `review_days` | INT | **Mocked**: days to review each delivery |
| `revisions_included` | INT | **Mocked**: scope |
| `unpaid_test` | TINYINT(1) | **Mocked**: scope |
| `deliverables` | JSON `[{name, accept}]` | **Mocked**: one deliverable named after the job; Upwork: 1–3 staged deliverables by project type |
| `logistics_synthetic` | TINYINT(1) | 1 = the mocked fields above |
| `first_seen_epoch`, `last_seen_epoch` | VARCHAR(40) \| NULL | Epoch in which the row first and last appeared (ADR-0034) |
| `data_source` | VARCHAR \| NULL | `import`, `ui`, `robot` |
| `platform`, `rate_imputed`, `rate_source` | VARCHAR, TINYINT(1), VARCHAR \| NULL | From Phase 1 (ADR-0037): source platform; whether `posted_rate_eur` was imputed and how |
| `project_type`, `workload` | VARCHAR \| NULL | Upwork fields that shape the mocked deliverables and hours |
| `duration` | VARCHAR \| NULL | Upwork duration band (Apify export): bounds the deadline (ADR-0047) |
| `field_sources` | JSON \| NULL | ADR-0047: per logistics field, `mocked` or the real field it came from (`upwork workload band`, `upwork duration band`, `upwork project type`) |

### `gigos.job_worker_preferences`

| Column | Type | Meaning |
|---|---|---|
| `job_id` | VARCHAR(40) FK → jobs | Owner of the list |
| `worker_id` | VARCHAR(40) FK → workers | Pick |
| `pref_rank` | INT | 1 = best (`rank` is reserved in MySQL 8) |
| `skill_overlap` | DOUBLE (0, 1] | |
| `matched_skills` | JSON array of strings | |
| `first_seen_epoch`, `last_seen_epoch` | VARCHAR(40) \| NULL | Epoch in which the row first and last appeared (ADR-0034) |

### `gigos.worker_job_preferences`

| Column | Type | Meaning |
|---|---|---|
| `worker_id` | VARCHAR(40) FK → workers | Owner of the list |
| `job_id` | VARCHAR(40) FK → jobs | Pick |
| `pref_rank` | INT | 1 = best |
| `skill_overlap` | DOUBLE (0, 1] | |
| `matched_skills` | JSON array of strings | |
| `job_eligibility` | VARCHAR | The picked job's eligibility (`ok` or `rate outside…`) |
| `first_seen_epoch`, `last_seen_epoch` | VARCHAR(40) \| NULL | Epoch in which the row first and last appeared (ADR-0034) |

### `gigos.hirer_vectors`

The public preference vector of each hirer: its weights, its profile and its overall order of workers. Since ADR-0066 matching reads the per-job lists (`job_vectors`, below), not this list.

| Column | Type | Meaning |
|---|---|---|
| `run_id` | VARCHAR(40) PK | |
| `hirer_id` | VARCHAR(40) PK | |
| `user_type` | VARCHAR | `HIRER` |
| `w_skill_match`, `w_speed`, `w_cost` | DOUBLE | Elicited weights (sum to 1), one column each for queries |
| `weights` | JSON `{skill_match, speed, cost}` | Same, as the vector carries them |
| `ranked_acceptable` | JSON array of `W…` | The hirer's overall order of acceptable workers (each at its best job), best first; a profile view, not a matching seat (ADR-0066) |
| `n_acceptable` | INT | Length of the list |
| `capacity_limit` | INT | The hirer's number of jobs |
| `profile` | JSON `{jobs: [{job_id, required_skills, scope, timeline}]}` | Public profile; each job's scope/timeline validated by the enclave |
| `signer`, `digest`, `signature` | VARCHAR | ADR-0028 signature of the vector by the seat key, bound to `run_id` |

### `gigos.job_vectors` (ADR-0066)

The matching seat of each job: what the Matching Engine reads on the hiring side. One row per job of the run, signed by its hirer.

| Column | Type | Meaning |
|---|---|---|
| `run_id`, `job_id` | VARCHAR(40) PK | |
| `hirer_id` | VARCHAR(40) | The hirer that posted the job and signed its list |
| `user_type` | VARCHAR | `HIRER` |
| `weights` | JSON `{skill_match, speed, cost}` | The hirer's elicited weights, as signed |
| `ranked_acceptable` | JSON array of `W…` | Workers the hirer accepted **for this job**, best first by its utility for this job; a worker accepted for two jobs is on both lists |
| `n_acceptable` | INT | Length of the list |
| `capacity_limit` | INT | 1: one job, one worker (a head count is future work) |
| `profile` | JSON `{hirer_id, job_id, required_skills, scope, timeline}` | The job's public entry |
| `signer`, `digest`, `signature` | VARCHAR | Signature by the **hirer's** seat key, bound to `run_id`; the vector's `user_id` is the job |

### `gigos.worker_vectors`

| Column | Type | Meaning |
|---|---|---|
| `run_id`, `worker_id` | VARCHAR(40) PK | |
| `user_type` | VARCHAR | `WORKER` |
| `w_skill_match`, `w_workload`, `w_pay` | DOUBLE | Elicited weights |
| `weights` | JSON `{skill_match, workload, pay}` | |
| `ranked_acceptable` | JSON array of `J…` | Acceptable **jobs**, best first (ADR-0066; hirer ids `C…` in runs before it) |
| `n_acceptable` | INT | |
| `capacity_limit` | INT | Max gigs |
| `profile` | JSON `{skills}` | Public profile |
| `signer`, `digest`, `signature` | VARCHAR | Signature |

### `gigos_private.seat_private`

One row per seat: what that person's enclave keeps.

| Column | Type | Meaning |
|---|---|---|
| `run_id`, `seat_id` | VARCHAR(40) PK | `seat_id` = hirer or worker id |
| `seat_role` | VARCHAR | `hirer` / `worker` |
| `reservation_value` | DOUBLE \| NULL | Worker: the **elicited** min rate (EUR/h, ADR-0039). Hirer: NULL (a hirer can have several jobs; per job in `hirer_job_private`) |
| `batna` | DOUBLE \| NULL | Worker: utility of the outside option. Hirer: the lowest of its jobs' BATNAs |
| `constraints_json` | JSON | Hirer `{jobs: [ids]}`; worker `{skills, min_rate, capacity_hours, max_revisions, accepts_unpaid_test, lead_days, turnaround_days}` |
| `belief_params` | JSON `{aspect: [a, b]}` | Final Beta belief per aspect |
| `private_inputs` | JSON | What the enclave uses: hirer `{jobs: {id: {max_rate, latest_days, price_terms}}}`; worker `{min_rate, capacity_hours, max_revisions, accepts_unpaid_test, turnaround_days, price_terms}`. RVs and steps are the setup **answers** |
| `struct_importance` | JSON `{time, revisions, milestones}` | Contract preferences (for the Option Generator) |
| `synthetic_truth` | JSON | Hidden θ, the hidden limits the persona answers from (hirer `jobs`, worker `private`) and the worker's delivery risk — **evaluation only**, would not exist with real people |
| `turns` | INT | Interview questions asked |
| `stop_reason` | VARCHAR | `converged…` or `turn budget reached…` |
| `elicitation_source` | VARCHAR | `synthetic-scripted` |
| `ref_values` | JSON \| NULL | Worker: the outside option's feature values `{skill_match, workload, pay}` (for the truth evaluation, Q5); hirer: NULL (per job) |
| `rv_truth`, `rv_error` | DOUBLE \| NULL | Worker: the hidden min rate and answer − hidden (ADR-0039); NULL for hirers and runs before mock version 3 |
| `rv_reasks` | INT \| NULL | Worker: times the RV question was asked again |
| `batna_rate` | DOUBLE \| NULL | Worker: the BATNA in €/h, the reference job's posted rate |

### `gigos_private.hirer_job_private`

| Column | Type | Meaning |
|---|---|---|
| `run_id` | VARCHAR(40) PK | |
| `hirer_id` | VARCHAR(40) | |
| `job_id` | VARCHAR(40) PK | |
| `max_rate` | DOUBLE | The job's reservation value, EUR/h (same as `reservation_value`; kept for compatibility) |
| `latest_days` | INT | Latest acceptable delivery (private) |
| `price_terms` | JSON `{ceiling_per_week_earlier, ceiling_per_revision}` | Price-for-terms (ADR-0015) |
| `batna` | DOUBLE | The job's BATNA |
| `constraints_json` | JSON `{required_skills, deadline_days, max_rate}` | Scoring context |
| `ref_values` | JSON `{skill_match, speed, cost}` \| NULL | The outside option's feature values for this job (Q5) |
| `reservation_value` | DOUBLE \| NULL | The job's **elicited** RV: the highest €/h the hirer can pay (ADR-0038, ADR-0039) |
| `rv_truth`, `rv_error`, `rv_reasks` | DOUBLE, DOUBLE, INT \| NULL | Hidden max rate, answer − hidden, re-asks |
| `batna_rate` | DOUBLE \| NULL | The job's BATNA in €/h: the reference worker's asking rate |

### `gigos_private.candidate_scores`

Every candidate scored, accepted or not (the Private_Scoring of earlier phases).

| Column | Type | Meaning |
|---|---|---|
| `run_id`, `seat_id` | VARCHAR(40) PK | Who scored |
| `seat_role` | VARCHAR | `hirer` / `worker` |
| `counterpart_id` | VARCHAR(40) PK | Worker (for a hirer) or hirer (for a worker) |
| `job_id` | VARCHAR(40) PK | The job the score is about |
| `feature_values` | JSON \| NULL | Hirer `{skill_match, speed, cost}`, worker `{skill_match, workload, pay}`; NULL when a hard filter rejected |
| `utility` | DOUBLE \| NULL | Σ weight × value |
| `batna` | DOUBLE | Threshold used |
| `decision` | VARCHAR | `accept` / `reject` |
| `reason` | VARCHAR | `≥ BATNA`, `below BATNA`, `no skill overlap`, `scope: …`, `timeline: …`, `overcapacity (U = …)`, `lead time … misses deadline`, `posted rate €x/h is more than 25% below your minimum €y/h` (worker, ADR-0039 amendment B) |
| `price_risk` | TINYINT(1) | Posted/asking rate already conflicts with the RV (a warning only) |
| `pref_rank` | INT \| NULL | Position in the seat's ranked list (NULL = not the entry ranked) |

### `gigos_private.elicitation_dialogue`

| Column | Type | Meaning |
|---|---|---|
| `run_id`, `seat_id` | VARCHAR(40) PK | |
| `block` | VARCHAR PK | `interview`, `contract`, or `setup` (RV and price-for-terms, ADR-0039) |
| `turn` | INT PK | Question number |
| `aspect` | VARCHAR | Aspect asked about; setup: `reservation_value` or a price-for-terms key, with `:<job_id>` for a hirer's job |
| `question` | MEDIUMTEXT | Wording |
| `answer_text` | MEDIUMTEXT | Answer as given |
| `rating` | INT \| NULL | Parsed 1–5 |
| `answer_source` | VARCHAR | `scripted`, `scripted-reask`, `parsed:llm:<model>` (ADR-0065: the LLM persona's answer read by the LLM parser), or the replayed source |
| `ratings` | JSON \| NULL | ADR-0065: every rating the parser read, `[[aspect, 1-5], …]` (a free-text answer can rate several aspects) |
| `parse_attempts` | INT \| NULL | ADR-0065: attempts of the parser's repair loop |
| `parse_failed` | TINYINT(1) \| NULL | ADR-0065: no valid reading after the attempts (the answer is skipped) |

### `gigos_private.llm_calls`

ADR-0065: one row per language-model call of a seat's interview. No text is stored here (the answer is in `elicitation_dialogue`).

| Column | Type | Meaning |
|---|---|---|
| `run_id`, `seat_id`, `seq` | PK | The run, the seat and the order of the call |
| `component` | VARCHAR | `persona` or `parser` |
| `model` | VARCHAR | Model as served |
| `prompt_sha256`, `reply_sha256` | VARCHAR | Hashes of what was sent and received |
| `prompt_tokens`, `completion_tokens` | INT \| NULL | As the server reports them |
| `latency_ms` | INT | Time of the call |
| `at` | VARCHAR | UTC time |

## 3. Other outputs

| File | Format |
|---|---|
| `rawdata/processed/elicitation/elicitation_log.json` | `{seat_id: "synthetic-scripted" \| "synthetic-llm" \| "human"}` ([schema](../schemas/phase2/elicitation_log.schema.json)); a `human` seat is never overwritten |
| `rawdata/processed/elicitation/elicitation_review_YYYYMMDD.xlsx` | Summary + one sheet per table of the latest run, for checking by hand |
| `rawdata/processed/elicitation/db/` | SQLite fallback when `GIGOS_DB_URL` is not set (tests, offline use) |

## 4. Relation to the file-based pipeline

The market runner's per-seat files map onto the tables: `vectors/<ID>.json` → `*_vectors`
(`profile`, `weights`, `ranked_acceptable`, `capacity_limit`) with `vectors/<ID>.sig` →
`signer/digest/signature`; `private/<ID>.UNENCRYPTED.json` → `seat_private`, `hirer_job_private`
(per-job limits), `candidate_scores` and `elicitation_dialogue`; `elicitation_log.json` is
unchanged. The file pipeline (`gigos_market_runner.py`) still works on its own markets.

## Appendix — MySQL DDL

Generated from `elicitation_mock/db.py`; also in
[`docs/schemas/phase2/mysql_schema.sql`](../schemas/phase2/mysql_schema.sql).

```sql
-- GIG-OS elicitation database (MySQL 8). Generated from elicitation_mock/db.py
-- (python3 -c 'from elicitation_mock.db import mysql_schema_sql as m; print(m())').
-- Do not edit by hand: test_docs_schemas.py checks it matches the code.

CREATE DATABASE IF NOT EXISTS gigos CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS gigos_private CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS gigos.elicitation_runs (
  run_id VARCHAR(40) NOT NULL,
  seed INT NOT NULL,
  noise DOUBLE NOT NULL,
  max_turns INT NOT NULL,
  sd_threshold DOUBLE NOT NULL,
  mock_version VARCHAR(255) NOT NULL,
  settings_json JSON NOT NULL,
  sources_json JSON NOT NULL,
  hirers_completed_at VARCHAR(255),
  workers_completed_at VARCHAR(255),
  hirer_vectors INT,
  worker_vectors INT,
  PRIMARY KEY (run_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS gigos.hirers (
  hirer_id VARCHAR(40) NOT NULL,
  client_country VARCHAR(255),
  client_state VARCHAR(255),
  client_average_rating DOUBLE,
  client_review_count INT,
  fingerprint_reliable TINYINT(1) NOT NULL,
  job_count INT NOT NULL,
  PRIMARY KEY (hirer_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS gigos.workers (
  worker_id VARCHAR(40) NOT NULL,
  name VARCHAR(255) NOT NULL,
  country VARCHAR(255),
  locality VARCHAR(255),
  title VARCHAR(255),
  skills JSON NOT NULL,
  hourly_rate DOUBLE,
  currency VARCHAR(255) NOT NULL,
  asking_rate_eur DOUBLE,
  within_rate_band TINYINT(1) NOT NULL,
  job_success DOUBLE,
  total_jobs INT,
  total_hours DOUBLE,
  lead_time_days INT NOT NULL,
  max_gigs INT NOT NULL,
  logistics_synthetic TINYINT(1) NOT NULL,
  PRIMARY KEY (worker_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS gigos.jobs (
  job_id VARCHAR(40) NOT NULL,
  hirer_id VARCHAR(40) NOT NULL,
  project_id VARCHAR(255) NOT NULL,
  title MEDIUMTEXT,
  required_skills JSON NOT NULL,
  rate_type VARCHAR(255),
  currency VARCHAR(255),
  avg_price DOUBLE,
  posted_rate_eur DOUBLE,
  market_eligibility VARCHAR(255) NOT NULL,
  hours_per_week INT NOT NULL,
  deadline_days INT NOT NULL,
  due_days INT NOT NULL,
  review_days INT NOT NULL,
  revisions_included INT NOT NULL,
  unpaid_test TINYINT(1) NOT NULL,
  deliverables JSON NOT NULL,
  logistics_synthetic TINYINT(1) NOT NULL,
  PRIMARY KEY (job_id),
  FOREIGN KEY (hirer_id) REFERENCES gigos.hirers(hirer_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS gigos.job_worker_preferences (
  job_id VARCHAR(40) NOT NULL,
  worker_id VARCHAR(40) NOT NULL,
  pref_rank INT NOT NULL,
  skill_overlap DOUBLE NOT NULL,
  matched_skills JSON NOT NULL,
  PRIMARY KEY (job_id, worker_id),
  FOREIGN KEY (job_id) REFERENCES gigos.jobs(job_id),
  FOREIGN KEY (worker_id) REFERENCES gigos.workers(worker_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS gigos.worker_job_preferences (
  worker_id VARCHAR(40) NOT NULL,
  job_id VARCHAR(40) NOT NULL,
  pref_rank INT NOT NULL,
  skill_overlap DOUBLE NOT NULL,
  matched_skills JSON NOT NULL,
  job_eligibility VARCHAR(255) NOT NULL,
  PRIMARY KEY (worker_id, job_id),
  FOREIGN KEY (job_id) REFERENCES gigos.jobs(job_id),
  FOREIGN KEY (worker_id) REFERENCES gigos.workers(worker_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS gigos.hirer_vectors (
  run_id VARCHAR(40) NOT NULL,
  hirer_id VARCHAR(40) NOT NULL,
  user_type VARCHAR(255) NOT NULL,
  w_skill_match DOUBLE NOT NULL,
  w_speed DOUBLE NOT NULL,
  w_cost DOUBLE NOT NULL,
  weights JSON NOT NULL,
  ranked_acceptable JSON NOT NULL,
  n_acceptable INT NOT NULL,
  capacity_limit INT NOT NULL,
  profile JSON NOT NULL,
  signer VARCHAR(255) NOT NULL,
  digest VARCHAR(255) NOT NULL,
  signature VARCHAR(255) NOT NULL,
  PRIMARY KEY (run_id, hirer_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS gigos.worker_vectors (
  run_id VARCHAR(40) NOT NULL,
  worker_id VARCHAR(40) NOT NULL,
  user_type VARCHAR(255) NOT NULL,
  w_skill_match DOUBLE NOT NULL,
  w_workload DOUBLE NOT NULL,
  w_pay DOUBLE NOT NULL,
  weights JSON NOT NULL,
  ranked_acceptable JSON NOT NULL,
  n_acceptable INT NOT NULL,
  capacity_limit INT NOT NULL,
  profile JSON NOT NULL,
  signer VARCHAR(255) NOT NULL,
  digest VARCHAR(255) NOT NULL,
  signature VARCHAR(255) NOT NULL,
  PRIMARY KEY (run_id, worker_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS gigos_private.seat_private (
  run_id VARCHAR(40) NOT NULL,
  seat_id VARCHAR(40) NOT NULL,
  seat_role VARCHAR(255) NOT NULL,
  reservation_value DOUBLE,
  batna DOUBLE,
  constraints_json JSON NOT NULL,
  belief_params JSON NOT NULL,
  private_inputs JSON NOT NULL,
  struct_importance JSON NOT NULL,
  synthetic_truth JSON NOT NULL,
  turns INT NOT NULL,
  stop_reason VARCHAR(255) NOT NULL,
  elicitation_source VARCHAR(255) NOT NULL,
  PRIMARY KEY (run_id, seat_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS gigos_private.hirer_job_private (
  run_id VARCHAR(40) NOT NULL,
  hirer_id VARCHAR(40) NOT NULL,
  job_id VARCHAR(40) NOT NULL,
  max_rate DOUBLE NOT NULL,
  latest_days INT NOT NULL,
  price_terms JSON NOT NULL,
  batna DOUBLE NOT NULL,
  constraints_json JSON NOT NULL,
  PRIMARY KEY (run_id, job_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS gigos_private.candidate_scores (
  run_id VARCHAR(40) NOT NULL,
  seat_id VARCHAR(40) NOT NULL,
  seat_role VARCHAR(255) NOT NULL,
  counterpart_id VARCHAR(40) NOT NULL,
  job_id VARCHAR(40) NOT NULL,
  feature_values JSON,
  utility DOUBLE,
  batna DOUBLE NOT NULL,
  decision VARCHAR(255) NOT NULL,
  reason VARCHAR(255) NOT NULL,
  price_risk TINYINT(1) NOT NULL,
  pref_rank INT,
  PRIMARY KEY (run_id, seat_id, counterpart_id, job_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS gigos_private.elicitation_dialogue (
  run_id VARCHAR(40) NOT NULL,
  seat_id VARCHAR(40) NOT NULL,
  block VARCHAR(255) NOT NULL,
  turn INT NOT NULL,
  aspect VARCHAR(255) NOT NULL,
  question MEDIUMTEXT NOT NULL,
  answer_text MEDIUMTEXT,
  rating INT,
  answer_source VARCHAR(255) NOT NULL,
  ratings JSON,
  parse_attempts INT,
  parse_failed TINYINT(1),
  PRIMARY KEY (run_id, seat_id, block, turn)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS gigos_private.llm_calls (
  run_id VARCHAR(40) NOT NULL,
  seat_id VARCHAR(40) NOT NULL,
  seq INT NOT NULL,
  component VARCHAR(255) NOT NULL,
  model VARCHAR(255) NOT NULL,
  prompt_sha256 VARCHAR(255) NOT NULL,
  reply_sha256 VARCHAR(255) NOT NULL,
  prompt_tokens INT,
  completion_tokens INT,
  latency_ms INT NOT NULL,
  at VARCHAR(255) NOT NULL,
  PRIMARY KEY (run_id, seat_id, seq)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
```
