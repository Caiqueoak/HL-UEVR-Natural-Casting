# Executable architecture checks

Protect the architecture the project actually chose, not the skill's preferred directory layout. Record adopted rules and exceptions alongside the project's architecture decisions. Prefer existing tooling and mature language-aware analyzers; avoid building custom parsers unless necessary.

| Ecosystem | Candidate tool |
| --- | --- |
| Python | Import Linter |
| TypeScript / JavaScript | dependency-cruiser |
| Java | ArchUnit |
| C# | ArchUnitNET or NetArchTest |

Check installed version and official syntax before using templates. Resolve aliases, re-exports, generated code and language-specific imports. Distinguish static dependency checks from runtime contracts and behavior tests.

## Starter checks

For a project adopting the recommended backend layout, verify its import graph and filesystem structure together:

- Neutral shared code cannot import shared/infra, features, API, dev or composition; shared/infra cannot import application code outside shared.
- Feature application orchestration (services, use cases and application handlers), domain models, public entry points and inbound API cannot import concrete adapters. Only the owning feature composition module may import its private infra from outside that folder (except tests); feature infra can use its own ports and model types, shared infrastructure and other features' public boundaries.
- Prevent cross-feature private imports, outbound SDK access outside its adopted infrastructure boundary, application-to-API reverse imports and cycles.
- Check the adopted source-root entries (prefer src/features/ and src/shared/), absence of a root infra/ directory, selected API placement (feature-local by default), permitted feature responsibility folders and test placement (specs only in their selected tests/ locations). Keep allowed folder names aligned with the actual project; do not require empty folders.
- Production code cannot import dev/ except conditional registration at the application composition root. Verify local and production composition modes independently at runtime; an import rule cannot prove conditional execution.

Adjust checks to the actual project when a justified alternative is selected.

For the selected API placement, add a simple filesystem or module-boundary check: centralized placement forbids feature-local api directories; feature-local placement forbids a root api directory. Apply only when the project adopts this reference choice. For feature-local placement allow controllers to access their own application/public modules, but forbid cross-feature controller imports and reverse dependencies from application, domain or public modules into any inbound API. Allow explicit composition-root registration. Verify both allowed and prohibited cases, including the alternate placement.

Example dependency-cruiser rule fragment (adapt paths to actual project):
```javascript
{
  name: "shared-independent",
  severity: "error",
  from: { path: "^src/shared/(?!infra/)" },
  to: { path: "^src/(api/|features/|shared/infra/|dev/)" }
}
```
Example ArchUnit test fragment (adapt package patterns to actual project):
```java
@ArchTest
static final ArchRule domainIndependent =
    noClasses().that().resideInAPackage("..domain..")
        .should().dependOnClassesThat()
        .resideInAnyPackage("..api..", "..infra..");
```
These are starter fragments, not complete configurations or tested project rules.

For frontend boundaries, consider page-to-page imports, presentational components importing state or API services, and duplication of authoritative business constants. Use language-aware lint or dependency checks; use contract fixtures and behavior tests for semantic consistency rather than relying on text searches alone.

## Validation procedure

1. Inventory actual import graph, existing tools, CI and agreed boundaries. Choose checks that protect real risks.
2. Add rules to existing test/lint scripts or a dedicated architecture command; run locally and in CI.
3. For each adopted rule, verify a permitted dependency or path passes and an intentionally prohibited dependency or path fails for the intended rule, using isolated fixtures or temporary changes that are reverted. Include cases for shared infrastructure separation, private feature adapters, API placement, dev isolation, test location and cycles when adopted. Test transport contracts separately; do not infer correct business ownership from directory names.
4. For legacy violations use a narrowly scoped documented baseline and prevent new violations; remove exceptions as fixed; aim to reduce the baseline to zero where feasible. Avoid blanket exclusions.
5. Report exact commands and outcomes, limitations (dynamic imports, runtime effects), and unexecuted checks. Do not claim validation from configuration alone.

Readability, semantic naming, abstraction quality and architecture suitability require judgment; automated metrics may inform review but must not dictate arbitrary class or method sizes.
