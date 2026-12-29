# Concepts

Design concepts for features that are not built yet (or not built the way the concept describes). A concept
records the background, the reasons, the decisions, the alternatives that were weighed, the software architecture
and the history, so that later work does not have to rediscover them.

## Structure

```
docs/concept/
  README.md                  this index
  concept_template.md        the template every concept starts from
  <topic>/
    Concept<Topic>.md        the concept (English)
    images/                  mockups and screenshots, named NN-short-name.png
    analysis/                scripts and data behind numbers in the concept
    reviews/                 raw review reports, named YYYY-MM-DD-<reviewer>.md
```

## Rules

- Copy [`concept_template.md`](concept_template.md) to `docs/concept/<topic>/Concept<Topic>.md` and fill every section.
- Write in English. Keep "Status", "Created", "Last updated" and the History table current.
- A concept starts as **Draft**. A concept is not a specification and does not mean the work is scheduled.
- Decisions are never rewritten: add a new row that supersedes the old one.
- Diagrams are code. GitHub renders Mermaid in Markdown. PlantUML is not rendered by GitHub; commit the rendered
  SVG next to the `.puml` source if you use it.

## Concepts

| Concept | Status | Created | Last updated | Implementation |
|---|---|---|---|---|
| [Territory and borders](borders/ConceptBorder.md) | Implemented, tuning open | 2026-12-20 | 2026-12-20 | Merged 2026-12-20 (section 16.6 of the concept); follow-ups open |
| [Scenario engine](scenario_engine/ConceptScenarioEngine.md) | In progress | 2026-12-19 | 2026-12-20 | Go given 2026-12-20; stage 0 (tests and CI) done, stage 1 next |
| [Europe scenarios: start borders (handover note)](europe_borders/ConceptEuropeBorders.md) | Draft (quick and dirty) | 2026-12-20 | 2026-12-20 | Not planned |
| [Online multiplayer](multiplayer/ConceptMultiplayer.md) | Draft | 2026-12-20 | 2026-12-20 | Not planned yet (no Go) |
| [Arsenal and research extension](arsenal/ConceptArsenal.md): counter units, stealth, cyber warfare, the complete Digital Age (era VI), AGI and the research victory, a historic unit ladder for the scenarios | Accepted | 2026-12-20 | 2026-12-21 | Pre-approved by the owner on 2026-12-20/21 for autonomous implementation, stages 0 to 16 (section 16) |
| [Campaign mode](campaign/ConceptCampaign.md): 20 missions in two chapters, objectives on top of the scenario engine | Accepted | 2026-12-23 | 2026-12-24 | Approved; its Caesar chapter is superseded by the campaign of lives |
| [Campaign of lives](campaign_lives/ConceptCampaignLives.md): ten chapters, each a commander's life with a great battle in three acts; orders for computer sides | Accepted | 2026-12-25 | 2026-12-25 | Go given 2026-12-25, building |
| [Capital rule: losing the capital](capital/ConceptCapital.md) | Implemented | 2026-12-24 | 2026-12-24 | Built 2026-12-24 (computer-game figures in section 21.3) |
| [Map editor](map_editor/ConceptMapEditor.md): draw or shape your own map and play a free game on it; three screen flows to choose from | Accepted | 2026-12-24 | 2026-12-24 | Go given 2026-12-24 (flow 2), not built yet |
| [Local LLM opponent](llm_opponent/ConceptLlmOpponent.md): a small on-device language model as another kind of opponent, set up as an optional model download | Draft | 2026-12-25 | 2026-12-25 | Not planned (no Go yet) |
| [Storage limit and warehouses](storage/ConceptStorage.md): a limit on wood, stone, iron and food by era, raised by warehouses | Draft | 2026-12-24 | 2026-12-25 | Topic for 2027; not approved (no Go) |
| [UI crawler](ui_crawler/ConceptUiCrawler.md): an end-to-end test that taps through the app by itself, in a workflow of its own | Draft | 2026-12-24 | 2026-12-24 | Not built (no Go yet); prototype in `analysis/` |
| [Air force with home bases](air_bases/ConceptAirBases.md): aircraft stand on an airfield or carrier and fly one order per round within a radius; air defence fires on approach | Implemented | 2026-12-26 | 2026-12-27 | Built 2026-12-27, stages 1 to 5 (section 16 of the concept) |
| [One computer player for everything (central AI)](central_ai/ConceptCentralAi.md): the AI of the free game also plays the campaign, told by short orders; its code becomes a package with checked layers | In progress | 2026-12-28 | 2026-12-29 | Stage 0 merged, Go given; see [progress](central_ai/progress.md) |
