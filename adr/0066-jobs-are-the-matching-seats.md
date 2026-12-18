# ADR-0066: Jobs are the matching seats (one job, one worker); a hirer signs one list per job and a worker ranks jobs

- **Status:** Accepted (built). Supersedes the part of ADR-0035 that kept a hirer as one seat for its reviewed jobs; amends ADR-0042 (a hirer is no longer a capacity unit) and ADR-0028 (a job's list is signed with its hirer's key).
- **Date:** 2026-11-13
- **Decided by:** M, after the end-to-end test of Phase 3 on the latest code. A job that needs n workers (a head count) is future work.
- **Code:**
  - `elicitation_mock/hirers.py`: `job_vector_rows`, `JOB_VECTOR_ROLE`; candidate `pref_rank` per job;
  - `elicitation_mock/workers.py`: a worker's list ranks jobs;
  - `elicitation_mock/db.py`: table `gigos.job_vectors`; mock version 6;
  - `matching_service/repository.py`: `load_vectors` reads job seats, `job_seat_info`, `truth_by_job`, `price_risks(by_job)`; `matching_service/core.py`: a seat side other than `hirer`; `matching_service/service.py`: the job is the seat, the hirer is its owner;
  - tests: `test_job_seats.py`; `test_elicitation_mock.py`, `test_cooldown.py` updated;
  - `scripts/e2e_check.py`: the Phase 2 and Phase 3 checks for job seats.

## Context

Matching treated a **hirer** as one seat: one merged ranked list (each worker at its best job) and a capacity equal to its number of jobs; the job of each matched pair was assigned afterwards (the hirer's best free job that accepted the worker). The end-to-end test on the latest code (epoch baseline:1, 1,512 hirers with 1,605 jobs, 132 workers) found two consequences:

1. **A job filled twice.** 86 matches filled 82 jobs: in 4 cases two workers who both applied only to the same posting took both seats of a two-job hirer, and the hirer's other job played no part. Example: hirer `Cfd8ec9f93f` (J35453907, J37262383); `Wa2465cb06c` and `Wcaeb6d7348` both matched for J35453907. Both pairs would have gone on to options, pricing and contracting for the same posting. ADR-0035 had named this defect and removed it only for clients without reviews.
2. **A job the worker never accepted.** Worker `W1855ddd707` accepted four jobs, none of them J36480169, yet was matched to its hirer and given J36480169.

Stability was also claimed at the wrong level: a worker can want one job of a hirer and not another, and a merged hirer list cannot say so.

## Decision

1. **Every job is its own seat with capacity 1** (one job, one worker).
2. **A hirer signs one list per job** (`gigos.job_vectors`): the workers it accepted **for that job**, best first by its utility for that job; a worker accepted for two jobs is on both lists. The vector's `user_id` is the job, its profile the job's public entry plus the hirer; it is signed with the **hirer's** seat key (ADR-0028), so matching verifies it as any seat.
3. **A worker ranks jobs**: every job it accepted, best first by its utility. Its capacity stays its max gigs, so it can take two jobs of the same hirer.
4. **Matching runs jobs × workers.** Stability, the certificate, the independent check and the evaluation under the truth are at the level of postings. A match's `ranked_for_job_id` is its seat; `hirer_id` is the job's owner; `hirer_rank` = `job_rank` = the worker's place on the job's list. A match id is built from the job and the worker.
5. The hirer is still interviewed **once** (one set of weights, the RV per job, per worker per hour): the interview does not change. `hirer_vectors` keeps the weights, the profile and the hirer's overall order (a profile view; matching does not read it).
6. Runs without job vectors (hand-written scenarios, runs before this ADR) keep hirer seats.

## Consequences

- On the same data: **82 matches on 82 jobs**, 0 blocking pairs (recorded and checked independently from the frozen lists), the reference algorithm agrees, `verify` replays identically. Of the 86 earlier pairs, 80 are unchanged; the 4 second workers on a filled job and the worker given a job it never accepted are gone; 2 workers move to a job they accepted. Under the true preferences: 83 matches, 5 blocking pairs, partner agreement 0.991 (88, 6, 0.987 before).
- The later phases already read the job from the match: on the trial, 82 matches gave 78 option sets, 78 priced pairs, **78 contracts on 78 different jobs**, 77 RESOLVED and 1 SLASHED; A1–A13 all `ok`.
- The market size in A4 is counted in seats (jobs + workers): 1,737 instead of 1,644 people.
- Cooldown reports (ADR-0046) name (job, worker) pairs.
- `epoch_participants.side` and `epoch_preferences.owner_side` are `job` or `worker`.
- Mock version 6: a new elicitation run id; Phases 2 and 3 are run again.
- Future work: a head count (a job needing n workers) would set the job seat's capacity to n; the per-worker rate, hours and RV stay as they are.
