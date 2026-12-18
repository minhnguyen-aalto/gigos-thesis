# ADR-0001: One consultant engine for both hirer and worker

- **Status:** Accepted
- **Date:** 2026-10-17
- **Decided by:** M
- **Code:** `llm_elicitation_enclave_v3.py` (`RoleConfig`, `HIRER`, `WORKER`)

## Context

The C4 L3 diagrams for the Hirer Consultant AI (L3.1, v2.1) and the Worker Consultant AI
(L3.2, v1.3) have the same component structure: CLI interview, clarifying-question engine,
active-learning optimiser, RV and BATNA calculator, utility-vector builder, local utility
evaluator, secure handoff adapter and encrypted preference store. They differ only in what is
elicited (hirer: budget, intent; worker: capacity, skills) and what is emitted.

The first prototype (`llm-elicitation-enclave.py`) was written for the worker only. Its aspects
(`skill_match`, `utilization_capacity`, `budget_speed`) and its scoring function
(α·ΔS + β·U) did not describe a hirer, and every answer was hard-coded.

## Decision

Use a single elicitation engine. Everything that differs between the two roles lives in a
`RoleConfig`: the setup interview, the preference aspects and their question templates, the hard
constraints and the value functions. The dialogue, belief model, scoring, validation and the
private/public split are shared code.

The elicitation core, as implemented:

- One Beta belief per aspect, starting at Beta(1, 1). A 1–5 answer r updates it as a fractional
  observation: a += k(r − 1)/4, b += k(5 − r)/4, with k = 3.
- The next question targets the aspect with the largest posterior standard deviation
  (uncertainty sampling). The interview stops when every s.d. ≤ 0.15 or after 9 turns.
- Weights are the normalised posterior means (a direct-rating, SMART-style weighting, not a
  trade-off elicitation).
- The output is split into a `PrivateEnclaveState` (RV, BATNA, constraints, raw intent, dialogue)
  and a `PublicPreferenceVector` (weights, ranked acceptable list, capacity, public profile). A
  validator rejects any public profile field not whitelisted for the role.

## Consequences

- Both diagrams can point at the same code, which keeps diagram, text and code consistent.
- Adding a role or an aspect is a configuration change, not new control flow.
- The numeric choices (k = 3, s.d. threshold 0.15, 9 turns) are implementation choices, not
  results. They should be stated in the thesis, and they can be varied from the command line.
- Normalised importance ratings are a simplification. They do not capture trade-offs between
  aspects the way swing weighting or pairwise comparison would.
- The old prototype's `budget_speed` aspect, which was elicited but never used, and its ReAct
  fallback, which silently discarded the acceptable set, are gone.
- ADR-0007 changes where the aspects come from: they become the matching policy's utility terms
  instead of being defined in the consultant.
