# ADR-0002: The LLM works only at the language boundary

- **Status:** Accepted. The diagram change at the end is a follow-up that is still open.
- **Date:** 2026-10-17
- **Decided by:** M
- **Code:** `llm_elicitation_enclave_v3.py` (`LLMAnswerParser`, `KeywordAnswerParser`,
  `LLMPersonaRespondent`, `suggest_skills`)

## Context

Both L3 diagrams contain a "Diffusion Clarifying-Q Engine" citing Montazeralghaem (2025).
Implementing a diffusion-based question generator is a research project in its own right.
Without some LLM, however, the consultant is a questionnaire, and the "neural" half of the
neuro-symbolic claim has nothing to rest on in this layer.

## Decision

Use the LLM only where it translates between human language and the symbolic core. Nothing the
LLM produces decides an outcome directly.

1. **Answer parsing.** A free-text answer is mapped to importance ratings for one or more aspects,
   as JSON. The schema is `{"ratings": [{"aspect", "rating" 1–5, "evidence"}]}`; an empty list
   means "no usable evidence". Invalid replies are sent back to the model with the validator's
   error messages, at most 3 attempts in total (a bounded ReAct-style repair loop). The user sees
   the interpretation and can reject it and give a number instead.
2. **Intent structuring.** A hirer's job description is turned into suggested required skills,
   which the hirer confirms or edits.
3. **Synthetic personas.** For evaluation, an LLM role-plays a persona with hidden priorities. Its
   free-text answers go through the same parser.

A keyword parser is kept as the offline baseline and as the comparison point for the LLM parser.
Clarifying questions still come from templates; the LLM does not generate them.

## Consequences

- The Beta belief, the weights, the hard constraints, the acceptability test and the ranking
  remain deterministic and auditable.
- The difference between scripted personas (no LLM) and LLM personas (free text in, parsed out)
  measures what free-text parsing costs or gains, rather than assuming it.
- Parser reliability is measured: parse failures are counted per turn and reported.
- **Open follow-up:** both L3 diagrams still say "Diffusion Clarifying-Q Engine". Either relabel
  the box (for example "LLM Clarifying-Q Engine") and present diffusion-based questioning as
  related or future work, or implement it. As things stand, the diagrams claim a component the
  code does not have.
- Untested with a real model so far. The HTTP path, JSON-mode fallback and repair loop were
  exercised against a stand-in server only. The first run with `gemma4:31b` will also be the first
  test of how that model handles the prompts.
