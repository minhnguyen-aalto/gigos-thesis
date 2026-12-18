# ADR-0065: The Consultant AI's interviews run with a real language model on the database path, in a separate experimental arm

- **Status:** Accepted (built: Phase 10 step 10.1). The real-model runs (M's Mac, Aalto Triton) are pending.
- **Date:** 2026-11-12
- **Decided by:** M (Phase 10 plan, `phase10-neuro-symbolic-plan.md`):
  - the Consultant AI comes first (it is where language becomes the symbols the core runs on);
  - two arms in separate databases;
  - arm L's interviews on Aalto Triton, with a pilot and a fallback on the Mac.
- **Code:**
  - `elicitation_mock/llm.py`: `spec`, `sampled`, `RecordedBackend`, `ReplayRespondent`, `recorded`, `interview_llm`, `interviews`, `check_url`;
  - `elicitation_mock/common.py`: the run id and `settings_json` carry the respondent; dialogue rows;
  - `elicitation_mock/hirers.py`, `workers.py`: the LLM interviews before scoring; `--respondent`, `--llm`, `--llm-url`, `--llm-sample`, `--llm-concurrency`, `--llm-cache`, `--llm-allow-remote`;
  - `elicitation_mock/config.py`;
  - `llm_elicitation_enclave_v3.py`: the dialogue history keeps `parse_failed`;
  - tables `gigos_private.llm_calls` (new) and `gigos_private.elicitation_dialogue` (`ratings`, `parse_attempts`, `parse_failed`);
  - `pipeline_analytics`: A13 (`a13_elicitation`), `compare`;
  - `scripts/arm.py`, `scripts/standin_llm.py`, `scripts/triton/elicit_arm_l.sbatch`;
  - `test_llm_elicitation.py`.

## Context

- **The design** (C4 L2b v6.2): each person's Consultant AI is an «LLM agent · secure enclave» that interviews the person and evaluates the MESOs and the SLA locally.
- **What was built.** The interview engine is real code (`ElicitationDialogue`, Beta beliefs, the contract-preference block, scoring, BATNA, signing, ADR-0001 and ADR-0028). Its LLM parts (`LLMPersonaRespondent`, `LLMAnswerParser`, `OpenAICompatBackend`) had been tested only against a stand-in server. On the database path every answer was scripted (`ScriptedRespondent`, ADR-0033).
- **The gap.** The thesis's technical gap is the hybrid of LLM-driven agents with deterministic execution on chain, and its neural side had no evidence from the end-to-end pipeline.

## Decision

1. **Swap the respondent, keep the enclave.**
   - For the sampled seats, the scripted respondent is replaced by the enclave's own `LLMPersonaRespondent`. It role-plays the seat's hidden truth in free text and is told only its public listing, never a limit or a price.
   - `LLMAnswerParser` reads each answer, with validation and a repair loop of at most 3 attempts. A failed parse skips the answer, and the belief stays where it was.
   - The interview block and the contract block both use it.
   - Everything downstream is unchanged: beliefs, weights, scoring, lists, signatures.
   - The RV and price-for-terms answers stay scripted (ADR-0039). An LLM version of the RV question is later work.
2. **An LLM-interviewed run is its own run.**
   - The respondent (model, prompt version, persona temperature, sample) enters the run id and `elicitation_runs.settings_json`.
   - `seat_private.elicitation_source` is `llm-persona:<model>`.
   - A scripted run's id is unchanged.
3. **Two arms, two databases, the same inputs.**
   - Arm S (scripted) and arm L (LLM) are built from the same processed data and seed, so every seat has the same hidden truth in both.
   - In arm L only the sampled seats' respondent differs. The other seats answer exactly as in arm S, so the comparison is paired.
   - LLM data is **not** added to the working database: epochs share market state (engagements, committed hours, closed jobs, cooldowns), which would mix the model's effect with earlier epochs.
   - `scripts/arm.py` builds an arm end to end. `pipeline_analytics compare` puts two reports side by side.
4. **Recorded, replayable, resumable.**
   - **Calls:** every model call is a `llm_calls` row: component (persona or parser), model, SHA-256 of the prompt and the reply (no text), tokens and latency.
   - **Dialogue:** `elicitation_dialogue` keeps the free text, all ratings the parser read (`ratings`), the attempts and whether the parse failed.
   - **Resume:** a finished interview is appended to a JSON-lines cache, so an interrupted run continues without repeating seats.
   - **Concurrency:** interviews run in parallel threads; the database is written once, in seat order. The same replies give the same result at any concurrency.
   - **Returning round (ADR-0059):** it **replays** a seat's recorded answers (`ReplayRespondent`) instead of calling the model again, so the round is reproducible.
5. **Local inference only (ADR-0003).**
   - The model server must be local: Ollama on the Mac, or vLLM on `localhost` inside the same Slurm job on an Aalto Triton GPU node (`scripts/triton/elicit_arm_l.sbatch`).
   - A remote URL is refused unless `--llm-allow-remote` is given.
   - Triton is evaluation infrastructure for running many synthetic people quickly, not the production enclave: in the design the Consultant AI runs on the person's own device.
6. **Measured (A13, "Elicitation by the Consultant AI"):**
   - per source (scripted or LLM): the L1 error of the elicited weights against the normalised hidden importances; the share of seats whose most important aspect was recovered; the error of the contract-preference importances; turns;
   - on the LLM persona's free text: the LLM parser and the **keyword parser on the same text**, each scored by whether it lands within one point of the noise-free true rating; the keyword parser's "no reading" share; parse failures and repairs;
   - the model's cost: calls and tokens per seat, latency.
   - Label: SIMULATED (synthetic personas; model named).

## Consequences

- **What the comparison can show.** The neural translation step (language → ratings) and its effect on the whole pipeline (matching, prices, contracts, chain) are measured against a scripted baseline on identical markets. The keyword parser on the same free text isolates the parser from the persona.
- **What it cannot show.** The personas are synthetic: an LLM playing a hidden truth is not a person. Agreement with real people is the human test set (`scripts/score_parsers.py --llm`), which stays on the Mac (personal data).
- **Model differences.** Ollama on the Mac serves quantized models; vLLM on Triton serves full precision. The plan includes a 20–30-seat check that the two agree before the Triton results stand for a model that runs on a person's device.
- **MAPE-K.**
  - The κ gate's held-out markets still use scripted answers. Calibrate their noise to arm L's measured error before the gate decides for an LLM-elicited market.
  - The model and prompt version become an adaptive parameter: pinned, recorded, changed only between rounds.
  - The LLM's own decisions are never fed back as learning signals.
- **PEA-T: unchanged.** The model never touches the chain, and every signature is still made by the party's key after the symbolic checks.
- **Next:**
  - 10.2: the Consultant AI's LLM evaluation of offers and SLAs, with the rule as guard;
  - 10.3: the LLM proposer in the option step, reported as robustness only.
