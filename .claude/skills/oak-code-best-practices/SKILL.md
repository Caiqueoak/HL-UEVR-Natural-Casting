---
name: oak-code-best-practices
description: Design and assess architecture, OOP code, security, and testing; implement or refactor software and validate repositories, commits, and pull requests using pragmatic, language-agnostic engineering principles.
---

<!-- skill-source: Caiqueoak/skills -->

# Code best practices

Readability is the central design philosophy, subject to correctness, security and data integrity. **Intent First** is the primary readability principle: express what the code does before how it does it. Prefer OOP where it clarifies ownership. Reason from required behavior toward the simplest safe, readable, maintainable, and testable solution. Principles are **not unconditional laws**; optimize for clear intent and demonstrated constraints rather than patterns or speculative extensibility.

## Intent First — required readability standard

An orchestration method or function must read as a coherent sequence of meaningful operations at a consistent level of abstraction. Readers should understand the workflow without opening its implementation details.

- Extract meaningful decisions, transformations and implementation mechanics into intention-revealing methods/functions, even when used only once. Prefer local private methods when they belong to the same class.
- Keep the public operation first and its supporting methods below in logical reading order. Preserve visible sequencing, important branching, failure semantics and side effects.
- Call collaborators directly when their names already express intent. Do not introduce trivial wrappers, artificial classes, or layers merely to reduce line counts.
- **Before finishing** implementation, refactoring or review, inspect the orchestration paths in scope: if a reader must decode low-level mechanics to understand the workflow, fix or flag that mixed abstraction level. See readability.md for examples and the review test.

## Select only the requested mode

- **Architecture design or review:** evaluate alternatives, quality attributes, contracts, boundaries, dependency direction, ownership, operations, and verification.
- **Repository audit:** assess important code paths, architecture, dependencies, tests, CI, security, and maintainability; disclose uninspected areas.
- **Commit / pull-request review:** inspect actual diff, base, callers, contracts, test changes, security risk, and evidence.
- **Test suite audit and improvement:** evaluate assertions, regression detection, isolation, flaky tests, missing cases, and maintainability.
- **Implementation and refactoring:** deliver the smallest scoped change with verified behavior.
- **Focused code review:** provide prioritized evidence-backed findings rather than editing without permission.

Load only the references relevant to the task (paths relative to this skill):

| Task | References |
| --- | --- |
| Implement or refactor code | `references/readability.md`, `references/principles.md` |
| Greenfield, feature or architecture changes | `references/architecture-oop.md`, `references/architecture-guide.md` |
| Feature boundaries and granularity | `references/feature-design.md` |
| Inbound API structure | `references/api-design.md` |
| Frontend organization and authority boundaries | `references/frontend-guide.md` |
| Architecture checks | `references/architecture-enforcement.md` |
| Refactoring workflow | `references/refactoring.md`, `references/readability.md` |
| Security | `references/security.md` |
| Testing | `references/testing-validation.md` |
| Audit or review | `references/review-audit.md`; load relevant topic references as needed |

Use the references as a catalog of practices, not as a checklist of mandatory transformations.

## Priorities and principles

1. Correctness, safety, data integrity, contracts, and observable behavior.
2. Readability, explicit intent, semantic naming, high cohesion, low coupling, and locality.
3. Maintainability, testability, clear responsibility, and a single source of truth.
4. KISS and YAGNI: smallest current solution, not speculative infrastructure.
5. Evidence-based performance and scale; avoid guesswork.

Apply SOLID, SRP, DRY, SSOT, explicit contracts and types, OOP encapsulation and substitutability, Composition over inheritance, Tell Don't Ask, Law of Demeter, and functional design only when they improve outcomes. Prefer pure functions, immutability, and isolated side effects when useful; tolerate local duplication when abstraction increases coupling. Evaluate **Complexity ROI** for every layer, dependency, or shared state: measurable benefit must outweigh cognitive and operating cost.

## Working method

1. **Inspect first:** read relevant source, tests, docs, existing conventions, public interfaces, and affected callers. For refactoring, identify the actual cohesion or change-cost problem and preserve behavior.
2. **Define the contract:** state inputs, outputs, invariants, failure modes, constraints, and acceptance evidence; identify the least complex viable approach.
3. **Choose clear ownership:** organize features around cohesive application capabilities with explicit ownership and public boundaries, not individual endpoints or actions; use src/features/ and src/shared/ as the preferred default for modular backends, with feature-local API under each owning feature and infra/ under features and shared according to ownership; justify departures (including centralized API), never mix API placements; group inbound API code by conventional responsibility names or transport when warranted; use explicit dependencies and narrow interfaces only when needed. Prefer cohesive application services for feature orchestration; use dedicated use cases or application handlers when their independent responsibility or dispatch model justifies them, not as mandatory additional layers. Apply Intent First to service, use-case, handler and other orchestration methods; extract meaningful details even without reuse and avoid trivial forwarding wrappers. For greenfield or structural changes, compare a simpler design and establish executable checks for important chosen boundaries.
4. **Implement and test:** prefer red → green → refactor for behavior changes. Test meaningful nominal, boundary, failure, and regression cases; validate relevant security and operational risks.
5. **Review complexity:** challenge new indirection, configuration, classes, shared state, or layers; avoid accidental unrelated changes.
6. **Validate and finish:** run appropriate tests, build, lint, typing, or security checks when possible, inspect the diff, and **report what passed, failed, or could not run**. Do not claim coverage of unseen source or checks not executed.

## Mode-specific constraints

- For **refactoring**: preserve observable behavior and public contracts unless change is explicitly authorized.
- For **review**: **Distinguish correctness or safety defects from preferences**; rank findings by severity and confidence, cite path/location and observed evidence, explain impact, smallest justified fix, and how to verify it.
- **For architecture:** compare simple and complex options from actual requirements, state, data ownership, operational exposure, and reversibility; start from the preferred feature-local layout when it fits, compare alternatives and justify departures, omit unnecessary layers, and enforce only project-adopted boundaries.
- **For security:** trace assets, trust boundaries, authentication, authorization, untrusted inputs, secrets, dependencies, supply chain, and failure exposure; label suspected versus verified issues.
- **For tests:** judge whether checks would detect a meaningful regression; green CI and coverage percentages do not establish test quality.
- **Do not initiate unrelated rewrites** or changes outside authorized scope. Explain unresolved tradeoffs and uncertainty instead of fabricating results.

## Review output

Include priority, location, evidence, impact, confidence, recommended change, and verification; state scope examined, baselines, tests actually run, omitted areas, and residual risks. Prefer concrete findings over style-only churn.

## Public and private responsibilities

- **Public:** Reusable, independent guidance and any references belonging to this skill, without domain or organization assumptions.
- **Private:** Local and workplace conventions belong only in `~/.claude/skill-overrides/oak-code-best-practices.md`. Create this file only when requested; for customization edit it, not public source, installed copies, or symlink targets. Never quote, commit, or publish private instructions.

## Optional private override (on invocation)

When invoked, resolve `~` to the active user's home directory and attempt to read `~/.claude/skill-overrides/oak-code-best-practices.md` using an available native file-reading tool or API. Do not require Bash, `cat`, or any specific shell. Apply only this skill's matching private instructions. If the file is absent or inaccessible, continue with the public workflow; report the access limitation only if it affects the requested customization. Do not read unrelated overrides or disclose private contents.
