# ADR-0069: A second dataset, one balanced Upwork market, loaded by its own loader

- **Status:** Accepted (loader built; database tagging and the Console steps follow in ADR-0070)
- **Date:** 2026-11-16
- **Decided by:** M (the data refresh, two loaders, "keep the old code, add a new loader")
- **Code:** `input_data_transformation/upwork.py` (`asaniczka` format, `canonical_asaniczka`,
  `infer_title_skills`), `transform.py` (`_window`, `_balance_sample`, `market_balance`),
  `config.py` (`dataset`, `posted_from`, `posted_to`, `max_jobs`), `__main__.py` (CLI);
  `test_dataset_upwork2024.py`

## Context
The matching analytics looked wrong because the data mixed two platforms and two periods. Jobs
came from Freelancer.com (2023, nine currencies, low budgets) and Upwork 2022 (no rates). Workers
were 132 Upwork data scientists. That gave about 11 eligible jobs per worker, and in half the
job picks the worker asked more than the job's maximum. Only 297 mutual edges were left, so at
most 94 pairs were possible (`claude/analytics-skew-analysis.md`).

## Decision
1. **Two datasets, the old build untouched.**
   - `legacy-mixed` is the original build; its defaults do not change.
   - `upwork-2024` is a new dataset read by a new loader, so the old loader is not modified.
2. **Source.** Kaggle "All Upwork Job Postings" (asaniczka, ODC-By): title, link, date, hourly or
   fixed, hourly low/high, budget, client country. Only hourly rows with both bounds are kept
   at read time. The workers are the same 132 Upwork profiles, collected around the same time.
3. **Skills from the title.**
   - The export has no skills. Each title is matched against the workers' own skill vocabulary as whole words, longest first, each span used once, plus a few short forms (ML, AI, NLP, scraping, dashboard…).
   - Jobs carry the flag `skills_from_title`.
   - The ≥ 2 skills rule still decides eligibility.
4. **Hirers.** There is no client id, so each posting is its own hirer (the ADR-0035 rule).
5. **Data skills only (`--data-core-only`, M 2026-11-16).** The workers also list Shopify,
   WordPress, translation and similar skills. Without this filter, 151 of 220 sampled jobs
   were not data work. A posting now stays only when one of its title skills is a data skill
   (`upwork.is_data_core`: python, sql, statistics, machine learning, analytics, scraping, BI
   tools…; "data entry" excluded). The filter drops 93,472 postings and leaves 1,839 eligible jobs.
6. **Window and balance.**
   - Postings from 2024-02-07 to 2024-03-24.
   - At most 600 eligible jobs (about 3 per worker seat), drawn with the seed, stratified by ISO
     week. M chose 600 after the analytics check below, over 220 (about one job per seat) and all
     1,839 (the oversupply of dataset 1 again). The cap is `datasets.UPWORK_2024_MAX_JOBS`.
   - The sample is recorded in `settings.sample`.
7. **Diagnostics.** `settings.market_balance` reports the balance of the market before any interview.

## Result (seed 7)
| | legacy-mixed | upwork-2024 |
|---|---|---|
| eligible jobs / workers | 1,460 / 132 (11.1 per worker) | 600 / 132 (4.5 per worker, about 3 per seat) |
| median worker ask | €23.25 | €23.25 |
| median job low / high | €10.20 / €18.00 | €13.95 / €37.20 |
| job picks where ask ≤ job max | 46.6 % | **64.4 %** |
| shared skill labels | 244 | 189 |

The median ask now lies **inside** the jobs' median range, where before it was above the
maximum.

## Matching analytics check (SQLite, one round, hirers propose, seed 7)
| | legacy-mixed | upwork-2024, 220 | **600 (chosen)** | all 1,839 |
|---|---|---|---|---|
| stable / maximum pairs | 82 / 94 | 56 / 63 | 81 / 91 | 105 / 112 |
| jobs matched | 5 % | 25 % | 14 % | 6 % |
| workers matched | 48 % | 33 % | 48 % | 60 % |
| pairs with a price risk | 28 % | 12.5 % | 11 % | 12 % |
| worker rejections because of the rate | 46 % | 18 % | | |

The rate gap is gone. What now binds is the mocked logistics (ADR-0039), drawn the same way in
both datasets:
- revision rounds above the worker's limit: 29 % of worker rejections;
- overcapacity: 22 %;
- unpaid test: 6 %.

A worker accepts about 10 % of its picks, so absolute pair counts reflect the mock, while the
shares and the price coherence reflect the data.

## Consequences
- Job skills are an inference from the title, not the client's tags. The thesis states this.
- The 132 profiles also list skills outside data work (Shopify, WordPress, translation…). The
  data-core filter (decision 5) keeps only jobs with a data skill, and every sampled job shares a
  skill with some worker.
- The full Kaggle CSVs (50+ MB each) are not in git. The 19.5 MB extract in `rawdata/upworkjobs2024/extract/` holds the rows the loader uses (`scripts/make_upwork2024_extract.py`) and is in git, so a server builds the same dataset after `git pull`.
- ADR-0070 adds the Console steps Load Dataset 1 and Load Dataset 2, renames Reset to Clear
  database, and runs one market per dataset (the market is the epoch's scenario, so there is no new
  column).
