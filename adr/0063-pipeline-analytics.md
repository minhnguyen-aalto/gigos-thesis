# ADR-0063: Pipeline analytics answer the research questions from the database, labelled and charted

- **Status:** Accepted (built, Phase 8 steps 1–6).
- **Code:**
  - `pipeline_analytics/`:
    - `questions.py` (A1–A12);
    - `benchmark.py` (optimum and auctions on a pricing run's frozen market);
    - `assumptions.py` (gas per call, the five platforms' fees, prices);
    - `charts.py` (C1–C12);
    - `narrative.py` (one answer sentence per question);
    - `report.py`, `review.py`;
  - `python3 -m pipeline_analytics report`;
  - `test_pipeline_analytics.py`.
- **Date:** 2026-11-12
- **Decided by:** M (Phase 8 plan, `phase8-analytics-plan.md`):
  - Q1, Q3, Q4, Q5 as proposed;
  - Q2 replaced by M's fee table, with Jobbers.io left out;
  - Q6, charts, added by M.

## Context

- **What existed.** `matching_service/matching_analytics.py` answers ten questions about the matching step. The thesis's research question and its two sub-questions were answered only by the file runner on synthetic markets (`requirements-traceability.md` §1). Nothing computed them from the database path (Phases 1–7 and MAPE-K).
- **What comes next.** M will later run the escrow's finite-state machine on the Sepolia test network. Figures must then come from real calls where they exist, and carry no "SIMULATED" label where nothing was simulated.

## Decision

1. **Twelve questions, grouped by the research question:**
   - the main question: A1 funnel, A2 stability and equilibrium, A3 opposition;
   - sub-question 1: A4 computation time, A5 on-chain cost, A6 price of the balanced option;
   - sub-question 2: A7 efficiency against the optimum, A8 the same market under a price-only and a fit-first auction, A9 the worker's share of the gap, A10 fees of five platforms against gas, A11 time to capital, A12 access and reliability.
2. **Read-only and stage-aware.** Each question computes from the stages the database holds, or says `not_yet`. A pricing document from before the frozen-market format (ADR-0044) is left out, with a note.
3. **Every figure carries a label.**
   - `real` = recorded runs.
   - `mocked` = elicited limits, importances or the hidden truth.
   - `SIMULATED` = delivery outcomes.
   - `assumed` = prices on the command line.
4. **The ledger decides the delivery label** (`questions.ledgers`, `delivery_label`).
   - The database's own ledger is `simulated` (ADR-0050), and its delivery is SIMULATED (ADR-0055).
   - Calls recorded under a chain's name (for example `sepolia`) are labelled as real calls on that chain.
   - If `gigos.chain_transactions` carries a `gas_used` value for every call, A5 uses the chain's own gas and drops the per-call measurements and estimates. That is the contract for M's Sepolia run: record each transaction's receipt gas with the call.
5. **Assumed prices are options and are printed with each figure.**
   - The gas and price options are `--gas-gwei`, `--gas-gwei-low`, `--eth-eur`, `--usd-eur` and `--gbp-eur`.
   - Platform fees come from M's table (November 2026), both sides, without hidden frictions.
   - Gas per call is measured (ADR-0021) where the Solidity escrow has the call, and estimated otherwise (marked).
6. **Privacy.**
   - Private values appear only as run-level aggregates; charts show totals and bins.
   - No party id appears in the output (tested).
   - The report is for the evaluator's machine; the API does not serve it.
7. **Outputs.** All go to `rawdata/processed/analytics/` by default:
   - `analytics_YYYYMMDD.json`;
   - `charts/C*.png` (300 dpi) and `.pdf`;
   - `analytics_review_YYYYMMDD.xlsx`, with an overview and one sheet per question including its chart;
   - `research_questions_YYYYMMDD.md`, which gives each question its answer sentence, figures, label and chart.

## Results

On a copy of `baseline:5`, contracting and SIMULATED delivery were run on the copy. The full report is in the project doc `phase8-analytics-report.md`.

**Main question**

| Question | Result |
|---|---|
| A1 funnel | 85 matched → 95 % priced and contracted → 92 % delivered |
| A2 stability and equilibrium | 0 blocking pairs on the elicited lists; 8 of 10 matchings stable under the hidden truth. The Fisher price alone clears 44 % of pairs, Fisher–Nash 100 % |
| A3 opposition | 0.71 with price only, 0.41 over GIG-OS options |

**Sub-question 1**

| Question | Result |
|---|---|
| A5 on-chain cost | 1.49 M gas per contract (21 % estimated): €4.48 at 1 gwei and €3,000/ETH |
| A6 price of the balanced option | the KS option gives up 8 % of the best option's joint surplus |

**Sub-question 2**

| Question | Result |
|---|---|
| A7–A8 efficiency | GIG-OS 77 % of the optimum, price-only auction 75 %, fit-first auction 71 % |
| A9 who gets the surplus (revised, see the amendment) | worker €264 and hirer €220 per GIG-OS contract (54 % to the worker), auction 70 %; the options add 16 % to the joint surplus |
| A10 fees against gas | legacy fees 11.3 % (PeoplePerHour) to 40 % (Toptal), against 0.48 % in gas |
| A11 time to capital (SIMULATED) | median 3 days from submission to payment |
| A12 outcomes (SIMULATED) | 12 % of contracts failed (slashed or disputed) |

## Amendment (2026-11-12, with M): A9 for multi-attribute contracts

- **Why.** The first A9 reported (rate − floor) / (ceiling − floor) on the chosen option, 49 %.
  - Under the Fisher–Nash rule this is the worker's bargaining power by construction.
  - It also ignores that the options change the size of the gap.
  - The options' utilities (`price_assessments`) are scaled over each pair's shortlist, so they cannot be compared across pairs.
- **Decision.** A9 now reports three things (`benchmark.multi_attribute`, aggregated; per-pair detail stays internal):
  1. **Each side's money-equivalent surplus on the chosen contract (the headline).** The worker gets (rate − floor) × hours and the hirer (ceiling − rate) × hours. The limits carry each side's price-for-terms steps, so deadline, revisions and milestones are priced in. This is compared with the price-only and fit-first auctions on the posted terms.
  2. **The value the options create, and its split.** Each side's surplus on the chosen option, minus its surplus on the posted terms at the same split.
  3. **Each side's utility gain over all four issues.** The gain runs from the posted terms at its own limit to the chosen contract. The issues are scaled over the posted terms and the options and weighted by the side's importances, so the gain lies in [−1, 1]. It is computed with the elicited importances and with the hidden true ones of the synthetic personas (`seat_private.synthetic_truth`, mocked).
  - The old figure is kept as `price_position_in_gap`, with that caveat.
- **Results (copy of `baseline:5`):**
  - **Money split.** A GIG-OS contract leaves the worker €264 and the hirer €220 (54 % to the worker). The price-only auction gives €294 and €127 (70 %), because 56 of 82 auction jobs had a single bidder and paid the hirer's maximum.
  - **Value created.** Against the posted terms, the options add 16 % to the joint surplus (worker +€34, hirer +€32 per contract; 52 % of the added value to the worker). For 7 of 73 pairs the posted terms had no deal at all.
  - **Utility over all four issues.** The hirer gains 0.45 and the worker 0.36 (0.46 and 0.38 with the true importances). The money split is about even, but the non-price terms favour the hirer.
  - **Inconsistent answers.** For 2 workers (3 with the true importances), the importances rate the chosen contract below the posted terms at their own limit, which their price-for-terms answers did not. The two are elicited separately.

## Consequences

- The evaluation chapter can quote the database path's own figures, each labelled, next to the file runner's synthetic results.
- **For the Sepolia run:**
  - record the receipt's gas with each call, so A5 becomes measured;
  - use the chain's name as the ledger, so A11 and A12 stop being labelled SIMULATED;
  - the bond calls' gas estimates disappear once `GigosBond.sol` runs there.
- Open: A4 has one-second resolution; `scripts/measure_scaling.py` remains the source for scaling.

## Amendment (2026-11-12, ADR-0064 and ADR-0065)

- **ADR-0064 (a real chain):**
  - gas top-ups and token approvals count as test scaffolding;
  - A5 reports the fee actually paid when every call has a receipt, and says when the gas is all measured;
  - a ledger named `rehearsal` is labelled SIMULATED;
  - on a real chain, the delivery label names who chose the steps (the demonstration plan or the SIMULATED plan);
  - A12 counts a round from one matching run to the next, so a round contracted in batches stays one round.
- **ADR-0065: a thirteenth question, A13 "Elicitation by the Consultant AI".**
  - By who answered (scripted or LLM persona): the L1 error of the elicited weights against the hidden importances, the share of seats whose top aspect was recovered, the contract-preference error, and turns.
  - On the LLM persona's free text: the LLM parser against the keyword parser on the same text, within one point of the noise-free true rating; parse failures and repairs; the model's calls, tokens and latency.
  - It is answered right after elicitation, before any other question.
  - Grouped as "Neuro side: the Consultant AI's interview".
  - `python3 -m pipeline_analytics compare A B` puts two arms' reports side by side.

## Amendment (2026-12-05): A14 contract values

M asked for the contracts themselves, not only round totals, at the contracted status (as signed; delivery and payouts are not read). A14 reads every signed contract with its job and worker:
- **Rates.** The agreed rate against the job's posted rate and against the worker's stated rate: below, equal or above. Equal means within €0.01 per hour (M). Also the gap to the posted rate in euros and percent.
- **Surplus.** Each side's surplus at its elicited limit for the contracted terms (price-for-terms steps included): how many contracts are positive, zero or negative, and quartiles in euros. Each side's share of the pair's surplus, with a histogram in tenths. Private limits appear only as counts and quartiles; the rows carry public values only.
- **Between the public rates.** How many agreed rates lie between the worker's stated and the job's posted rate, above the posted, below the stated, or in a pair whose stated rate is above the posted.
- **Per worker.** Contracts, contract value and mean rate against the stated rate; how many workers got one, two, or three or more contracts, and how many of the round's workers with an acceptable job got none.
- **Chart C13.** Per contract, the agreed rate on a bar from the stated to the posted rate (sorted by the posted rate); and the two shares' histograms.

The means agree with A9 (each side's surplus per contract and the worker's share). Tests: `test_pipeline_analytics.py` (`test_a14_*`).

