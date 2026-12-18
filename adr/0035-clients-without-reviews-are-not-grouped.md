# ADR-0035: Clients without reviews are not grouped into one hirer; matches also carry a job-level rank

- **Status:** Accepted (built). Supersedes ADR-0032 decision 4 (only for clients without reviews). Partly superseded by ADR-0066: every job is now its own matching seat, also for reviewed clients.
- **Date:** 2026-11-11
- **Decided by:** M (a matched hirer rank above 5 looked wrong; chose "A+B")
- **Code:** `input_data_transformation/transform.py` (`hirer_fingerprint`), `config.py`
  (`group_unreviewed_clients`), `__main__.py` (`--group-unreviewed-clients`);
  `matching_service/repository.py` (`hirer_job_ranks`), `service.py`, `matching_analytics.py`
  (Q2 `mean_job_rank`), `review.py`; `elicitation_mock/db.py` (`matches` columns);
  `test_input_data_transformation.py`, `test_matching_service.py`
- **Formats:** [`schema-phase1-data-transformation.md`](../architecture/schema-phase1-data-transformation.md),
  [`schema-phase3-matching.md`](../architecture/schema-phase3-matching.md)

## Context

The listings carry no client id, so ADR-0032 builds a hirer from a fingerprint
(country, state, average rating, review count). For clients **with** reviews this is a fair
proxy. For clients **without** reviews the fingerprint is almost empty ("United States, no
state, rating 0, 0 reviews"), so unrelated clients were merged: one hirer had 16 jobs, capacity 16
and a ranked list of 32 workers. A worker who applied to one of those jobs could then be matched at
**hirer rank 30**, although each job only lists about 5 workers. 143 hirers had lists longer
than 5.

## Decision

- **A.** A client without reviews is its own hirer per posting (the posting id is added to its
  fingerprint). The old grouping stays available as a setting, `group_unreviewed_clients`
  (default `false`, CLI `--group-unreviewed-clients`), recorded in `settings.json`.
- **B.** Each match also stores the job-level view, read from the hirer's Phase 2 scores:
  `ranked_for_job_id` (the job through which the hirer listed the worker), `job_rank` (the
  worker's position on that job's own list) and `job_pick_rank` (position among the job's saved
  top-5 picks; NULL for an applicant). These describe the ranking; **no job is assigned** — that
  belongs to the next phase. The matching algorithm is unchanged.

## Consequences

- More hirers (7,943 instead of 5,037), most with one job, so hirer ranks fall to the job's scale.
- A hirer with several reviewed jobs can still have `hirer_rank` > 5; `job_rank` shows its
  position on the job's own list, and Q2 reports both means.
- Returning unreviewed clients cannot be recognised across postings (they could not be before
  either; the grouping only guessed).
- Scenario data has no Phase 2 scores, so the three new columns are NULL there (ADR-0036).
- **Fewer matches (19 → 17), by design.** Two old merged hirers had a capacity from several
  unrelated postings (2 in Carrollton, US; 5 in Moscow), while the workers they matched had all
  applied to the *same* posting (J32191210, J33330814). Matching filled that one job twice, using a
  seat of a posting the second worker never chose. Now each posting is its own hirer with capacity 1,
  so the job takes its best applicant and the other two workers (W7efa8f68c4, W25c772cc3f) are
  unmatched as `outcompeted`. Every other worker is still matched, at the same rank on its own
  list (16 workers, 17 pairs).
