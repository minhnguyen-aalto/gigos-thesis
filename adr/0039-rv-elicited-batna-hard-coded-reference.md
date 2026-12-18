# ADR-0039: The RV is elicited in a setup block after the interview; the BATNA is a hard-coded market reference inside the seat's limits

- **Status:** Accepted (built). Changes ADR-0033 (what the mock stores as the RV). **Amended
  2026-11-11** (A: a hirer's RV is at least its posted rate; B: workers reject jobs posted more
  than 25 % below their RV; amends ADR-0004) — see the amendment at the end.
- **Date:** 2026-11-11
- **Decided by:** M (RV and BATNA in theory elicited after the interview; RV: hirer max €/h per job,
  worker min €/h; BATNA simplified as hard-coded logic; the fixes RV-1, RV-2, RV-5 and BATNA 1–3
  of the review of 2026-11-11)
- **Code:** `llm_elicitation_enclave_v3.py` (`RV_QUESTIONS`, `validate_rv`),
  `elicitation_mock/common.py` (`elicit_limits`, `reference_within_limits`, `batna_rate`,
  `mock_job_logistics`), `hirers.py`, `workers.py`, `db.py`, `config.py` (`MOCK_VERSION` 3,
  `rv_noise`, `rv_slip`, `rv_max_reasks`); `test_elicitation_mock.py`, `test_docs_schemas.py`
- **Formats:** [`schema-phase2-elicitation.md`](../architecture/schema-phase2-elicitation.md)

## Context

The review of Phase 2 found that the RV was not elicited: each seat's min or max rate was drawn as
a hidden value and copied straight into the enclave, with no question asked and nothing recorded.
The hirer's RV existed only per job (`hirer_job_private.max_rate`). The BATNA was the utility of a
fixed reference counterpart, and for 27 workers it was 0 because that reference was infeasible for
them (more hours than they have), so any feasible job counted as better than no deal. The BATNA was
a utility only, with no link to the RV.

## Decision

1. **Setup block.** After the interview, the enclave asks its RV question (`RV_QUESTIONS`): worker
   "Minimum acceptable hourly rate, €/h"; hirer, for each job, "Highest hourly rate you can pay for
   this job, €/h" (ADR-0038). `validate_rv` checks the answer (positive; within 5× of the public
   rate: the job's posted rate or the worker's asking rate) and the question is asked again at most
   twice. Then the two price-for-terms questions are asked through `elicit_price_terms`, which
   re-asks a step above half the RV. Every question and answer is stored in `elicitation_dialogue`
   with `block = setup`.
2. **The mock answers like a person.** The scripted persona answers the RV from its hidden value
   × (1 + N(0, 0.05)), in €0.50 steps; with probability 0.03 it first types a daily amount (× 8),
   which the plausibility check sends back. It answers each step as hidden, lowered to half the
   RV if re-asked.
3. **The answer is the RV.** Scoring, `price_risk` and every later phase use the elicited RV and
   steps (`seat_private.reservation_value` for workers, the new
   `hirer_job_private.reservation_value` for jobs, and `private_inputs`). The hidden values stay
   in `synthetic_truth`; `rv_truth`, `rv_error` (answer − hidden) and `rv_reasks` are stored so the
   elicitation error can be measured.
4. **BATNA stays hard-coded, inside the seat's limits.** It is the utility of a reference
   counterpart built from settings.json values and medians (overlap at the 25th percentile of
   positive overlaps, median hours or lead time, median posted or asking rate), moved inside the
   seat's own hard limits: a worker's reference job asks at most the worker's hours; a hirer's
   reference worker delivers by the job's deadline. It is never 0. `batna_rate` stores the
   reference's rate in €/h next to the utility.
5. **Mocked logistics use the Upwork fields** (ADR-0037): project type → 1, 2 or 3 staged
   deliverables; the workload band bounds the hours per week.
6. `MOCK_VERSION` 3, so the run id changes; the database is migrated in place (new nullable
   columns).

## Consequences

- Run `f70e31dba866739e`, epoch `baseline:3`:
  - 1,391 hirers, 1,472 jobs, 132 workers.
  - 4,861 setup questions answered; 49 re-asks (46 hirer jobs, 3 workers).
  - Median |RV error|: €0.58 for workers and €0.51 for jobs.
  - No BATNA of 0 (it was 0 for 27 workers).
  - Worker RV median €21.25/h. Hirer RV median: €15.0/h for Freelancer jobs, **€25.0/h for Upwork jobs**.
- Matching on `baseline:3` gives 19 pairs. In 7 of them the worker's RV is at most the hirer's
  (before: 5 of 17). Both Upwork matches overlap; most Freelancer pairs still do not, because those
  hirers' rates come from another market.
- **Limitation (Raiffa):** a party's RV should follow from its BATNA (the price at which a deal
  equals the outside option). Here the RV is elicited and the BATNA is a hard-coded reference, so
  the two are not linked; `batna_rate` makes the difference visible but does not constrain the RV.
- Phase 3 stores `price_risk` on each match (either side's enclave flag for the job that put the
  pair on its list; one bit, no rate) and Q7 counts them: 13 of the 19 matches of `baseline:3`, all
  Freelancer.
- Phase 4 reads the elicited RV and refuses runs with a mock version below 3.

## Amendment (2026-11-11): RV consistency (A) and the worker's price check (B)

**Context.** M checked the R1 simulation of `baseline:3` and found many templates whose worker
floor was far above the job's posted rate, and some whose hirer ceiling was below it. The
template terms move floor and ceiling only a little (median €0.79 and €0.36 per hour); the gaps
were in the RVs themselves:
- 12 of 19 matched workers had an RV above the posted rate, up to 10x (€100 vs €10.70), because
  nothing before pricing stopped a worker from listing a job that pays far below its minimum: the
  mock's worker scoring only set the pay feature to 0 and raised `price_risk`.
- 6 of 19 hirers had an RV below their own posted rate, because the hidden RV was drawn as
  posted × U(0.9, 1.3); a hirer cannot pay at most less than it offers publicly.

**Decision (M: implement A and B; B with 25 %).**
- **A.** The hidden hirer RV is posted × U(1.0, 1.3). `validate_rv` takes the hirer's posted rate
  as `at_least`: an answer below it is asked again ("€x/h is below the rate you posted"); the
  scripted persona then answers its hidden value rounded up to €0.50.
- **B.** A worker rejects a job whose posted rate is more than **25 %** below its RV, with the
  reason "posted rate €x/h is more than 25% below your minimum €y/h"
  (`gmr.configure_worker_rate_tolerance`, `MockConfig.worker_rate_tolerance = 0.25`; `None`
  turns it off). The worker's BATNA reference job is raised to at least RV × 0.75, so it stays a
  job the worker would accept and the BATNA stays above 0. ADR-0004 is amended accordingly.
- `MOCK_VERSION` 4; the tolerance is part of the run id.

**Consequences** (epoch `baseline:4`, run `b4da2cbb9294b5c7`):
- No hirer RV below its posted rate (127 hirer re-asks).
- 49 worker picks rejected by the 25 % rule.
- 11 workers accept at least one hirer (22 before).
- Matching gives **8 pairs** (was 19): the 11 dropped pairs are exactly those that could not be priced, and no new pair replaces them, because each worker's candidates are only its top-5 picks by skill overlap (Phase 1).
- 1 match is still flagged `price_risk` (inside the 25 % band).
- Phase 4: **8 of 8 pairs `ok`**, 24 options; 362 of 384 templates meet R1.
- R1 simulation: structural 8, posted 7, ceiling 8.

The remaining lever for more viable pairs is the worker side's candidate set (more, or price-aware, picks; the Apify Upwork export).

