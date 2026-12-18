# ADR-0070: Two datasets in one database, one market each

- **Status:** Accepted (built)
- **Date:** 2026-11-16
- **Decided by:** M:
  - one loader per dataset;
  - the database may hold both datasets or only one;
  - "Reset database" becomes "Clear database";
  - the Console gets the steps Load Dataset 1 and Load Dataset 2, each with an explanation;
  - M chooses what to load;
  - the old code stays, and the new loader is added beside it.
- **Code:**
  - `matching_service/engagements.py` (`market_of`, `availability(…, scenario)`), `matching_service/service.py`;
  - `input_data_transformation/datasets.py` (the registry);
  - `gigos_api/app.py` (`dataset` on `/data/import`, `/elicitation/runs` and `/data/summary`, plus `GET /data/datasets`);
  - web: `console.svelte.ts` (13 steps) and `routes/admin/+page.svelte` (Market picker);
  - mock: `web/scripts/mock-api.mjs`.
- **Tests:** `test_datasets_api.py`; web `tests/sprint2.test.ts` ("ADR-0070 …"), plus the renumbered Console tests.

## Context
ADR-0069 added a second dataset, `upwork-2024`: a balanced, single-platform Upwork 2024 market. The
original mixed dataset (`legacy-mixed`) stays as a stress test. Both must be usable from the Console
without mixing their markets and without breaking any earlier call.

## Decision
1. **Registry.** `input_data_transformation.datasets.DATASETS` lists each dataset with:
   - its number;
   - its scenario;
   - a one-paragraph explanation (shown in the Console);
   - its processed folder;
   - its Phase 1 settings.

   | | Dataset 1 `legacy-mixed` | Dataset 2 `upwork-2024` |
   |---|---|---|
   | processed folder | `rawdata/processed` | `rawdata/processed-upwork-2024` |
   | scenario | `baseline` | `upwork-2024` |
   | settings | the Phase 1 defaults (unchanged) | the ADR-0069 settings: window 2024-02-07…03-24, 600 data-skill jobs, seed 7 |

2. **Load = Phase 1 build of one dataset.**
   - `POST /data/import {"dataset"}` writes only that dataset's folder.
   - Without `dataset`, the call builds dataset 1, exactly as before.
   - Loading again replaces that dataset's files with the same result, because the build is seeded.
3. **One market per dataset, through its scenario.**
   - `POST /elicitation/runs {"dataset"}` reads the dataset's folder and opens the next epoch of its scenario (`upwork-2024:1`, `upwork-2024:2`, …).
   - Every later step follows the epoch: matching runs on an epoch, and options, pricing and contracting run on a matching run. So the two markets never meet in one run.
   - Dataset 1 keeps the scenario `baseline`, so every epoch and run made before this ADR belongs to dataset 1, and nothing is migrated.
   - The public rows are tagged by their `first_seen_epoch` / `last_seen_epoch` (ADR-0034).
   - Workers are shared by both datasets: one row per worker, with membership through each epoch's participants.
   - No schema change was needed. The plan proposed a `dataset` column and a `dataset_members` table; the scenario already carries the same information, without a migration on the live MySQL.
4. **Busy only within the market** (found in the first live run, 2026-11-16).
   - Matching dataset 2 first made its 81 matched workers busy for dataset 1, so dataset 1 fell from 82 to 38 pairs.
   - Now `matching_service.engagements.availability(…, scenario)` counts only the pairs of the run's own market (`market_of`: each dataset scenario other than dataset 1 is its own market; every other scenario is dataset 1's, as before). The hours a shared worker holds in the other market are given back.
   - Without dataset 2 pairs nothing changes, so the run ids stay the same.
   - Test: `test_pairs_of_one_market_do_not_make_workers_busy_in_the_other`.
5. **Clear database** is the old reset (`POST /admin/reset-db`) under a new label. It empties both markets and keeps the dataset files. Elicit puts a loaded dataset back into the database.
6. **Console.**
   - 13 steps: 1 Clear database · 2 Load Dataset 1 · 3 Load Dataset 2 · 4 Elicit · 5 Create epoch · 6 Match · 7 Options · 8 Pricing · 9 Open offers · 10 Decisions · 11 Lock · 12 Delivery · 13 Send to chain.
   - A **Market** picker (remembered per browser) chooses the dataset the steps work on.
   - For dataset 1, the Console shows everything except dataset 2's runs, exactly as before. For dataset 2, it shows the runs of its epochs and rounds.
   - Next offers the Load step of the picked market.
   - `GET /data/datasets` gives each card its explanation and status: loaded, eligible jobs, workers, and the epochs in the database.

## Consequences
- Dataset 2 reads `rawdata/upworkjobs2024/extract/` (in git, 19.5 MB): only the rows its loader uses, made by `scripts/make_upwork2024_extract.py`. The build from it is identical to the build from the full Kaggle files (about 160 MB, not in git; each is over GitHub's 50 MB warning size). So a server gets dataset 2 with `git pull`.
- Analytics: the matching questions already filter by scenario. Use `upwork-2024` for the market of dataset 2. A side-by-side comparison is future work.
- The public pages (landing, Story) still read dataset 1's `/data/summary`.
