# ADR-0041: A standard-library JSON API (WSGI) exposes the pipeline services to the web prototype

- **Status:** Accepted (built).
- **Date:** 2026-11-11
- **Decided by:** M (option generation must be reachable through an API call for a web
  prototype; add it now, with unit tests); the design below fills in the rest
- **Code:** `gigos_api/` (`app.py`, `__main__.py`), `test_gigos_api.py`
- **Formats:** `gigos_api/README.md`

## Context

Phases 3 and 4 were built as services behind a UI button (ADR-0034, ADR-0040): every run is a row
in `pipeline_runs` with a status and an idempotent id, and each phase has a Python entry point
(`run_matching`, `run_options`). Nothing reached them over HTTP. The project has no web framework
installed, and the elicitation programs only need PyMySQL and openpyxl.

## Decision

1. **A thin JSON API**, `gigos_api`, written against WSGI with the standard library only (no
   framework): a route table, JSON in and out, one database connection per request. Any WSGI
   server can host it; `python3 -m gigos_api` runs a threaded development server.
2. **No logic of its own:** every endpoint calls the same function as the command line
   (`run_options`, `verify`, `simulate`, `write_review`), so the API and the CLI cannot disagree.
3. **Public data only:** responses come from `gigos` tables; nothing from `gigos_private` is
   returned. The R1 simulation is returned as its summary (its per-pair and per-template rows
   hold RVs, floors and ceilings).
4. **Strict input:** request bodies accept only the documented fields with their types and
   ranges (server-side settings such as the database URL cannot be set by a client); errors are
   JSON with 400, 404, 405, 409, 422 or 500.
5. **Polling contract:** `POST` starts a run (201, or 200 when the stored run is reused);
   `GET /runs/{id}` polls any step. Runs are synchronous for now; the `queued` status reserved in
   ADR-0034 allows an asynchronous version behind the same contract.
6. **CORS** is allowed from any origin by default (a configurable origin), with `OPTIONS`
   preflight, so a web page served elsewhere can call it during development.

## Consequences

- Option generation is reachable from a web page: start, poll, list pairs, read a pair's options,
  verify, download the review workbook, run the R1 simulation.
- 16 tests (`test_gigos_api.py`), in process through WSGI and once over a real socket.
- Matching, pricing and later phases get their endpoints in the same app as they are exposed.
- No authentication yet: the API is for a local or trusted prototype; access control is future
  work, together with the asynchronous runs.
