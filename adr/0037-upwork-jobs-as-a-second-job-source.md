# ADR-0037: Upwork job postings are a second job source, next to the Freelancer.com postings

- **Status:** Accepted (built).
- **Date:** 2026-11-11
- **Decided by:** M (jobs from the workers' own platform, so both reservation values come from one
  market; keep the jobs we already had; the Apify export as the better source; data sources listed
  in the README); the rules below fill in the rest
- **Code:** `input_data_transformation/upwork.py` (new), `transform.py`, `config.py`
  (`upwork_jobs_dir`), `validation.py`, `excel_export.py`, `__main__.py` (`--upwork-jobs-dir`);
  `test_input_data_transformation.py`, `test_docs_schemas.py`
- **Formats:** [`schema-phase1-data-transformation.md`](../architecture/schema-phase1-data-transformation.md)
  §1.2, §2, §3; [`docs/schemas/phase1/`](../schemas/phase1/)

## Context

The workers are Upwork freelancers (asking rates in USD, median €23.25/h); every job came from
Freelancer.com (posted rates, median €13.6/h). The hidden reservation values of the mock are drawn
from these two scales, so after matching 12 of 17 pairs could never agree on a price (review of
2026-11-11). M added an Upwork job export (`rawdata/upworkjobs/upwork_jobs_2022_01.csv`) and asked
that the jobs we already had stay in. That file has no hourly rate at all: 111 postings are
fixed-price and 187 carry no price (hourly budgets were not scraped). A richer source, the
"Upwork Jobs History" export on Apify (hourly min/max, skills, client figures), is planned.

## Decision

1. **Jobs come from every source**: the Freelancer.com file plus every `*.csv` / `*.json` in
   `rawdata/upworkjobs/`. Each job and hirer carries `platform`. Two Upwork formats are read and
   detected by their columns: the 2022 scrape and the Apify export; any other file is an input
   error. `--upwork-jobs-dir none` gives the Freelancer-only output.
2. **Upwork hirers** use the ADR-0035 rule with Upwork's client fields: a client with more than
   one job posted (or with reviews) is identified by (country, jobs posted, rating, reviews, member
   since) and is reliable; otherwise each posting is its own hirer. Hirer ids include the platform,
   so they never collide.
3. **Upwork rates**: hourly range midpoint, USD → EUR. A posting **without any price** is taken as
   hourly with an unscraped range, and its `posted_rate_eur` is **imputed**: the median asking rate
   of the workers who share at least one of its skills (all workers if none does). It is flagged
   `rate_imputed` and `rate_source` names the median used. Fixed-price postings are kept and, as on
   Freelancer, not market-eligible.
4. **Preferences** (job → worker and worker → job) are computed over all jobs of both platforms.
   The median posted rate (`median_posted_eur`, the worker rate band) uses only posted, not
   imputed, rates.
5. **Sources are documented** in the README section "Data sources for the prototype".

## Consequences

- 9,491 jobs (298 Upwork), 8,183 hirers (240 Upwork), 1,460 market-eligible jobs (169 Upwork);
  230 Upwork jobs list workers; 30 worker picks are Upwork jobs.
- The imputed rates sit on the workers' scale (median €23.25/h) **by construction**: for those
  postings the hirer side is calibrated to the worker side, not observed. Results that depend on
  price must be reported by `platform` and `rate_imputed`. The Apify export will replace the
  imputation with posted ranges.
- The worker file and the Upwork job file come from different periods (stated limitation).
- Phase 2 reads the new fields unchanged; it starts using `platform`, `project_type` and
  `workload` in its mocked logistics in the next step (ADR-0038).
