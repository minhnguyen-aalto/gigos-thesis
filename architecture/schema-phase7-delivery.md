# Phase 7 — delivery and settlement: data flow and tables

> **Steps:**
> - role calls and the keeper sweep: [ADR-0054](../adr/0054-delivery-role-calls-and-keeper-sweep.md);
> - simulated delivery: [ADR-0055](../adr/0055-simulated-delivery-schedule.md);
> - settlement and verified skills: [ADR-0056](../adr/0056-settlement-done-abandoned-and-verified-skills.md);
> - limit advice after a round: [ADR-0058](../adr/0058-limit-advice-after-a-closed-round.md);
> - the MAPE-K assessment gate: [ADR-0060](../adr/0060-mapek-assessment-gate.md).
>
> **Code:** `delivery_service/`.
>
> **Money:** the payment journal of Phase 6 (`ledger_events`, `ledger_transfers`, `escrow_accounts`, `contract_milestones`; [schema-phase6-contracting.md](schema-phase6-contracting.md)) records every call.

## 1. Data flow

```
LOCKED escrow (Phase 6)
  ├─ role calls (people, CLI, API): worker submit/dispute · hirer accept/request_revision/dispute ·
  │  oracle attest · arbiter resolve                                  → chain_transactions + journal
  ├─ SIMULATED (evaluation): delivery_schedule (PRIVATE) → steps due by as_of, as their role
  └─ keeper sweep at as_of: review window passed → release; deadline + credit + grace → slash
→ escrow RESOLVED or SLASHED (balance 0)
→ settlement: RESOLVED → engagement done (worker free, job closed) + skill_evidence (undisputed)
              SLASHED  → engagement abandoned (job open for matching, pair blocked for good)
```

The ledger clock never runs ahead of the run's `as_of`, so contracting can still lock new contracts.

## 2. Tables

### `gigos_private.delivery_schedule`

PRIVATE and evaluation only. This is the simulation's hidden plan; on a chain only the calls would be seen.

| Column | Type | Meaning |
|---|---|---|
| `sla_id`, `step` | PK | The escrow and the step's order in its plan |
| `time`, `at` | BIGINT, VARCHAR | Planned time |
| `role`, `method`, `args` | | Who calls what, with which arguments (JSON) |
| `risk` | DOUBLE | The worker's MOCKED hidden delivery risk |
| `seed` | VARCHAR | Seed (with the docHash) |
| `status` | VARCHAR | `pending`, `done`, `refused`, `skipped` |
| `tx`, `executed_at`, `reason` | | The transaction; when it ran; why it was refused or skipped |

### `gigos.skill_evidence`

| Column | Type | Meaning |
|---|---|---|
| `worker_id`, `skill`, `sla_id` | PK | The worker, the skill, the escrow that verified it |
| `job_id` | VARCHAR | The job |
| `credential` | INT | Soulbound credential token id |
| `tier` | VARCHAR | `verified` |
| `at` | VARCHAR | UTC |

Only an undisputed RESOLVED escrow that minted the credential verifies skills (Alg. 10). The table is not used in matching (ADR-0025).

### `gigos_private.limit_advice`

PRIVATE ([ADR-0058](../adr/0058-limit-advice-after-a-closed-round.md); MAPE-K Plan, Algorithm 12 lines 10–11). Written once a pricing run's pairs are all final, by the delivery run that closes the round.

| Column | Type | Meaning |
|---|---|---|
| `pricing_run_id`, `party_id`, `job_id` | PK | The round, the party, the hirer's job (empty for a worker) |
| `side`, `kind` | VARCHAR | `worker` / `hirer`; `minimum_above_cleared` / `maximum_below_cleared` |
| `message` | TEXT | The fixed sentence (no number, no counterpart's limit) |
| `n_comparable` | INT | Cleared rates of comparable counterparts it was checked against |
| `at` | VARCHAR | UTC |

### `gigos.mapek_gate_decisions`

PUBLIC ([ADR-0060](../adr/0060-mapek-assessment-gate.md); MAPE-K Assess, Algorithm 12 line 19). Every decision of the assessment gate, accepted or rejected. Code: `mapek_service/`.

| Column | Type | Meaning |
|---|---|---|
| `decision_id` | PK | Hash of the decision |
| `seq` | INT | Order of the decisions |
| `kind`, `proposal` | VARCHAR | `synthetic` + `kappa` (held-out SIMULATED markets), or `database` + `returning_factor` (two copies of the database, factor off against on) |
| `current_eta`, `current_kappa`, `proposed_eta`, `proposed_kappa` | FLOAT | The settings compared (eta stays at its default: no picks on the database path) |
| `accepted` | INT | 1 if the realised share of the optimum does not fall and newcomers' share does not fall by more than the tolerance |
| `reasons`, `criteria`, `setup` | JSON | Why rejected; both runs' figures; what it ran on (labelled SIMULATED) |
| `requested_by`, `at` | VARCHAR | Who, when |

The kappa in force (used by `reliability`, and so by the newcomer factor of the next returning round) is the `proposed_kappa` of the latest accepted `synthetic` decision, or ADR-0027's default before any.
