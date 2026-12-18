# ADR-0007: Consultants supply per-agent weights; the policy formulas produce the preference lists

- **Status:** Accepted for per-agent weights on both sides. The three points marked *proposed*
  below still need M's confirmation. The agents that evaluate the policy formulas today are a test
  harness, not Consultant AIs (ADR-0013).
- **Date:** 2026-10-17
- **Decided by:** M
- **Code:** not yet implemented. Planned in a copy, `matching-engine-v2/`, so it can be compared
  with the current engine before anything is replaced.

## Context

The configuration-driven matching engine builds preferences itself, from `policy.json`:

- Worker utility is a weighted sum of `surplus`, `skill_affinity` and `deadline_slack`, with one
  set of weights (0.5 / 0.3 / 0.2) for every worker.
- Task (hirer) preference is QoS = R · C · τ, with no hirer weights at all. C = 1/rank is the
  task's position in the worker's own list.
- ZOPA predicates (price, time, scope, reputation) decide which pairs are acceptable at all.

The consultants (ADR-0001) elicit weights per person, on their own aspects, and send finished
ranked lists. Used together as they stand (ADR-0006), consultant lists bypass the predicates, the
skill ontology, the QoS formula and the attested negotiation seeds, and the two components use
different market schemas.

## Decision

**The policy owns the formulas; the consultant owns the parameters.**

- Each agent has its own utility weights, on both sides. Workers weight the policy's
  `worker_preference.terms`; hirers weight the components of `task_preference`.
- Agents without elicited weights fall back to the policy defaults, so existing markets such as
  `market_upwork.json` keep working unchanged.
- The consultant's aspects become the policy terms, and its questions are generated from term
  descriptions in the policy, so nothing is defined twice.
- The market runner moves to the engine's schema (RV, θ, cap, B, κ, TC, K, R_min, the skill
  ontology) and calls the engine's pipeline instead of the bare deferred-acceptance core.

**Proposed, not yet confirmed:**

1. *Hirer QoS as a weighted geometric mean:* QoS = R^wR · C^wC · τ^wτ. With equal weights it ranks
   exactly as the current R · C · τ (a monotone transform), so existing results do not move, and it
   keeps the zero veto (τ = 0 ⇒ QoS = 0). A weighted sum would lose both properties.
2. *Weights are private and evaluated inside the enclave.* The worker's `surplus` term uses RV,
   which is private, so a central engine holding only the weights could not compute the utility.
   In deployment the worker-side formulas run in the worker's enclave and only the ordinal list
   (plus disclosed values such as `That`) leaves. `run_market` simulates this in one process.
3. *The certificate commits to the weights.* It includes a hash of each agent's weights, so it
   proves not only that the matching is stable but which preferences produced it, without
   revealing them.

## Consequences

- `engine.py` and `verify.py` do not change: deferred acceptance only ever sees lists, and
  stability is always relative to the submitted lists.
- Changes fall on preference construction (`scoring.py`, `pipeline.py`), the data contract
  (`schema.json`: optional per-agent weight fields, validated to sum to 1) and `policy.json` (the
  weighted QoS form). The existing tests, including `test_no_hardcode.py`, must keep passing.
- **Coupling between the sides.** C = 1/rank uses the worker's ranking, so per-agent worker
  weights change every hirer's QoS. The pipeline already computes worker lists first.
- **Expressiveness.** Agents can only express weighted combinations of the policy terms. That is
  a restriction compared with free ranked lists, and it should be stated as such.
- **Manipulation.** With hirers proposing, deferred acceptance is strategy-proof for hirers but
  not for workers. With policy-computed lists a worker can misreport only through its weights.
  That narrows what a manipulation can look like but does not prevent it; it connects to the
  thesis's chapter on preference manipulation.
- **Evaluation gets cleaner.** True and elicited preferences use the same formulas, so blocking
  pairs under the true preferences measure elicitation error alone, with no model mismatch.
- ADR-0004's soft price signal is replaced by the engine's ZOPA predicate, which checks that a deal
  can exist without setting a price.
