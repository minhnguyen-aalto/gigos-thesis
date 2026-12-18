# ADR-0067: Contracting is scoped to one round

- **Status:** Accepted (built). Amends ADR-0049 (offers), ADR-0050 (sign and lock), ADR-0064 (the chain `limit` selection).
- **Date:** 2026-11-14
- **Decided by:** M (plan `contracting-round-scope-plan`), after QA Sprint 2 found S2-D3 and the test `test_rounds_across_epochs.py` showed it: a contracting run without `match` opened and let the enclaves decide 9 round-1 pairs while round 2 was being contracted.
- **Code:**
  - `contracting_service/offers.py`: `scoped`, `latest_round`; `open_offers`, `verify_open`, `expire` take `matching_run_id` (and `expire` takes `match_ids`);
  - `matching_service/engagements.py`: `expire_overdue(match_ids=...)`;
  - `contracting_service/service.py`: `run_contracting(matching_run_id=..., all_rounds=...)`; the chain `limit` picks inside the scope; `params` records the scope;
  - `contracting_service/__main__.py`: `--matching-run` / `--all-rounds`; `gigos_api/app.py`: the contracting routes require a scope;
  - tests: `test_contracting_scope.py`, `test_rounds_across_epochs.py`.

## Context

The contracting steps (expire, open offer 1, enclave decisions, sign and lock) worked on every engagement in the database. With two rounds open at once, a run meant for round 2 also opened round 1's priced pairs and let the enclaves decide offers that people were still considering. On a chain with `limit`, every pair already in negotiation was taken.

## Decision

1. Every contracting step acts on a **scope**: the engagements of one matching run (`matching_run_id`), or listed pairs (`match`), or both (their intersection). The chain `limit` takes the next priced pairs **of the scope**.
2. The service keeps "every pair" as the meaning of no scope (`all_rounds`), so library callers that rely on the market-wide run (the MAPE-K check, `scripts/arm.py`, older tests) work as before; `mapek_service/check.py` and `scripts/arm.py` now say `all_rounds=True`.
3. The **API** requires a scope on `POST /contracting/run`, `/open`, `/verify-open`, `/expire`, `/lock`: neither is a 400.
4. The **CLI** defaults to the **latest round** (the latest matching run that opened engagements) and prints it, or to the `--match` pairs when they are given; `--all-rounds` is the behaviour before this ADR (checked: same output and the same rows as the old code).
5. A run's `params` records `matching_run_id` and/or `match`, or `all_rounds: true`. The run id is unchanged (it hashes the time, the ledger and the pairs touched).
6. A run given `match` now expires only those pairs (before: every overdue pair in the database).

## Consequences

- Rounds can overlap safely; the UI must send `matching_run_id` (or `match`) on every contracting call.
- An overdue pair of another round is expired by that round's own run, by `POST /contracting/expire` for it, or by the next matching run (which expires every overdue pair, as before).
