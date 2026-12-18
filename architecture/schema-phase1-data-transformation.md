# Phase 1 — input data transformation: input and output formats

> Code: `input_data_transformation/`. Decision:
> [ADR-0032](../adr/0032-real-world-data-through-a-separate-transformation-stage.md); Upwork jobs:
> [ADR-0037](../adr/0037-upwork-jobs-as-a-second-job-source.md).
> Machine-readable schemas: [`docs/schemas/phase1/`](../schemas/phase1/) (JSON Schema draft-07),
> checked against real outputs by `test_docs_schemas.py`. How to run it:
> `operations.md`.

Phase 1 only **cleans and reshapes** raw marketplace exports into JSON files. It does not elicit,
match, price or sample a market; those steps read its output.

```
rawdata/freelancer(worker)/upwork_data_scientists.xls ─┐
rawdata/hirerwithjobpost/freelancer_job_postings.csv ──┤
rawdata/upworkjobs/*.csv | *.json (Upwork jobs) ───────┼─▶ input_data_transformation ─▶ rawdata/processed/
                                                       │      (clean, normalise, EUR,      hirers.json, jobs.json, workers.json,
                                                       │       hirers, duplicates,         job_worker_preferences.json,
                                                       │       eligibility, picks,         worker_job_preferences.json,
                                                       │       validate)                   settings.json, validation_report.json,
                                                       └────────────────────────────────── transformation_review_YYYYMMDD.xlsx
```

## 1. Input contract

Both files are CSV; the worker file has an `.xls` name but is CSV text. Quoted fields may contain
line breaks, so **records ≠ physical lines** (workers: 132 records in 227 lines). A missing column
or a ragged row stops the run with an input error (exit code 2).

### 1.1 Jobs — Freelancer.com postings (9,193 records)

| Column | Type in the file | Example | Meaning |
|---|---|---|---|
| `projectId` | digits | `37426471` | Unique posting id (becomes `job_id = J<projectId>`) |
| `job_title` | text | `Data Entry  -- 2` | Title; may carry a repost counter |
| `job_description` | text | `please bid only if…` | Free-text description |
| `tags` | Python list literal | `['excel', 'python']` | 1–46 skill tags (mostly 5) |
| `client_state`, `client_country` | text, may be empty | `Heilbronn`, `Germany` | Client location |
| `client_average_rating` | number 0–5 | `5.0` | Client rating |
| `client_review_count` | integer | `17` | Reviews of the client |
| `min_price`, `max_price`, `avg_price` | number | `8.0`, `30.0`, `19.0` | Budget range in `currency`; avg = (min + max)/2 in every record |
| `currency` | ISO code | `EUR` | One of USD, INR, AUD, EUR, GBP, CAD, SGD, NZD, HKD |
| `rate_type` | `fixed` / `hourly` | `fixed` | Fixed budget or hourly rate |

### 1.2 Jobs — Upwork postings (`rawdata/upworkjobs/`, every `*.csv` / `*.json`; ADR-0037)

Optional: without the folder (`--upwork-jobs-dir none`) the output is Freelancer-only. The format
of each file is detected from its columns; any other file is an input error.

| Format | File | Records | Columns used | Missing |
|---|---|---|---|---|
| `upwork2022` | `upwork_jobs_2022_01.csv` (scraped Jan 2022) | 298 (+1 repeated header row, dropped) | `uniq_id`, `url`, `title`, `posted_at`, `description`, `skills` (comma list), `client_location`, `total_jobs_posted_by_client` (`"41 jobs posted"`), `fixed_price` (`$1,200`), `experience`, `project_type` | No hourly rate; `hrs_per_week`, `project_duration`, `total_spent_by_client` empty in every row |
| `apify` | an export of [Upwork Jobs History](https://apify.com/hyperbach/upwork-jobs-history) (JSON list, or CSV with `skills/0`, `skills/1`, …) | — (planned) | `id`, `url`, `postedAt`, `title`, `description`, `category`, `subcategory`, `skills`, `jobType`, `experienceLevel`, `duration`, `workload`, `fixedPrice`, `hourlyMin`, `hourlyMax`, `clientCountry`, `clientJobsPostedAtPosting`, `clientRatingAtPosting`, `clientReviewsAtPosting`, `clientTotalSpentAtPosting`, `clientHiresAtPosting`, `clientAvgHourlyRatePaidAtPosting`, `clientMemberSince` | — |

Upwork prices are USD.

### 1.3 Workers — Upwork data-science freelancers (132 records)

| Column | Type in the file | Example | Meaning |
|---|---|---|---|
| `name` | text | `Jane D.` (made up) | Display name |
| `country`, `locality` | text, country may be empty | `Finland`, `Espoo` | Location |
| `title` | text | `Data Scientist \| ML Engineer` | Profile headline |
| `description` | text with line breaks | | Profile text |
| `skills` | pipe-separated | `Python\|Machine Learning\|SQL` | 8–24 skills |
| `hourlyRate` | number, **USD** | `30.0` | Asking rate |
| `jobSuccess` | percent text, may be empty | `95%` | Upwork job-success score |
| `totalJobs` | integer | `40` | Jobs done |
| `totalHours` | number, may be empty | `300.0` | Hours worked |

## 2. Cleaning rules

| Rule | Detail |
|---|---|
| Text | HTML entities unescaped; runs of spaces collapsed; lines trimmed; empty → `null` |
| Titles | Freelancer.com's repost counter `-- N` removed (flag `repost_suffix_removed`; raw title kept in `title_raw`) |
| Skills | Lower-case; parentheticals and punctuation dropped; aliases mapped (`cleaning.SKILL_ALIASES`, e.g. `machine learning (ml)` → `machine learning`, `microsoft excel` → `excel`, `ibm spss` → `spss`); duplicates removed, order kept |
| Skill overlap | Share of the **job's** required skills the worker lists, after normalisation: `|required ∩ offered| / |required|`. This equals the pipeline's `exact` skill model on these names |
| Money | Every price kept in its currency **and** converted to EUR with `fx_eur` (assumed fixed rates, approx. late-2023; override `--fx`). Upwork rates are USD. `posted_rate_eur` only for hourly postings |
| Hirers | No client id exists. A client **with reviews** is the case-normalised (country, state, rating, review count) and `fingerprint_reliable = true`. A client **without reviews** cannot be told apart from other new clients in the same place, so **each of its postings is its own hirer** (ADR-0035; `--group-unreviewed-clients` restores grouping) |
| Duplicates | Same cleaned title and description → kept, `duplicate_of` = first posting |
| Market eligibility | First failing reason, else `ok`: duplicate; fixed-price; unknown currency; rate outside `rate_filter_eur`; fewer than `min_skills` skills |
| Preferences | Top-x workers per job and top-y jobs per worker by overlap (ties: more matched skills, then id) — a stand-in for a person's picks |
| Upwork hirers | No client id either. A client with more than one job posted (or with reviews) is (`upwork`, country, jobs posted, rating, reviews, member since) and reliable; a client with at most one job posted and no reviews is its own hirer per posting (the ADR-0035 rule) |
| Upwork rates | Hourly range midpoint, USD → EUR. A posting **without any price** is taken as hourly with its range not scraped: `posted_rate_eur` = median asking rate of the workers who share at least one of its skills (all workers if none does), `rate_imputed = true`, `rate_source` says which median. Fixed-price postings are kept and, like Freelancer ones, not market-eligible |
| IDs | Stable across runs and new data: `J<projectId>` (Freelancer), `JU` + 10 hex of a hash of the export format and the posting id (Upwork); `C` + 10 hex of a hash of the fingerprint; `W` + 10 hex of a hash of name, country, locality, title |

## 3. Output files

Every file except `settings.json` is an envelope:

```json
{ "schema": "gigos.<name>/1", "count": 9193, "records": [ … ] }
```

### 3.1 `hirers.json` — 8,183 records ([schema](../schemas/phase1/hirers.schema.json))

| Field | Type | Meaning |
|---|---|---|
| `hirer_id` | string `C…` | Stable hirer id |
| `client_country`, `client_state` | string \| null | As posted (cleaned) |
| `client_average_rating` | number \| null | 0–5 |
| `client_review_count` | integer \| null | |
| `fingerprint_reliable` | boolean | The client has reviews, so the fingerprint is likely one client |
| `job_ids` | array of `J…` | The hirer's postings |
| `job_count` | integer ≥ 1 | `len(job_ids)` |
| `platform` | `freelancer` \| `upwork` | Source of the hirer's postings (ADR-0037) |
| `client_jobs_posted`, `client_hires` | integer \| null | Upwork: jobs posted and hires by the client at posting time |
| `client_total_spent_eur`, `client_avg_hourly_paid_eur` | number \| null | Upwork (Apify export): total spent and average hourly rate paid, EUR |
| `client_member_since` | string \| null | Upwork (Apify export) |

### 3.2 `jobs.json` — 9,491 records ([schema](../schemas/phase1/jobs.schema.json))

| Field | Type | Meaning |
|---|---|---|
| `job_id` | string `J<projectId>` \| `JU<hex>` | Stable id (Freelancer \| Upwork) |
| `project_id` | string | Raw `projectId` |
| `hirer_id` | string `C…` | Reference to `hirers.json` |
| `title` / `title_raw` | string \| null | Cleaned / as posted |
| `description` | string \| null | Cleaned |
| `tags_raw` | array of string | Tags as posted |
| `required_skills` | array of string | Normalised skills |
| `rate_type` | `hourly` \| `fixed` | |
| `currency` | string | Posted currency |
| `min_price`, `max_price`, `avg_price` | number | In `currency` |
| `min_price_eur`, `max_price_eur`, `avg_price_eur` | number \| null | In EUR (`null` for an unknown currency) |
| `posted_rate_eur` | number \| null | EUR per hour, hourly postings only |
| `duplicate_of` | string \| null | First identical posting |
| `market_eligibility` | string | `ok` or the reason (see §2) |
| `platform` | `freelancer` \| `upwork` | Source |
| `source_file`, `url`, `posted_at` | string \| null | Upwork: the export file, the posting link and date |
| `rate_imputed` | boolean | `true`: `posted_rate_eur` is the median ask of the workers sharing a skill (Upwork posting without a scraped range) |
| `rate_source` | string \| null | `posted`, `posted hourly range`, `fixed price`, or which median was imputed |
| `experience_level`, `project_type`, `workload`, `duration`, `category`, `subcategory` | string \| null | Upwork fields as posted (`project_type` from the 2022 file; the others from the Apify export) |
| `quality_flags` | array of string | `rate_imputed`, `client_state_missing`, `duplicate_posting`, `few_skills`, `many_tags`, `rate_above_filter`, `rate_below_filter`, `repost_suffix_removed`, `short_description`, `missing_title`, `price_missing`, `min_price_above_max`, `unknown_currency` |

### 3.3 `workers.json` — 132 records ([schema](../schemas/phase1/workers.schema.json))

| Field | Type | Meaning |
|---|---|---|
| `worker_id` | string `W…` | Stable id |
| `name`, `country`, `locality`, `title`, `description` | string (\| null) | Cleaned |
| `skills_raw` / `skills` | array of string | As listed / normalised |
| `hourly_rate` | number \| null | As listed, in `currency` |
| `currency` | string | `USD` (Upwork) |
| `asking_rate_eur` | number \| null | EUR per hour |
| `within_rate_band` | boolean | `asking_rate_eur ≤ rate_band × median_posted_eur` |
| `job_success` | number 0–1 \| null | `97%` → `0.97` |
| `total_jobs` | integer \| null | |
| `total_hours` | number \| null | |
| `quality_flags` | array of string | `country_missing`, `job_success_missing`, `total_hours_missing`, `rate_below_filter`, `rate_above_filter`, `no_skills`, `rate_missing` |

### 3.4 `job_worker_preferences.json` (46,686) and `worker_job_preferences.json` (659)

([job→worker schema](../schemas/phase1/job_worker_preferences.schema.json),
[worker→job schema](../schemas/phase1/worker_job_preferences.schema.json))

| Field | Type | Meaning |
|---|---|---|
| `job_id` / `worker_id` | string | The owner of the list, and the pick |
| `rank` | integer ≥ 1 | Position in the owner's list (1 = best) |
| `skill_overlap` | number in (0, 1] | Share of the job's skills the worker covers |
| `matched_skills` | array of string | The covered skills |

At most `select_hirer` picks per job (5 by default) and `select_worker` per worker (25 by default since ADR-0045, before it 5). With `worker_rate_aware` (default), a worker's picks put jobs with a usable hourly rate first (eligible, or only outside the rate band; a fixed-price posting has no rate and Phase 2 drops it), then skill overlap, then closeness of the posted rate to the worker's ask; within each group the list is ordered by overlap.

### 3.5 `settings.json` ([schema](../schemas/phase1/settings.schema.json))

| Key | Example | Meaning |
|---|---|---|
| `schema` | `gigos.settings/1` | Format version |
| `skill_model` | `exact` | What counts as covering a skill (`exact` names or `ontology` implications) — carried to the market |
| `scope_stage` | `on` | Whether a job outside a worker's private revision/unpaid-test limits leaves the worker's list |
| `timeline_stage` | `on` | Whether a job whose full schedule cannot fit its due date leaves the worker's list |
| `selection` | `top-overlap stand-in…` | How the saved picks were made |
| `seed` | `7` | Seed for the next phases (Phase 1 itself is deterministic without one) |
| `usd_eur` | `0.93` | EUR per USD |
| `fx_eur` | `{"INR": 0.011, …}` | EUR per unit, every currency (assumption) |
| `worker_currency` | `USD` | Currency of the worker rates |
| `group_unreviewed_clients` | `false` | ADR-0035: each posting of a client without reviews is its own hirer; `true` restores grouping by location (absent before ADR-0035) |
| `rate_filter_eur` | `[5.0, 150.0]` | Eligible posted rates, EUR/h |
| `rate_band` | `1.5` | Worker band multiplier |
| `median_posted_eur` | `13.6` | Median posted rate of hourly postings within the filter |
| `select_hirer`, `select_worker` | `5`, `25` | x and y (y was 5 before ADR-0045) |
| `worker_rate_aware` | `true` | ADR-0045: rated jobs first in a worker's picks (absent before it = `false`) |
| `ref_skill_overlap_hirer`, `ref_skill_overlap_worker` | `0.2` | Outside-option overlap: this percentile of the positive overlaps |
| `ref_overlap_percentile` | `25.0` | That percentile |
| `ref_asking_rate` | `23.25` | Median worker asking rate, EUR/h |
| `ref_posted_rate` | `13.6` | Median posted rate, EUR/h |
| `source_workers`, `source_jobs` | `{path, sha256, encoding, physical_lines, records, columns}` | Provenance of the raw files (an in-memory call records only `records`) |
| `job_sources` | `["freelancer", "upwork"]` | Platforms present in `jobs.json` (absent before ADR-0037) |
| `source_upwork_jobs` | `[{path, format, sha256, records, kept, header_rows_dropped, …}]` | One entry per Upwork export read |
| `upwork_rate_rule` | text | How Upwork hourly rates are set, including the imputation |
| `dataset` | text | ADR-0069: which dataset this build is: `legacy-mixed` (the original Freelancer + Upwork 2022 build) or `upwork-2024` (the balanced Kaggle cohort) |
| `posted_window` | [from, to] | ADR-0069: ISO dates applied to Upwork postings; `[null, null]` = no window |
| `sample` | object or null | ADR-0069: the balanced sample of eligible jobs (`max_jobs`, `seed`, `eligible`, `kept`, `stratified_by`); null = no cap |
| `data_core_only` | object | ADR-0069: `on` (the `--data-core-only` filter: a 2024 posting stays only when one of its title skills is a data skill, `upwork.is_data_core`) and `dropped_postings` (null when off) |
| `market_balance` | object | ADR-0069 diagnostics before any interview: eligible jobs, workers, jobs per worker, jobs with a skill-sharing worker, shared skill labels, median worker ask against the jobs' median low/high/posted rate, and the share of job picks whose worker asks no more than the job's max |

### 3.6 `validation_report.json` ([schema](../schemas/phase1/validation_report.schema.json))

| Key | Meaning |
|---|---|
| `sources` | Same provenance as in settings |
| `counts` | Records in and out (`upwork_jobs_in`, `jobs_by_platform`, `jobs_rate_imputed` since ADR-0037), hirers (reliable, with several jobs), eligible jobs, workers in band, picks, dropped |
| `market_eligibility` | Postings per eligibility reason |
| `warnings_summary` / `warnings_examples` | Count and up to five example ids per quality flag |
| `dropped` | Rows that could not be used, with the reason |
| `errors` | Integrity errors (the run fails when not empty) |

Integrity rules (errors): types per record; unique ids; every job maps to exactly one hirer and
back; no unknown reference; a job and its hirer on the same platform; an imputed rate only on an Upwork hourly posting; an hourly posting has an EUR rate and a fixed one has none;
preference ranks 1..n, at most x/y per owner, ordered by overlap, each overlap reproducible from
the two records; settings complete.

### 3.7 `transformation_review_YYYYMMDD.xlsx`

A read-only view for checking by hand (not read by the pipeline): Summary, Settings, Hirers, Jobs,
Workers, Job_Worker_Prefs, Worker_Job_Prefs and, when Upwork jobs are present, Upwork_Jobs (raw skills and prices next to the cleaned values and the rate source), with titles and names beside ids. One per day; a
rerun the same day replaces it.

## 4. Results on the current data (2026-11-11, after ADR-0037)

With the Upwork file: **9,491 jobs** (9,193 Freelancer + 298 Upwork), **8,183 hirers** (240 Upwork:
187 reliable, 23 with several jobs), **1,460 jobs market-eligible** (169 Upwork), 132 workers,
46,686 job → worker and 659 worker → job picks, 0 dropped. Upwork postings: 111 fixed-price (kept,
not eligible), 187 without a price with an imputed rate (median €23.25/h, the same scale as the
workers' asks), 16 with fewer than 2 skills, 2 with a rate outside the filter; 230 Upwork jobs list
workers, and 30 of the workers' picks are Upwork jobs.

Before ADR-0037 (Freelancer only):


9,193 jobs and 132 workers in, 0 dropped; 7,943 hirers (3,239 reliable; 628 with several
jobs; 5,037 before ADR-0035 grouped clients without reviews); 1,291 jobs market-eligible (7,075 fixed-price, 440 rate outside the filter, 376
duplicates, 11 with fewer than 2 skills); 52 workers within the rate band. Data problems found are
listed in [ADR-0032](../adr/0032-real-world-data-through-a-separate-transformation-stage.md).
