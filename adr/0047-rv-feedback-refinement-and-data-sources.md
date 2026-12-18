# ADR-0047: Parties get RV feedback after pricing and may refine their RV; every input records where it comes from

- **Status:** Accepted (built, Phase 5b item F:
  - `elicitation_mock/rv_updates.py`, `elicitation_mock/data_sources.py`,
    `elicitation_mock/common.py` (`deadline_from_duration`, `field_sources`; mock version 5);
  - `pricing_service/feedback.py`;
  - API `/parties/{id}/rv-feedback` and `/parties/{id}/rv`;
  - `test_rv_feedback.py`.)
- **Date:** 2026-11-11
- **Decided by:** M. Issue 5 of the market-dynamics review asks for two things:
  - give workers and hirers tools to refine their RVs based on pricing outcomes;
  - phase out mocked data gradually in favour of elicited preferences.
- **Plan:** `claude/phase5b-market-dynamics-plan.md` §F.

## Context

A party never learned why a pair ended without options or a price. The RV could not change
after Phase 2. Many inputs are mocked, and the database did not say which ones:
- the job logistics;
- the worker limits;
- every elicitation answer, which comes from a scripted persona.

## Decision

1. **Feedback.** Available as `pricing_service feedback ID [--job J]` and
   `GET /parties/{id}/rv-feedback`. It shows:
   - **market facts:** the market average price, and for a worker its own market price and
     bargaining power;
   - **position of the party's own RV** among public rates of comparable counterparts. A worker
     is compared with the posted hourly rates of jobs sharing a skill. A hirer's job is compared
     with the asks of workers sharing a skill.
   - **how its own pairs went:** statuses, candidates rejected, pairs without options or price.

   It never shows a counterpart's limit. The CLI, used by the party itself, shows the RV and the
   exact position. The API has no authentication yet (ADR-0041), so it returns the quartile only.
2. **Refinement.** Available as `pricing_service refine-rv ID VALUE [--job J]` and
   `POST /parties/{id}/rv`.
   - The answer is checked like the setup question (`validate_rv`; a hirer's maximum is at least
     its posted rate).
   - It is stored as a new version in `gigos_private.rv_updates`. The table is append-only and
     PRIVATE; the elicited RV stays where Phase 2 put it.
   - Options, pricing and retry read the RV in force at their own time (`effective_rv(…, as_of)`),
     so earlier runs replay unchanged.
   - A market event `rv_refined` is logged without the value.
   - A `no_price_found` pair of that party can then be retried (ADR-0045).
   - Phase 2 lists are not re-scored until the next elicitation run.
3. **Sources per field** (mock version 5).
   - `jobs.field_sources` and `workers.field_sources` record, per logistics field, whether it is
     mocked or derived from a real field.
   - An Upwork `duration` band now bounds the deadline: less than 1 month gives 7–28 days, 1–3
     months 30–90, 3–6 months 90–180, more than 6 months 180–270. This joins `workload` (hours)
     and `project_type` (deliverables).
   - `python3 -m elicitation_mock.data_sources` reports every input's source class (real,
     imputed, derived, mocked, answer, rule) and its share of rows. It writes JSON and Excel.

## Consequences

- The thesis can state, per epoch, how much of each input is real and how much is mocked, and
  track that share as real users and Apify data arrive.
- **Today's Upwork file** (2022 export) has neither `workload` nor `duration`, so on `baseline:5`
  the hours and deadlines are still mocked. The rule is ready for Apify exports.
- **Very low rates are real data, not a bug.** The lowest quote on `baseline:5`, €3.76/h, comes
  from a worker asking $5/h (€4.65) on a job posted at €4.65/h. That job is outside the rate
  filter but kept for worker picks. The worker's elicited minimum is €4.00/h, and a later due day
  lowers it to €3.57/h through its price-for-terms step.
- The RV in the API needs authentication before real users (open point of ADR-0041).
