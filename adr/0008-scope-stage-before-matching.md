# ADR-0008: Scope boundaries are fixed before matching

- **Status:** Accepted.
- **Date:** 2026-10-17
- **Decided by:** M
- **Code:** `llm_elicitation_enclave_v3.py` (`ScopeRules`, `scope_conflicts`, `validate_scope`,
  `elicit_hirer_scope`, `elicit_worker_scope`), `gigos_market_runner.py` (`--scope on|off`,
  `scope_conflict_pairs`)

## Context

Pattern 1 of the thesis, scope creep: clients use open-ended agreements to demand unlimited
revisions or unpaid test tasks. The need is a boundary agreed before the contract, which the
Option Generator and the JSON-SLA can then build on. Until now the interview elicited weights and
a price reservation value, but nothing about scope, so two parties could be matched with
incompatible expectations and the conflict would surface only during delivery.

## Decision

- A hirer posts the job's scope publicly: deliverables, each with an acceptance check; a finite
  number of included revision rounds ("unlimited" is refused); and whether an unpaid test task is
  required. The enclave warns about many rounds and about unpaid tests.
- A worker states scope limits privately: the most revision rounds they include in the price,
  and whether they accept unpaid test tasks.
- The worker's enclave rejects any job outside those limits before matching, with the reason in
  the private utility table (`scope: ...`). Such a job never reaches the worker's list.
- The scope is validated at egress, travels in the hirer's public profile, and is carried into
  `matching.json` for each matched pair.
- The runner can switch the stage off (`--scope off`) to give a baseline. The choice is stored in
  `market.json` and reused by every later step.

## Consequences

- With the stage on, no matched pair has a scope conflict. Without it, about half do (51 % in
  100 synthetic 5×5 markets), so each would be an out-of-scope dispute after contracting.
- Markets get thinner: about 2.5 matched pairs per 5×5 market instead of 3.8. The size of both
  effects comes from the generator's assumptions (revision limits 0–4, unpaid tests in 25 % of
  jobs, accepted by 30 % of workers). They show the mechanism, not a market estimate.
- The worker's limits stay private. The hirer's scope becomes public, which a job posting is
  anyway.
- Acceptance checks are free text. Verifying a deliverable against them belongs to the milestone
  proofs on chain; the escrow has the verifier interface, with a mock behind it (ADR-0019).
