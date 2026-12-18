# ADR-0033: Elicitation results are stored in MySQL — a public and a private schema — instead of per-seat JSON files

- **Status:** Accepted (built). Partly superseded by ADR-0034: public tables are versioned
  instead of reloaded, and the run id includes the data (decision 3).
- **Date:** 2026-11-10
- **Decided by:** M (MySQL in Docker; one vector per hirer; candidates from the saved picks;
  which jobs and hirers enter; private data in a separate schema; the log stays a file)
- **Code:** `elicitation_mock/` (`db.py`, `common.py`, `hirers.py`, `workers.py`, `review.py`),
  `docker-compose.yml`, `docker/mysql-init/01-gigos-private.sql`, `scripts/setup_mysql.sh`,
  `test_elicitation_mock.py`, `test_docs_schemas.py`
- **Formats:** [`schema-phase2-elicitation.md`](../architecture/schema-phase2-elicitation.md),
  [`docs/schemas/phase2/`](../schemas/phase2/)

## Context

The market runner writes one file per seat: `vectors/<ID>.json` and `.sig` (public),
`private/<ID>.UNENCRYPTED.json` (enclave state) and `elicitation_log.json`. That suits a 5 × 5
synthetic market. With real data (ADR-0032) a run has 1,003 seats, 6,618 scored candidates and
10,271 interview turns, and the next phases (matching, options, pricing) need to query across
them: which workers a hirer ranked and for which job, every seat's reservation value, all scores
below the BATNA. Files make that a load-everything-and-filter step, give no referential checks
(a ranked id that does not exist goes unnoticed) and no notion of which run a file belongs to.

No people answer the interview yet, so the answers have to be simulated; the decision on
storage is separate from that, but both arrive together in Phase 2.

## Decision

1. **A relational store, two schemas mirroring the device boundary.** `gigos` holds what may leave
   a person's device: public profiles, saved picks, the public preference vectors and the runs.
   `gigos_private` holds what an enclave keeps: reservation values, BATNA, per-job limits,
   belief parameters, every candidate score and the interview transcript. Nothing private is
   written to `gigos`.
2. **MySQL 8 in Docker** (`docker-compose.yml`, container `gigos-mysql`, `127.0.0.1:3306`), with
   credentials only in the git-ignored `.env` (`GIGOS_DB_URL`). `scripts/setup_mysql.sh` sets it
   up in one command. The same SQL runs on **SQLite** for tests and as an offline fallback
   (`sqlite:<dir>`), behind one small `Database` class.
3. **Runs are first-class.** `run_id` is a hash of the settings and the mock parameters; vectors
   and private rows carry it, so a rerun replaces its own rows and never duplicates, and results
   of different settings sit side by side. Public profile tables are reloaded from Phase 1 on
   each run.
4. **Foreign keys on the public schema** (job → hirer, picks → jobs and workers); the private
   schema refers to public ids without database-level keys (a cross-schema key would tie the
   enclave store to the public one).
5. **JSON columns where the vector format is a document** (weights, ranked list, profile,
   constraints, private inputs, feature values), with the weights also as plain columns for
   queries. Every JSON column has a JSON Schema; the DDL is generated from the code and published.
6. **The same enclave logic, only the answers mocked.** The two programs call the existing
   interview, scoring, BATNA, ranking, validation and signature code; vectors are signed and
   verifiable exactly as the files were (ADR-0028).
7. **`elicitation_log.json` stays a file** (`rawdata/processed/elicitation/`), as before.

## Consequences

- Phase 3 can select its input with one query per side, and integrity is checked by the database
  and the tests (every ranked id exists, every vector has its private state).
- **Deviation from the design: private state is centralised.** In the design each enclave runs on
  the person's device; here all enclaves' state sits in one database, as the unencrypted files did
  before. The separate `gigos_private` schema keeps the boundary visible and lets access be
  granted per schema, but it is not an enclave. Encrypted, per-person storage remains future work
  (traceability §5).
- A new runtime dependency (PyMySQL) and an operational one (Docker); the SQLite path keeps the
  test suite dependency-free apart from that.
- The file-based market runner is unchanged and still produces its own markets; the two paths
  are mapped table by table in the Phase 2 schema document.
- Findings of the first run (run `fd082d4a274816ca`): all 871 hirers accept at least one worker,
  but only 20 of 132 workers accept a hirer (21 ranked entries); 39 of 95 worker picks fail the
  scope limits, 20 the hours capacity, 15 the timeline. Price carries almost no signal before
  matching because asks exceed most budgets — consistent with ADR-0004, and a warning for the
  reservation-value check after pricing.
