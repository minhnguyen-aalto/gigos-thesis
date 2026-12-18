# Arms compared: S and L

- S: sqlite:results/d2-sqlite, latest epoch upwork-2024:1
- L: sqlite:results/d2-arm-l-10, latest epoch upwork-2024:1

## Headline figures

| Question | Figure | S | L |
|---|---|---|---|
| A1 | contracted / matched | 0.938 | 0.938 |
| A1 | delivered / matched | 0.901 | 0.938 |
| A3 | opposition with GIG-OS options | 0.398 | 0.396 |
| A7 | share of the optimum's surplus | 0.885 | 0.886 |
| A9 | worker's share of money (GIG-OS) | 0.548 | 0.549 |
| A13 | weight error, scripted (L1) | 0.132 | 0.132 |
| A13 | weight error, LLM (L1) | – | 0.209 |
| A13 | top aspect recovered, LLM | – | 0.550 |
| A13 | LLM parser within 1 point | – | 0.943 |
| A13 | keyword parser within 1 point | – | 0.471 |

## Answers

### A1 Funnel from match to payment

**S** (real): Of 81 matched pairs, 94 % were priced, 94 % signed a contract and 90 % were delivered; the rest stopped at no options found (5), abandoned (3).

**L** (real): Of 81 matched pairs, 94 % were priced, 94 % signed a contract and 94 % were delivered; the rest stopped at no options found (5).

### A2 Stability and equilibrium

**S** (real (elicited lists); mocked (hidden truth)): The 1 matchings had 0 blocking pairs on the elicited lists; under the hidden truth 0 of 1 were stable (partner agreement 95 %). The Fisher conditions held in 1 of 1 markets; the Fisher price alone would clear 46 % of the priced pairs, the Fisher-Nash rate 100 %: the equilibrium sets the split, not the price.

**L** (real (elicited lists); mocked (hidden truth)): The 1 matchings had 0 blocking pairs on the elicited lists; under the hidden truth 0 of 1 were stable (partner agreement 95 %). The Fisher conditions held in 1 of 1 markets; the Fisher price alone would clear 49 % of the priced pairs, the Fisher-Nash rate 100 %: the equilibrium sets the split, not the price.

### A3 Negotiation quality

**S** (mocked (enclave importances and limits); run-level aggregates only): Over 76 priced pairs, opposition falls from 0.71 with price as the only issue to 0.40 over the GIG-OS options; the chosen contract lies 0.46 from (1, 1), and 51 % of chosen contracts are dominated by another option.

**L** (mocked (enclave importances and limits); run-level aggregates only): Over 76 priced pairs, opposition falls from 0.71 with price as the only issue to 0.40 over the GIG-OS options; the chosen contract lies 0.46 from (1, 1), and 53 % of chosen contracts are dominated by another option.

### A4 Computation time per step

**S** (real (wall clock, 1 s resolution)): matching: up to 3 s for 732 seats (jobs + workers); options: up to 1 s for 81 pairs; pricing: up to 0 s for 76 pairs; contracting: up to 4 s for 304 offers, decisions and locks; delivery: up to 0 s for 674 ledger calls (wall clock, 1 s resolution).

**L** (real (wall clock, 1 s resolution)): matching: up to 5 s for 732 seats (jobs + workers); options: up to 0 s for 81 pairs; pricing: up to 1 s for 76 pairs; contracting: up to 4 s for 304 offers, decisions and locks; delivery: up to 0 s for 702 ledger calls (wall clock, 1 s resolution).

### A5 On-chain cost per contract

**S** (real (calls); measured / estimated gas per call; assumed prices (1 gwei, €3,000/ETH)): A contract's ledger calls use 1,501,605 gas (19 % of it estimated, not measured): €4.50 at 1 gwei and €3,000/ETH, €0.023 at 0.005 gwei.

**L** (real (calls); measured / estimated gas per call; assumed prices (1 gwei, €3,000/ETH)): A contract's ledger calls use 1,514,842 gas (20 % of it estimated, not measured): €4.54 at 1 gwei and €3,000/ETH, €0.023 at 0.005 gwei.

### A6 Where optimality is given up

**S** (mocked (elicited limits); real (options and selection)): Choosing the Kalai-Smorodinsky option gives up 3.7 % of the best clearing option's joint surplus on average; it is the best option for 39 of 75 pairs.

**L** (mocked (elicited limits); real (options and selection)): Choosing the Kalai-Smorodinsky option gives up 3.6 % of the best clearing option's joint surplus on average; it is the best option for 40 of 75 pairs.

### A7 Efficiency against the optimum

**S** (mocked (elicited limits); real (allocation and prices)): GIG-OS's priced pairs reach 89 % of the full-information optimum's money surplus (€107,731 of €121,711).

**L** (mocked (elicited limits); real (allocation and prices)): GIG-OS's priced pairs reach 89 % of the full-information optimum's money surplus (€107,783 of €121,695).

### A8 Against a legacy platform on the same data

**S** (mocked (elicited limits); model of a platform (benchmarks.py)): On the same market a price-only auction reaches 65 % and a fit-first auction 65 %, against GIG-OS's 89 %; the job gets its best-fitting worker in 93 % of GIG-OS contracts, 92 % and 96 % in the auctions.

**L** (mocked (elicited limits); model of a platform (benchmarks.py)): On the same market a price-only auction reaches 65 % and a fit-first auction 65 %, against GIG-OS's 89 %; the job gets its best-fitting worker in 93 % of GIG-OS contracts, 92 % and 96 % in the auctions.

### A9 Who gets the surplus

**S** (mocked (elicited limits and price-for-terms steps; importances; hidden truth); real (GIG-OS prices)): With price, deadline, revisions and milestones priced in, a GIG-OS contract leaves the worker €777 and the hirer €640 of surplus (55 % to the worker); in the price-only auction €694 and €334 (68 %), because 48 of 77 auction jobs had one bidder and paid the hirer's maximum. Against the posted terms at the same split, the options add 14 % to the joint surplus (worker +€94, hirer +€76 per contract; 55 % of it to the worker). In utility over all four issues the hirer gains 0.47 and the worker 0.38 from the posted terms at its own limit (0.47 and 0.39 with the hidden true importances). The rate's position in the chosen option's gap, 47 %, only restates the worker's bargaining power.

**L** (mocked (elicited limits and price-for-terms steps; importances; hidden truth); real (GIG-OS prices)): With price, deadline, revisions and milestones priced in, a GIG-OS contract leaves the worker €778 and the hirer €640 of surplus (55 % to the worker); in the price-only auction €693 and €334 (67 %), because 48 of 77 auction jobs had one bidder and paid the hirer's maximum. Against the posted terms at the same split, the options add 14 % to the joint surplus (worker +€94, hirer +€76 per contract; 55 % of it to the worker). In utility over all four issues the hirer gains 0.47 and the worker 0.38 from the posted terms at its own limit (0.47 and 0.38 with the hidden true importances). The rate's position in the chosen option's gap, 47 %, only restates the worker's bargaining power.

### A10 Transaction costs

**S** (real (contract prices); assumed fees (M's table, Nov 2026; $1 = €0.93, £1 = €1.16) and gas prices): On 76 contracts (mean €1,622) the legacy platforms' fees range from 9.6 % (PeoplePerHour) to 40.0 % (Toptal) of the price, against 0.28 % in gas for GIG-OS; GIG-OS instead locks the hirer's deposit (105 % of the price) and the worker's stake (2 %) while the contract runs.

**L** (real (contract prices); assumed fees (M's table, Nov 2026; $1 = €0.93, £1 = €1.16) and gas prices): On 76 contracts (mean €1,624) the legacy platforms' fees range from 9.6 % (PeoplePerHour) to 40.0 % (Toptal) of the price, against 0.28 % in gas for GIG-OS; GIG-OS instead locks the hirer's deposit (105 % of the price) and the worker's stake (2 %) while the contract runs.

### A11 Time to capital

**S** (SIMULATED (delivery plans, ADR-0055; MOCKED per-worker risk); real ledger rules): A worker is paid a median of 3 days after submitting a milestone (mean 4.0); a contract is final a median of 22.0 days after signing. Payments were released by arbiter 1, hirer 157, oracle 61, timeout 6.

**L** (SIMULATED (delivery plans, ADR-0055; MOCKED per-worker risk); real ledger rules): A worker is paid a median of 3 days after submitting a milestone (mean 4.3); a contract is final a median of 22.5 days after signing. Payments were released by arbiter 4, hirer 156, oracle 57, timeout 11.

### A12 Access and reliability

**S** (SIMULATED (delivery plans, ADR-0055; MOCKED per-worker risk) (delivery outcomes); real (contracts, records, decisions)): Of 76 final contracts, 1 disputed, 32 late, 40 on time, 3 slashed (5 % failed). Among the 60 contracted workers the Gini of earnings is 0.43; newcomers' share by round: 100 %.

**L** (SIMULATED (delivery plans, ADR-0055; MOCKED per-worker risk) (delivery outcomes); real (contracts, records, decisions)): Of 76 final contracts, 4 disputed, 32 late, 40 on time (5 % failed). Among the 60 contracted workers the Gini of earnings is 0.43; newcomers' share by round: 100 %.

### A13 Elicitation by the Consultant AI

**S** (SIMULATED (synthetic personas with a hidden truth)): Interviews recover the hidden importances as follows: scripted (732 seats): weights off by 0.13 (L1) from the hidden truth, top aspect recovered for 85 %.

**L** (SIMULATED (synthetic personas; LLM persona and parser: gemma4:31b)): Interviews recover the hidden importances as follows: scripted (712 seats): weights off by 0.13 (L1) from the hidden truth, top aspect recovered for 85 %; LLM (20 seats): weights off by 0.21 (L1) from the hidden truth, top aspect recovered for 55 %. On the LLM persona's 174 free-text answers the LLM parser is within one point of the true rating for 94 %, the keyword parser for 47 % (no reading at all for 32 %); 0 % of answers failed to parse after repairs. The model (gemma4:31b) took 17.4 calls and 11,967 tokens per seat, 41,641 ms per call.
