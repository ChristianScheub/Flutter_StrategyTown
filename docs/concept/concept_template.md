# <Concept title>

<!--
HOW TO USE THIS TEMPLATE
1. Copy this file to docs/concept/<topic>/Concept<Topic>.md (for example docs/concept/borders/ConceptBorder.md).
   Put images in docs/concept/<topic>/images/, scripts behind numbers in docs/concept/<topic>/analysis/ and raw
   review reports in docs/concept/<topic>/reviews/ (named YYYY-MM-DD-<reviewer>.md).
2. Fill every section. If a section does not apply, keep the heading and write "Not applicable" with a reason.
   Do not delete, rename, renumber or reorder sections: the same structure in every concept is the point.
3. Write in English.

HOW TO KEEP A CONCEPT ORDERLY (lessons from a concept that grew chaotic)
- One place for each kind of content. Decisions only in section 9. Alternatives only in section 10. Reviews only in
  section 18. Versions only in section 19 (History): no version numbers in the title, no "v6.4".
- Never interleave voices. No "my verdict" or "the reviewer said" in the middle of the concept. A reviewer's finding
  goes to the Review log with its resolution. A changed decision becomes a new row in section 9.
- Never rewrite history. Add a new decision, ADR or history row. Mark the old one as superseded.
- State facts with a date and a place ("checked in rules/city_area.dart on 2026-12-20"). Say what was NOT verified.
- Mark every number that is only a starting point with "(proposal)".
- Link instead of copying. Long calculations and raw data go to the Appendix or to analysis/.
- Everything the concept needs to be understood must be in the file: a reader who was not in the discussion must be
  able to follow it, including the reasons and the alternatives that were rejected.
- A concept is not a specification and not a schedule. Nothing is built before an explicit "Go" (section 16).
- Diagrams are code. GitHub renders Mermaid natively (```mermaid). PlantUML is NOT rendered by GitHub: if you prefer
  PlantUML, keep the .puml source in a diagrams/ folder and commit the rendered SVG next to it.
- Keep "Last updated" and the History table current in every change to this file.
-->

> **Status banner** (keep exactly one line, delete the others)
> **DRAFT**: this is a concept, not a specification. Nothing described here is implemented.
> <!-- PROPOSED / ACCEPTED / IN PROGRESS / IMPLEMENTED / SUPERSEDED by <link> / REJECTED -->

| | |
|---|---|
| **Status** | Draft <!-- Draft, Proposed, Accepted, In progress, Implemented, Superseded, Rejected --> |
| **Created** | YYYY-MM-DD |
| **Last updated** | YYYY-MM-DD |
| **Implementation** | <not planned / earliest YYYY / planned for release X / done in PR link> |
| **Scope** | <free game, scenario, backend, UI, ...> |
| **Related** | <other concepts, issues, pull requests, docs> |

## Table of contents

1. [Summary](#1-summary)
2. [Background and motivation](#2-background-and-motivation)
3. [Goals, non-goals, constraints and principles](#3-goals-non-goals-constraints-and-principles)
4. [Requirements](#4-requirements)
5. [Glossary](#5-glossary)
6. [The concept](#6-the-concept)
7. [Visuals: mockups and screenshots](#7-visuals-mockups-and-screenshots)
8. [Where the content of this document lives](#8-where-the-content-of-this-document-lives)
9. [Design decisions](#9-design-decisions)
10. [Alternatives considered](#10-alternatives-considered)
11. [Software architecture](#11-software-architecture)
12. [UML and other diagrams](#12-uml-and-other-diagrams)
13. [Impact analysis](#13-impact-analysis)
14. [Risks and mitigations](#14-risks-and-mitigations)
15. [Open questions](#15-open-questions)
16. [Implementation plan](#16-implementation-plan)
17. [Test and validation plan](#17-test-and-validation-plan)
18. [Review log](#18-review-log)
19. [History](#19-history)
20. [References](#20-references)
21. [Appendix](#21-appendix)

## 1. Summary

### 1.1 In short

<!-- 5 to 10 lines. What is proposed, for whom, why, and what it costs. A reader who stops here must still
understand the concept. -->

### 1.2 In plain words

<!-- The basic idea without jargon, as you would explain it to a new team member in two minutes. One or two short
paragraphs and, if it helps, the one picture that carries the idea. -->

## 2. Background and motivation

### 2.1 Current state

<!-- What exists today, with links to the code (file paths, and line numbers where useful). Facts only, each with
the date it was checked. Say what was measured and what was only read. -->

| Piece | Where | What it does today |
|---|---|---|
| | | |

### 2.2 Problem

<!-- What is missing or wrong, who feels it, and how it shows up in play or in the code. -->

### 2.3 Why now

<!-- Trigger, dependencies, timing. -->

## 3. Goals, non-goals, constraints and principles

**Goals**

- 

**Non-goals** (explicitly out of scope, so nobody has to ask)

- 

**Hard constraints** (things that must stay true; each with its source: a decision, a rule of the repository, a platform limit)

| ID | Constraint | Source |
|---|---|---|
| C-01 | | |

**Guiding principles** (the few rules that keep the design coherent when details change; testable where possible)

1. 

## 4. Requirements

<!-- Short, testable statements with stable IDs. Mark priority: MUST, SHOULD, MAY. -->

| ID | Requirement | Priority | Source / decision |
|---|---|---|---|
| R-01 | | MUST | |

Non-functional requirements (determinism, performance, compatibility with saves, web build, accessibility):

| ID | Requirement | Priority |
|---|---|---|
| N-01 | | |

## 5. Glossary

| Term | Meaning in this concept |
|---|---|
| | |

## 6. The concept

<!-- The proposal itself: rules, numbers, data, flows, UI behaviour. Use tables for numbers and rule matrices.
Mark every number that is only a starting point with "(proposal)". -->

### 6.1 Overview

### 6.2 Rules

### 6.3 Numbers and tuning values

### 6.4 User interface and interaction

### 6.5 Computer players and AI behaviour

### 6.6 Special cases and edge cases

### 6.7 Comparison matrix

<!-- Before and after, or variant A and variant B, in one table. Rows are the things that differ. -->

| | Today | With this concept |
|---|---|---|
| | | |

### 6.8 Future scope (named, not forgotten)

<!-- What is deliberately left out of the first version but expected later. One line each, so it is not lost and not built early. -->

### 6.9 How to extend it later

<!-- The steps to add the next case (a new scenario, unit, building, rule) without touching the core. -->

## 7. Visuals: mockups and screenshots

<!-- Every image in images/ appears here with a caption that says what it shows, what it is based on, and
whether it is a real screenshot or a mockup. Name files NN-short-name.png. -->

| # | Image | What it shows | Based on |
|---|---|---|---|
| 1 | `images/01-example.png` | | real screenshot / mockup |

## 8. Where the content of this document lives

<!-- Keep this section as it is. It tells every reader where to look. -->

| Looking for | Section |
|---|---|
| What was decided, when and why | 9 |
| What was considered and rejected | 10 |
| Why the software is built this way | 11 (ADRs) |
| Pictures of structure and flow | 12 |
| What is unclear | 15 |
| What reviewers found and what was done | 18 |
| What changed in this document and when | 19 |

## 9. Design decisions

<!-- One row per decision, in the order they were made. Status: Decided (explicitly confirmed), Proposed (suggested,
not yet confirmed), Superseded by D-NN. Never delete or edit an old row: if a decision changes, add a new row
that supersedes it. -->

| ID | Date | Decision | Rationale | Status |
|---|---|---|---|---|
| D-01 | YYYY-MM-DD | | | Decided |

## 10. Alternatives considered

<!-- Everything that was weighed and not chosen, and why. This is the memory of the concept: it stops the same
discussion from happening again. Include the questions that were asked back and the answers. -->

| ID | Alternative | Why it was considered | Why it was not chosen |
|---|---|---|---|
| A-01 | | | |

## 11. Software architecture

### 11.1 Components and responsibilities

<!-- Which modules/classes are new or change, who owns the data, what is derived and what is stored. -->

### 11.2 Data model and persistence

<!-- State added to GameState, save format, migration of old saves, what is deliberately NOT stored. -->

### 11.3 Interfaces and commands

<!-- New or changed commands, rules, providers, services, API calls (backend). Every entry point that must change. -->

### 11.4 Determinism, performance and platform constraints

<!-- Replays and checksums, web arithmetic, caching, complexity with realistic sizes. -->

### 11.5 Architecture decision records (ADR)

<!-- One ADR per significant architecture choice. Keep them short. Status: Proposed, Accepted, Superseded by ADR-NNN. -->

#### ADR-001: <title>

- **Status:** Proposed
- **Date:** YYYY-MM-DD
- **Context:** <forces at play, constraints>
- **Decision:** <what we will do>
- **Consequences:** <positive, negative, follow-up work>
- **Alternatives:** <short list, link to section 10>

## 12. UML and other diagrams

<!-- Mermaid renders on GitHub. Use a block diagram for the big picture, class diagrams for structure, sequence
diagrams for flows between components, state diagrams for life cycles, flowcharts for decision logic. Keep each
diagram small and caption it. -->

### 12.1 Overview (block diagram)

```mermaid
flowchart LR
    A[Input] --> B[Core]
    B --> C[Output]
```

### 12.2 Structure (class diagram)

```mermaid
classDiagram
    class Example {
        +field
        +method()
    }
```

### 12.3 Behaviour (sequence diagram)

```mermaid
sequenceDiagram
    participant A
    participant B
    A->>B: message
```

### 12.4 Life cycle (state diagram)

```mermaid
stateDiagram-v2
    [*] --> Draft
    Draft --> Accepted
```

### 12.5 Logic (flowchart)

```mermaid
flowchart TD
    Start --> Decision{question?}
    Decision -->|yes| A
    Decision -->|no| B
```

## 13. Impact analysis

| Area | Impact | Action needed |
|---|---|---|
| Game rules (`packages/game_core`) | | |
| Computer players / AI | | |
| Saves and migration | | |
| Replays, commands, determinism | | |
| Backend / multiplayer | | |
| UI and rendering | | |
| Balance | | |
| Performance | | |
| Documentation and tests | | |

## 14. Risks and mitigations

| ID | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| K-01 | | | | |

## 15. Open questions

| ID | Question | Options | Recommendation | Needed by | Status |
|---|---|---|---|---|---|
| Q-01 | | | | | Open |

## 16. Implementation plan

<!-- Stages that can be built and shipped on their own, each with scope, exit criteria and what must NOT change
(for example AI behaviour or checksums). State the earliest start and the dependencies. -->

| Stage | Scope | Exit criteria | Must not change | Depends on |
|---|---|---|---|---|
| 1 | | | | |

**Approval gate.** Nothing is built before an explicit "Go". Record it here: `Go: <date, scope>` or `Not approved yet`.

**Slicing into pull requests** (each slice small and, until the first behaviour change, behaviour-preserving):

1. 

Feature flags and compatibility:

Rollback:

## 17. Test and validation plan

- Unit tests:
- Determinism and replay checks:
- Balance and AI tournaments:
- UI checks (screenshots, devices):
- Acceptance criteria (how we know the concept works in play):

## 18. Review log

<!-- Every review, human or AI, with date, reviewer kind, scope, findings and what was done about each finding.
Findings stay here; accepted ones also change the concept and are mentioned in History. Keep the raw report in
reviews/ and link it. A finding that needs a choice becomes a row in section 15. -->

| Date | Reviewer | Scope | Finding | Resolution |
|---|---|---|---|---|
| YYYY-MM-DD | | | | Accepted (where it changed the concept) / Rejected (reason) / Deferred |

## 19. History

<!-- Newest entry first. One line per change to the concept. Link the commit or pull request when there is one. -->

| Date | Change |
|---|---|
| YYYY-MM-DD | Document created. |

## 20. References

- Code:
- Related docs:
- External (papers, games, articles):

## 21. Appendix

<!-- Calculations, data tables, scripts in analysis/, how the visuals were made, the discussion timeline. -->
