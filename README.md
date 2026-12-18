# GIG-OS: thesis materials

The open materials of the master's thesis **Modernising Legacy Gig Platforms: A Neuro-Symbolic Market Protocol for Autonomous Smart Contract Negotiation** by Minh Nguyen, Aalto University, 2026.

GIG-OS is a market protocol for gig work:
- Consultant AIs take each side's preferences in an interview, so nobody writes a bid or an application.
- Jobs and workers are paired by stable matching (Gale–Shapley).
- Each pair gets up to three contract options, priced through a Fisher market and a Nash split.
- The agreed contract is signed and held in a smart-contract escrow on a public test network.

This repository holds the design records, the user interface flow and the evaluation results that the thesis refers to. **The prototype's source code and its data are not published.**

## Contents

| Folder | What | In the thesis |
|---|---|---|
| [`adr/`](adr/README.md) | The architecture decision records 0001–0070: problem, decision, alternatives and consequences (0030 and 0031 are proposals for future work). The index is [`adr/README.md`](adr/README.md) | Appendix (ADR list) |
| [`architecture/`](architecture/) | Pipeline data flow, inputs and outputs per phase, market rules, data dictionary, the schema of each phase, and requirements traceability | System design and implementation |
| [`schemas/`](schemas/) | The JSON Schemas of the pipeline's files and database columns | Implementation |
| [`ui/`](ui/) | The web prototype's user flow ([`user-flow.drawio`](ui/user-flow.drawio), opens in draw.io) and screenshots of its pages | Implementation |
| [`evaluation/`](evaluation/) | The evaluation results on dataset 2 | Evaluation |

### Evaluation results

All results are on **dataset 2**: 600 Upwork data jobs posted 7 Feb – 24 Mar 2024, and 132 Upwork data-science freelancers. Each figure is labelled with its source:
- **real:** read from the listing data;
- **mocked:** produced by a scripted interview;
- **SIMULATED:** produced by simulated delivery.

The results are aggregates for the whole run. No per-person limit, importance or hidden preference appears.

| Folder | What |
|---|---|
| [`evaluation/simulated/`](evaluation/simulated/) | The main run: the research questions with their answers ([`research_questions_20261207.md`](evaluation/simulated/research_questions_20261207.md)), every figure in JSON, the charts (PNG and PDF), and the dominated-share check |
| [`evaluation/on-chain/`](evaluation/on-chain/) | Pairs of the same round contracted and settled on Base Sepolia, with the gas measured from the chain's receipts |
| [`evaluation/seed-draws/`](evaluation/seed-draws/) | Robustness across five seeded draws of the market |
| [`evaluation/normalisation/`](evaluation/normalisation/) | A what-if test of the normalisation used to select the first offer |
| [`evaluation/scaling/`](evaluation/scaling/) | Computation time against market size |
| [`evaluation/llm-arm/`](evaluation/llm-arm/) | Interviews role-played and parsed by a language model (arm L), compared with the scripted interviews (arm S) |

## Data sources

- **Jobs (dataset 2):** "All Upwork Job Postings – Monthly Tracker" by asaniczka, Kaggle, <https://www.kaggle.com/datasets/asaniczka/all-jobs-on-upwork-200k-plus>. Licence: ODC Attribution License (ODC-By). The postings themselves are not redistributed here.
- **Workers:** public Upwork profiles of 132 data-science freelancers, used for research only. They are not redistributed here, and no worker is named in this repository.
- **Screenshots** show the prototype with demo data.

## Licence

The materials in this repository are licensed under the [Creative Commons Attribution-NonCommercial 4.0 International licence (CC BY-NC 4.0)](https://creativecommons.org/licenses/by-nc/4.0/). You may share and adapt them for non-commercial purposes, with attribution. Commercial use needs the author's permission. See [`LICENSE`](LICENSE).

## Citation

Minh Nguyen. *Modernising Legacy Gig Platforms: A Neuro-Symbolic Market Protocol for Autonomous Smart Contract Negotiation*. Master's thesis, Aalto University, 2026.
