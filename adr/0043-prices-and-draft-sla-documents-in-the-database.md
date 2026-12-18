# ADR-0043: Pricing results, their reasons and the Draft SLA documents are stored in the database, ready for contracting and chain registration

- **Status:** Accepted (built: `pricing_service/`, `test_pricing_service.py`; API `/pricing/...`).
- **Date:** 2026-11-11
- **Decided by:** M. The requirements:
  - Each generated option gets a price with a reason that says which logic calculated it.
  - The outcome of pricing is written to the database.
  - The related JSON is saved in the database, for later queries, contract creation and blockchain registration.
  - A budget-imputed rate may be used.
  - Mocked assumptions are labelled MOCKED.
  - The choice stage is not in this phase.
- **Uses:** ADR-0014 (Fisher market, Nash split; its 2026-11-11 note: the market's agents are jobs), ADR-0015 (price per option), ADR-0016 (Kalai-Smorodinsky), ADR-0018 (canonical SLA), ADR-0042 (status)
- **Formats:** [`schema-phase5-pricing.md`](../architecture/schema-phase5-pricing.md) §5–§6, [`json_columns.schema.json`](../schemas/phase2/json_columns.schema.json)

## Context

The Pricing Engine wrote its results only to the file runner's `pricing.json`, with a Draft SLA for the selected option only. The real-data path (Phases 1–4) runs on MySQL. Pairs now try their options one after another (ADR-0042), so any clearing option, not only the selected one, may become the contract.

## Decision

1. **Tables** (step `pricing` in `gigos.pipeline_runs`):
   - `gigos.pricing_markets`: one row per run. The Fisher market of the epoch, counts, and the run's public document.
   - `gigos.priced_pairs`: per pair, `priced` or `no_price_found`, the worker's market price and β, the selected option and why, the offer order and the deadline.
   - `gigos.price_quotes`: per option, the hours, rate, price, clears flag, comparison rate, offer number, reason and Draft SLA.
   - `gigos.option_offers`: the offers.
   - `gigos_private.price_assessments`: the minimum, maximum, share and utilities. Evaluation only.
2. **Two JSON documents, each with a SHA-256 of its canonical JSON:**
   - `gigos.draft_sla/1` in `price_quotes.draft_sla`, for **every** priced option. It is exactly what `contracting_engine.build_sla` reads. Contracting turns the accepted offer's document into the canonical SLA `gigos.sla/1`, checks the digest, collects both signatures and registers it with the escrow. `task_id` is the job and `hirer_id` the hirer (ADR-0014 note).
   - `gigos.pricing/1` in `pricing_markets.pricing_doc`: the database twin of `pricing.json`, returned by the API and kept as the digest to anchor a round's prices on chain if needed (ADR-0021).
3. **Reason per price.**
   - `reason_text` (words) and `reason` (data) name:
     - the rule and its formula, with the public numbers (β with its Fisher price and market average, hours with their factors, rate, price, clears);
     - the comparison rate;
     - the assumptions marked MOCKED;
     - whether the posted rate was imputed.
   - The worker's minimum and the hirer's maximum stay in the private table.
4. **Defaults** (P1–P8 of the plan):
   - The rule is fisher-nash, with fisher stored as a comparison.
   - The market spans every mutual (job, worker) edge of the epoch among free and newly matched agents.
   - Every option gets a price, and the selected option is offered first.
   - Imputed posted rates are used and flagged.
   - A pair where no option has a price keeps an empty price on every option and becomes `no_price_found`; it releases the job and the worker, and the pair may meet again.
   - A pair with at least one price becomes `priced`; its priced options become offers 1, 2, 3 (`pending`) and its 7-day deadline starts.
   - The choice stage is off.
   - The existing hours and contingency assumptions are kept, labelled MOCKED.

## Result (2026-11-11)

On `baseline:4`: 8 of 8 pairs `priced`, 24 of 24 options priced (€10.03–28.40/h), one Fisher market of 8 jobs, 11 workers and 11 edges; replay identical. Details: [`schema-phase5-pricing.md`](../architecture/schema-phase5-pricing.md) §8.

## Consequences

- Contracting needs no recomputation: it reads one row, checks one digest and builds the SLA.
- Every price can be explained from the database alone. The private limits remain separable for the thesis's evaluation.
- The tables are created now, empty; the code that writes them follows in step 3.

## Amendment 2026-11-13: each reason leads with its option; a private breakdown with the numbers

M, reading pair `Md6a68ef79ccf2bd` in the database: the three quotes' reasons all began with the same rule and the same β derivation, so the part that differs was out of sight, and nothing explained why the three rates differ (€14.61, €14.56, €14.34).

1. **The public `reason_text` starts with the option**: its terms beside the posted ones (due day, revision rounds, milestones, review days), hours, rate and price, and where the rate lies between the two limits (β), with how the limits move with the terms. The hours formula, the β derivation, the Fisher-only comparison and the rule follow. The limits themselves are still never named in it.
2. **A private breakdown**, `gigos_private.price_assessments.explanation` (JSON): each side's limit for these terms from its elicited RV and price-for-terms steps (ADR-0039), then the rate arithmetic. Example (offer 1 of that pair): "Worker's minimum €10.21/h = RV €10.50 − €0.29 (due 0.57 weeks later) + €0.00 (2 extra milestones). Hirer's maximum €19.64/h = RV €20.50 − €0.86 (due 0.57 weeks later) + €0.00 (0 extra revision rounds). Rate = €10.21 + 0.438 × (€19.64 − €10.21) = €14.34/h." The admin chart's tooltip shows it.

Prices, selections and documents are unchanged: only the texts and the new column. `test_pricing_service.py` and `scripts/e2e_check.py --phase 5` check that every breakdown matches the stored limits and the rate.
