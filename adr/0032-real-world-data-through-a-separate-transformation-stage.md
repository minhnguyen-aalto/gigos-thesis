# ADR-0032: Real-world listings enter through a separate transformation stage that only cleans and reshapes

- **Status:** Accepted (built). Decision 4 partly superseded by ADR-0035
  (clients without reviews are no longer grouped).
- **Date:** 2026-11-10
- **Decided by:** M (real data instead of synthetic markets; the boundary between cleaning and
  processing; the output files and settings); the cleaning rules below fill in the rest
- **Code:** `input_data_transformation/` (`loaders.py`, `cleaning.py`, `transform.py`,
  `validation.py`, `excel_export.py`, `__main__.py`), `test_input_data_transformation.py`,
  `test_docs_schemas.py`
- **Formats:** [`schema-phase1-data-transformation.md`](../architecture/schema-phase1-data-transformation.md),
  [`docs/schemas/phase1/`](../schemas/phase1/)

## Context

Every market so far came from `generate_market`: skills, rates and people drawn from a seeded
generator. The thesis needs the mechanism tested against real listings. Two public datasets are
available: 9,193 Freelancer.com job postings (title, description, tags, client location and
reputation, budget, currency, fixed or hourly) and 132 Upwork data-science freelancer profiles
(skills, hourly rate, job success, hours). A first attempt (`scripts/prepare_rawdata.py`, now
deleted) cleaned the data and in the same step sampled a market, invented private values and ran
the pipeline, so the cleaned data could not be checked or reused on its own.

The data has no client id, mixes nine currencies, spells the same skill several ways
("Machine Learning (ML)", "machine learning"), counts reposts as new postings ("Title -- 2"), and
holds mostly fixed-price budgets, which have no hourly rate.

## Decision

1. **A separate stage that only cleans and reshapes.** `input_data_transformation` reads the raw
   exports and writes JSON files; it never elicits, matches, prices or samples. Later stages read
   its files. The same code runs as a command (`python3 -m input_data_transformation`), as
   `run(TransformConfig)`, and as the pure `transform_rows(job_rows, worker_rows)` for an API.
2. **Full datasets, no sampling.** Every record goes out (9,193 jobs, 132 workers, 0 dropped);
   anything a later stage cannot use is marked, not removed (`market_eligibility`,
   `quality_flags`, `duplicate_of`).
3. **An input contract.** Required columns are checked on read; a ragged row stops the run.
   Records are counted by parsing, not by lines (quoted descriptions contain line breaks: the
   worker file has 227 lines for 132 records).
4. **Hirers are client fingerprints.** With no client id, a hirer is the case-normalised
   (country, state, average rating, review count) → 5,037 hirers (7,943 since ADR-0035). The 3,239 with reviews are
   marked `fingerprint_reliable`; clients without reviews in the same place share a fingerprint.
5. **Prices in two currencies.** Every price stays in its own currency and is converted to EUR
   with assumed fixed rates at approximately late-2023 levels (`fx_eur`, overridable). Upwork
   rates are USD (the first attempt had read them as EUR, about 7 % too high). Only hourly
   postings get `posted_rate_eur`.
6. **Skills normalised, then matched exactly.** Lower-case, parentheticals and punctuation
   dropped, aliases mapped. Overlap = share of the job's skills the worker lists; on normalised
   names this is the pipeline's `exact` skill model, so later stages need no special rule.
7. **Market eligibility as a reason.** A posting can be a seat when it is not a duplicate, is
   hourly, has a known currency, a rate within 5–150 EUR/h and at least two skills → 1,291.
8. **Saved picks as a stand-in.** Each job keeps its top-5 workers and each worker its top-5 jobs
   by overlap, each pick with its own `{skill_overlap, matched_skills}`, until people make picks.
9. **Stable ids** (`J<projectId>`, hashed hirer and worker ids), so a new data drop keeps the ids
   of entities already seen.
10. **Validation that fails the run** on integrity errors (types, unique ids, job↔hirer mapping,
    references, reproducible overlaps, complete settings) and **a report of data-quality
    warnings**, plus a dated review workbook for checking by hand.

## Consequences

- The cleaned data is reusable and checkable on its own; JSON Schemas in `docs/schemas/phase1/`
  describe it and a test validates the real outputs against them.
- Findings on the data, recorded for the thesis:
  - 7,075 of 9,193 postings are fixed-price and cannot be seats without an hours assumption;
  - 376 postings repeat an earlier one once the repost counter is removed; 180 of them carry a
    different fingerprint than the original, so a returning client whose review count changed
    splits into several hirers;
  - 452 hourly postings are below 5 EUR/h and 7 above 150 (up to 790 EUR/h);
  - the median posted rate (13.6 EUR/h) is well below the median Upwork ask (23.25 EUR/h).
- Hirer counts are approximate (between 5,037 and ~7,943 depending on how clients without
  reviews are grouped); dropping the review count from the fingerprint would merge returning
  clients but also merge different clients.
- The FX table is an assumption, not market data; it is recorded in `settings.json` with every
  run.
- Private values (reservation rates, limits) are not in any dataset; they are mocked in Phase 2
  (ADR-0033).
- The raw CSVs are committed in `rawdata/` so Phase 1 can be reproduced from a clone; processed
  outputs are git-ignored and regenerated in about two seconds.
