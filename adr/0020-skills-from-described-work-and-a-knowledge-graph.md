# ADR-0020: The Consultant AI reads skills from described work; a knowledge graph records how each skill claim is backed

- **Status:** Accepted
- **Date:** 2026-10-26
- **Decided by:** M (skills from descriptions, so workers never write applications or bids; a
  knowledge graph for skills verified through delivery history and soulbound credentials;
  keep `ontology.json` and link it to ESCO)
- **Code:** `skills.py` (`SkillCatalog`, `KeywordSkillExtractor`, `LLMSkillExtractor`,
  `parse_entries`, `confirm`), `llm_elicitation_enclave_v3.py` (`elicit_skills`, in
  `interactive_setup`), `knowledge_graph.py` (`KnowledgeGraph`), `gigos_market_runner.py`
  (`collect` and `deliver` write `knowledge_graph.json`; `knowledge`), `scripts/map_esco.py`,
  `matching-engine/config/ontology.json` (labels, categories, `esco`), `scripts/score_parsers.py`
  (`--skills`); tests `test_skills.py`, `test_knowledge_graph.py`, `test_map_esco.py`,
  `test_score_parsers.py`

## Context

GIG-OS already removes bidding: a worker's Consultant AI ranks jobs and the matching engine
pairs people. But a worker still typed a list of skill names, and a hirer typed required skills
next to a job description that the LLM read without any check against the ontology. Self-listed
skills are cheap talk (the README's over-claiming risk), and nothing tied a skill to work that was
actually delivered. The design's Knowledge Graph and Verifiable-Credential Minter had no data
model connecting them, and the skill ontology (29 skills, no labels) did not cover design,
writing or AI-training work, nor any public taxonomy a real service could use.

## Decision

1. **Skills come from a description of work.** A worker describes one or two recent projects; a
   hirer describes the job. The local model (or, without one, a keyword baseline) proposes
   skills **from the ontology only**, each with a level (1-5) and a quote from the text. A claim
   whose skill is not in the catalog, or whose quote is not in the text, is dropped; things the
   model recognises as skills but the catalog lacks are kept, marked unrecognised.
2. **The person confirms.** The Consultant AI shows the proposal with the words each skill came
   from; Enter accepts, or the person types the list (`name` or `name:level`). Nothing an LLM
   reads enters the market unconfirmed. The quotes stay in the enclave's private state.
3. **Three tiers of backing.** `stated` (listed), `evidenced` (read from described work and
   kept by the person), `verified` (a GIG-OS contract that required the skill was delivered,
   RESOLVED without a dispute, and the escrow minted the worker a soulbound credential). A
   delivered contract verifies every skill the job required, listed by the worker or not: the
   hirer, or the oracle, accepted work that needed it. A dispute or a SLASHED escrow counts
   against those skills.
4. **The knowledge graph is off chain.** People (pseudonymous ids), skills (with labels and
   ESCO links), contracts (by docHash), claims with their tier and source, and contract
   outcomes, in one JSON file per market. The credential stays minimal (docHash only): a public,
   permanent list of someone's skills would conflict with the right to erasure, while the graph
   can be corrected. Per skill it reports an evidence score (1 + delivered) / (2 + delivered +
   failed), a placeholder prior for the MAPE-K loop to calibrate. The graph is that loop's
   Knowledge.
5. **The ontology stays the skill list for the thesis, linked to ESCO.** 13 skills added
   (spreadsheets, data visualisation, image and text annotation, AI model evaluation, UX, web
   and graphic design, WordPress, video editing, copywriting, translation, testing) with two
   categories (design, writing), labels for every skill, and an `esco` section. ESCO links are
   chosen by a person with `scripts/map_esco.py` (the API is not reachable from the build
   environment, and a person checks every link anyway); importing the whole taxonomy is the path
   to a real service, not part of the thesis.
6. **Measured on people.** The human test set ends each role with a skill item: a description
   and the skills the person ticks. `score_parsers.py --skills` scores both extractors by
   precision, recall and F1 against the ticks; "Other" ticks measure the catalog's gaps.
   (Update, 2026-11-06: the survey shows 22 skills of its domains, not the whole catalog, plus
   "Other (please name)"; an extracted skill counts as the listed skill it is or implies, one off
   the list is reported apart, and the named "Other" skills are listed with whether the catalog
   knows them. See `docs/evaluation/human-parser-test-set.md`.)

## Consequences

- Workers never write an application, an offer or a bid; the matching engine still receives
  only the public skill list, now made of ontology ids.
- In a synthetic run (8 x 8, seed 3) the graph holds 25 stated claims from the listings and 15
  verified claims from 6 delivered contracts. Verification there follows the delivery
  simulation's assumptions, not real work quality.
- Levels are proposed by the model and confirmed by the person but not yet used in matching,
  and not checked against ground truth (the survey asks only which skills, not which level).
- The tier weights in matching, graded relatedness learned from outcomes, and ESCO import are
  future work, part of the MAPE-K loop.
- The engine's 112 tests and the runner's behaviour on the synthetic vocabulary are unchanged:
  the new ontology keys are ignored by the matching engine's loader.
