# Greenfield, feature delivery and refactoring workflows

## Greenfield
Identify requirements, invariants, external interactions and expected change. Identify cohesive capabilities using feature-design.md and select the smallest inbound grouping using api-design.md. Compare a flat design with a modular design using architecture-guide.md. Choose and explain the least complex sufficient option. Implement one end-to-end slice with tests; validate architecture boundaries before expanding. Do not scaffold unused layers.

## Feature delivery
Inspect public interfaces, callers, ownership and current architecture. Decide whether the requested behavior extends an existing capability or warrants a separate feature using feature-design.md. Define behavior and failure contracts; add failing tests where feasible. Implement a cohesive vertical slice. Apply Intent First to orchestration, preferring meaningful extraction and OOP when it clarifies ownership; reuse shared foundations without transferring feature ownership. Run relevant behavior and architecture checks.

## Refactoring
1. Reconstruct existing behavior, public contracts, data and effects; identify actual readability, coupling or change-cost problems.
2. Establish characterization/regression tests; preserve observable behavior unless explicitly authorized.
3. Apply Intent First: read the public operation first, identify mixed levels of abstraction, and extract meaningful decisions or mechanics into named local methods even without reuse. Keep the normal sequence, consequential branches and effects visible; move invariants to their owners. Order helpers by logical reading flow.
4. Remove unnecessary forwarding, speculative interfaces and duplicated authoritative rules. Restructure one boundary at a time only when justified.
5. Verify that the operation reads fluently without opening its helpers, then rerun tests after each cohesive change, including architecture checks where adopted. Inspect the diff and report verified results, limitations and residual risks.

Avoid unrelated rewrites, mandatory migration to a reference structure, or treating class count and method length as quality targets.
