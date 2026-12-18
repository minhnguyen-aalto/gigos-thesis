# ADR-0013: The policy-driven agents in the matching engine are a test harness, not Consultant AIs

- **Status:** Accepted.
- **Date:** 2026-10-22
- **Decided by:** M
- **Code:** `matching-engine/gigos/harness/` (was `gigos/consultant/`), `run.py harness` (was
  `run.py consultants`), `tests/test_harness.py` (was `tests/test_consultants.py`)

## Context

The matching-engine package grew a layer named "Consultant AI": a worker agent and a hirer agent
per participant, an API gateway and an orchestrator. These agents compute each participant's
preferences from the formulas in `policy.json` (utility terms with fixed weights, the ZOPA
predicates, QoS = R · C · τ) and sign their messages. Nothing is elicited from a person.

The GIG-OS design has one Consultant AI: the enclave that interviews a person, learns their
preferences and emits a ranked list (`llm_elicitation_enclave_v3.py`, ADR-0001, ADR-0002). Two
components with the same name gave the impression of two competing Consultant AI designs, which
the design does not contain.

The policy-driven layer cannot simply be deleted:

- `pipeline.py`, `scenarios.py` and every `run.py` command build their preference lists through
  it.
- Seven of the nine engine test files build their markets through it. Only `test_engine.py` and
  `test_expr.py` test the engine without it.
- The scenario and fuzz results used as evidence for proposer-side optimality and market power
  come from `run.py scenarios`, which runs through it.
- It is the only path that signs messages end to end and verifies them at the engine.

## Decision

- The layer is a **test and scenario harness**, not part of the protocol. It stands in for the
  Consultant AIs so the engine can be tested and the scenario experiments run on markets of any
  size, through the same signed wire format the Consultant AIs would use.
- It is renamed to say so: the package `gigos/consultant/` becomes `gigos/harness/`;
  `WorkerConsultantAI` and `HirerConsultantAI` become `PolicyWorkerAgent` and `PolicyHirerAgent`;
  the `run.py consultants` command becomes `run.py harness`; record fields, report headings and
  test names follow. No behaviour changes.
- The protocol's pipeline is unchanged: elicitation enclave → market runner → matching engine
  core (`gigos/matching/`) → Option Generator. The runner never used the harness.

## Consequences

- The design's Consultant AIs carry their names in the code: `HirerConsultantAI` (L3.1) and
  `WorkerConsultantAI` (L3.2) in `llm_elicitation_enclave_v3.py`. Both run the shared enclave
  engine with their role (ADR-0001); the command-line interview and the market runner go through
  them.
- No result moves. All 112 engine tests and the market-runner tests pass, and the output of
  `run.py match`, `run.py generate` and `run.py scenarios` is byte-identical before and after the
  rename, so the scenario evidence and the stability certificates are unchanged.
- The thesis should describe the harness in the evaluation method (how the engine was tested and
  how scenarios were generated), not in the architecture.
- `run.py consultants` no longer exists; any saved command or note using it must use
  `run.py harness`.
- ADR-0007 (per-agent weights in the policy formulas) still stands as a proposal for a single
  preference model. If it is implemented, the harness would take elicited weights instead of
  fixed ones, but it would remain a harness.
