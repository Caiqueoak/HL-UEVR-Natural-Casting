# Feature design and ownership

A feature is a cohesive business or application capability with a recognizable purpose, identifiable responsibilities, behavior and ownership, and a deliberately defined public boundary. It describes what the application can do, not the mechanism used to do it. A feature need not own persistent data or have its own deployment.

## Identify boundaries

- Start from required capabilities and observable operations, not tables, endpoints, screens, classes, technical layers or individual CRUD verbs.
- Group operations that share rules, invariants, state ownership, collaborators and reasons to change. Sharing an entity alone does not establish cohesion.
- Identify the owner of each authoritative rule and state transition. Define the public operations and contracts consumers need, without exposing persistence or implementation details.
- Distinguish capability from operation and mechanism: a capability owns related operations; an operation fulfills a particular outcome; an adapter supplies a technical mechanism. A technical concern may itself be a feature when it is an actual application capability with distinct policy and ownership.
- Assess purpose, cohesion, ownership, public boundary, dependency coupling, change patterns and complexity ROI. These are judgment criteria, not a mandatory checklist of properties.

A useful removal test: if this module disappeared, would the application lose a recognizable capability or only a technical mechanism? Use the answer alongside ownership and cohesion; infrastructure can be essential without being a business feature.

## Granularity and structure

Prefer cohesive modules over one feature per action. For example, abstract operations on the same owned lifecycle can share one feature:

```text
features/
  <capability>/
    <public-entrypoint>
    <feature-module>
    services/
      <operation>_service
    entities/
    infra/
```

The placeholder structure is illustrative. A small feature may be a single module; public exports can be explicit without a separate folder or facade. A vertical slice is a delivery unit that may traverse layers or features; it is not automatically a new feature.

Split a feature when distinct policies, ownership, independent evolution or excessive coupling justify the additional boundary. Merge features when they have no meaningful independent purpose, require constant coordinated changes or share an invariant that cannot be cleanly owned. Do not split merely because a class is large; first improve internal responsibility and orchestration. Avoid both catch-all modules and one-operation fragmentation.

## Communication and evolution

- Consumers use the feature's public API, not its internal services, repositories or storage models. For a TypeScript module, an explicit root `index.ts` can be the sole cross-feature import surface; other languages should use their idiomatic module visibility or package interface. Public exports should be narrow and intentional; do not create forwarding facades without a benefit.
- Cross-feature orchestration belongs to the capability that owns the outcome. Avoid cycles and duplicated authoritative business rules. Use events or explicit contracts when justified, not by default.
- By default keep inbound API within the owning feature's api/ under src/features/. Keep the feature's outbound ports near its orchestration and concrete adapters in its own infra/ when adopting the recommended backend layout. Neutral foundations and feature-agnostic resource mechanisms belong in shared/ and shared/infra/ respectively. Multiple consumers do not make a feature-specific adapter or policy shared. Follow architecture-guide.md for adapter ownership, wiring and allowed imports.
- When extracting or merging existing features, trace callers, contracts, state and invariants; establish regression tests; migrate incrementally and verify adopted dependency boundaries.

For greenfield or significant boundary changes, state the capability, owned behavior/state, public operations, dependencies, why the granularity is justified, and what simpler alternatives were considered. For ordinary changes use a short rationale. Protect chosen boundaries with project-specific architecture checks (see architecture-enforcement.md).
