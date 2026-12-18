# ADR-0045: Workers keep 25 rate-aware picks, a read-only audit measures feasibility, and a pair without a price is re-priced only when its inputs change

- **Status:** Accepted (built, Phase 5b item B: `input_data_transformation` (`top_preferences`,
  `select_worker = 25`, `worker_rate_aware`), `pricing_service/audit.py`,
  `pricing_service.service.retry`, `gigos_private.pricing_inputs`,
  `scripts/sweep_worker_lists.py`; `test_feasibility.py`).
- **Date:** 2026-11-11
- **Decided by:** M (issue 3 of the market-dynamics review: audit utility functions and RV
  elicitation to minimise no-price outcomes; retry unpriced pairs with updated inputs. Decision (c)
  of the equilibrium check: widen the workers' candidate lists, top-25, rate-aware.)
- **Plan:** `claude/phase5b-market-dynamics-plan.md` §B.

## Context

On `baseline:4` the Fisher market had 11 mutual edges, and every worker was acceptable to exactly
one job. The audit traced it to two causes:

1. **Fixed-price picks.** 514 of the 659 worker picks pointed at fixed-price postings. They have
   no hourly rate, so Phase 2 drops them; 103 picks were scored.
2. **Rate rejections.** Of those 103, 49 were rejected because the posted rate was more than 25 %
   below the worker's RV (ADR-0039 B).

A pair at `no_price_found` could only come back through a new matching run, even when only its
inputs had changed.

## Decision

1. **Worker picks.** A worker keeps 25 picks (was 5). They are rate-aware:
   - first, jobs with an hourly rate the market can use (eligible, or only outside the rate band);
   - then skill overlap;
   - then closeness of the posted rate to the worker's ask.

   `--select-worker 5 --no-rate-aware` gives the old lists, and validation checks the order.
   Job → worker picks stay at 5.
2. **Audit** (`python3 -m pricing_service audit`). It is read-only and rerunnable after every data
   load. It writes JSON and `pricing_audit_YYYYMMDD.xlsx`, with private rows only in the PRIVATE
   sheet, and reports:
   - **funnel:** candidates scored, accepted and rejected by reason, on both sides; mutual edges
     and how many each worker has; matches, options and priced options;
   - **per pair:** the price ZOPA of each template and whose steps moved the limits;
   - **shares without a price:** by platform and by skill;
   - **the mock's own rules:** utility > 0 when accepted, hirer maximum ≥ posted rate, worker RV
     within the rate band, no limit pushed to zero.
3. **Sweep** (`scripts/sweep_worker_lists.py`): Phases 1–5 per list length into throw-away
   databases. On the 2026-11-11 data, all rate-aware unless marked "plain":

   | y | mutual edges | workers with an edge | matches | pairs priced | market (jobs / workers / edges) |
   |---|---|---|---|---|---|
   | 5, plain (`baseline:4`) | 11 | 11 | 8 | 8 | 8 / 11 / 11 |
   | 5 | 90 | 55 | 44 | 43 | 48 / 55 / 90 |
   | 10 | 156 | 69 | 58 | 55 | 69 / 69 / 156 |
   | **25** | **306** | **87** | **86** | **81** | **126 / 87 / 306** |
   | 50 | 514 | 94 | 99 | 93 | 177 / 94 / 514 |

   - The gains flatten after 25 (87 → 94 workers with an edge).
   - Rate rejections stay about half of the workers' scores at every length.
   - No pair ended `no_price_found`. The pairs without options are Phase 4's `no_option_above_rv`
     (4 at y = 25) and `empty_zopa` (1).
   - The mock's own rules hold in every run.
4. **Retry** (`python3 -m pricing_service retry [--match ID]`, `POST /pricing/retry`).
   - Each pricing run stores a digest of each pair's inputs (both limits, their steps, the job's
     terms) in `gigos_private.pricing_inputs`.
   - A `no_price_found` pair whose digest changed moves back to `options_ready` (actor `retry`)
     and is priced again in a new run. The run id covers the inputs, so the earlier run is kept.
   - Unchanged inputs are refused.

## Consequences

- The market has real competition: up to 14 edges per worker at y = 25.
- The equilibrium check's degenerate case (each price = one job's budget / hours) no longer holds.
- Phase 2 scores about 30 times more worker candidates (3,277 against 103). That takes seconds.
- Retry matters once RVs can be refined (item F). Until then it serves posted job changes and
  manual corrections.
