# ADR-0038: The hirer's reservation value is the highest hourly rate it can pay

- **Status:** Accepted (built).
- **Date:** 2026-11-11
- **Decided by:** M (in theory the RV is elicited after the interview: for a job, the maximum price
  per hour the hirer can pay; for a worker, the minimum price per hour it accepts)
- **Code:** `llm_elicitation_enclave_v3.py` (`interactive_setup`, `synth_setup`, `hirer_features`,
  `persona_context`, the `cost` aspect, `SAMPLE_POOLS`, `synth_pool`), `test_elicitation_enclave_v3.py`,
  `test_skills.py`

## Context

The market path (runner, mock elicitation, Pricing Engine) already compares hourly rates: a hirer's
`max_rate` (€/h) against a worker's asking rate. The interview itself, run standalone or in its
simulation, still asked the hirer for a **total budget in €** ("Maximum budget for the job") and
compared it with a worker's total price. The two sides of the RV were therefore in different units
in the one place where a person actually answers the question, and the interview did not match the
thesis' definition.

## Decision

- The hirer setup asks **"Highest hourly rate you can pay for this job, €/h (kept private)"**. The
  answer is the hirer's RV (`SetupResult.reservation_value`) and is stored as `ctx["max_rate"]`;
  no total budget is asked. The worker question is unchanged ("Minimum acceptable hourly rate").
- The hirer's hard filter and its `cost` feature use the worker's hourly `rate`:
  rate above `max_rate` → not acceptable; cost = 1 − rate / max_rate.
- The `cost` aspect's questions speak of the maximum hourly rate, not the budget.
- The sample and synthetic candidate pools quote workers in €/h (the old totals divided by ten:
  €25–70/h; synthetic €20–80/h); synthetic hirers draw `max_rate` from €30–80/h.
- A context written before this change (`budget` against `price`) is still scored the old way, so
  saved candidate pools keep working.
- The budget of the Fisher market in the Pricing Engine (posted rate × weekly hours) is a different
  quantity and is unchanged.

## Consequences

- Both RVs are now €/h everywhere a person answers. The mock elicitation (next step, ADR-0039) asks
  the same question in a `setup` block.
- The interview simulation's hirer numbers change, because the synthetic pools changed; worker
  numbers do not. No published evaluation used the hirer simulation's figures.
- 1,458 tests pass (6 skipped), including the market runner suite (978).
