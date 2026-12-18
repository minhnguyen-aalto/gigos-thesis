# ADR-0012: Contract preferences come from the same interview as the matching weights

- **Status:** Accepted.
- **Date:** 2026-10-22
- **Decided by:** M
- **Code:** `llm_elicitation_enclave_v3.py` (`STRUCT_LINK`, `STRUCT_QUESTIONS`, `struct_role`,
  `elicit_struct_preferences`), `gigos_market_runner.py` (`synthetic_struct_importance`,
  `og_inputs`)

## Context

ADR-0011 needs each side's preferences over time, revision rounds and milestones. The first
version used random weights for synthetic seats and equal weights for people, separate from the
weights elicited for matching. A hirer who said fast delivery matters a lot could therefore still
rank a slow option first: the pipeline held two unrelated models of the same person.

## Decision

- Where an interview aspect already measures a contract preference, its belief is reused. A
  hirer's "fast delivery, well before the deadline" is the time preference, so its Beta posterior
  is copied, not asked again.
- What the interview does not cover is asked at its end, in a short private block, one question
  each: hirers on revision rounds and milestones; workers on extra days, few revision rounds and
  payment per milestone. Answers use the same respondents and parsers as the interview (1–5 or
  free text) and the same Beta update. A skipped question stays neutral at 0.5.
- A worker's "workload" aspect is not mapped to time. It measures wanting a gig that fills the
  week, which is not a wish for more days.
- The importances are stored in the private state only. Synthetic seats answer from hidden true
  values (`struct_theta` in `truth.json`, where a hirer's true time preference equals its true
  speed importance), with their own random generator.

## Consequences

- One model of each person drives both matching and option ranking. In a test market, a hirer
  with low speed importance (0.36) and high revision importance (0.8) lost its fast 11-day option;
  its three options now differ mainly in revision rounds.
- The interview grows by two questions for hirers and three for workers.
- Elicitation results for matching are unchanged: a test compares the public vectors with and
  without the new questions, and the `evaluate` table is identical.
- Markets made before this change have no contract preferences stored and rank with equal weights.
