# ADR-0036: Hand-written scenario markets test the matching through the same database path as real data

- **Status:** Accepted (built).
- **Date:** 2026-11-11 (built 2026-11-10)
- **Decided by:** M (test the engine on markets whose answer is worked out by hand; mock names,
  jobs, hirers and preferences written from JSON into the database, not fed to the engine directly)
- **Code:** `matching_service/scenarios.py` (`mock_records`, `write_mock_files`, `load`,
  `check_pairs`), `matching_service/__main__.py` (`scenario-load`, `check`),
  `matching_service/scenarios/hand_case_01.json`, `hand_case_02_two_stable.json`,
  `hand_case_03_capacity.json`; `test_matching_scenarios.py`, `test_docs_schemas.py`
- **Formats:** [`scenario.schema.json`](../schemas/phase3/scenario.schema.json);
  [`schema-phase3-matching.md`](../architecture/schema-phase3-matching.md) §8

## Context

On the real data (ADR-0032 to ADR-0035) nobody knows the correct matching, so a result can only be
checked for internal consistency (no blocking pair on the submitted lists, agreement with the
reference engine). A wrong expectation or a wrong reading of stability would go unnoticed. M wrote
a small case by hand (three hirers, three workers) to see whether the engine returns what the
theory says. The UI and the test robot planned in ADR-0034 will also need a way to put whole
markets into an epoch.

Two ways were possible: call the engine directly on the hand-written lists, or turn each case into
complete mock data and run it through the database like real data. M chose the second.

## Decision

1. **A scenario is a JSON file** (schema [`scenario.schema.json`](../schemas/phase3/scenario.schema.json)):
   a name, a description, one or more epochs with hirers and workers (capacity and ranked
   preferences by label) and, optionally, the expectations: the stable matching for each proposing
   side, whether it is unique, and unstable matchings with exactly the pairs that block them.
2. **Each epoch becomes complete mock data** in the normal tables: fake hirers (country, rating,
   reviews), one job per unit of hirer capacity (title, skills, rate, logistics), fake workers
   (name, skills, rate), and picks that follow the preferences. A signed elicitation run whose
   ranked lists are exactly the given preferences is written with `data_source = robot`, and an
   epoch `<scenario>:<k>` is created. Optional overrides per agent: name, country, state, title,
   skills, rate.
3. **Mock ids are kept apart from real ids:** hirers `C-<label>`, workers `W-<label>`, jobs
   `J-<label>-<k>` (real ids have no dash). Output is shown with the labels again.
4. **Matching runs unchanged** (`scenario-load FILE --run`), on both proposing sides. The loader
   compares the result with the expectations; `check --epoch E --pairs ...` judges *any* proposed
   matching on an epoch's lists (blocking pairs, individual-rationality violations).
5. `scenario-load` also writes each epoch's mock records as Phase 1 JSON files under
   `rawdata/scenarios/<name>/epoch_<k>/` (not committed).

## Consequences

- The whole path is exercised (database, signatures, adapter, engine, records), not only the
  engine. The same path will serve the UI and the robot.
- Three cases are built: M's case (the intuitive {H1-WA, H2-WB} is unstable, H2-WC blocks; the
  unique stable matching is H1-WA, H2-WC, H3-WB), a market with two stable matchings (the
  proposing side decides), and many-to-many capacities.
- The cases already caught two wrong expectations written by hand (one in M's first reading, one
  missing blocking pair in case 2); the checker is now the reference for expectations.
- Scenario epochs have no Phase 2 scores, so `matches.ranked_for_job_id`, `job_rank` and
  `job_pick_rank` (ADR-0035) are NULL, and the true-preference evaluation (Q5) is skipped.
- Scenario runs live in the same database as the baseline; analytics filter by `--scenario`.
