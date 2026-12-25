# Reference architecture and responsibility catalog

Use src/features/ and src/shared/ as the preferred default for modular backends when their ownership boundaries fit. The recommended default places feature-local API and feature-specific infra inside the owning feature, with feature-agnostic infra under src/shared/infra/. It is not a universal folder template: justify a simpler or more suitable alternative when the requirements or framework warrant it. Read architecture-oop.md for decision criteria. Inspect existing conventions and choose the simplest viable structure. For new applications identify inbound interfaces, business capabilities, outbound dependencies, shared foundations and ownership before creating folders. For existing applications preserve useful conventions and migrate incrementally only for concrete benefits.

## Preferred default: feature-local API

```text
src/
  <entrypoint>
  <composition-root>
  features/
    <feature>/
      api/
        controllers/
        dto/
        routes/
      <public-entrypoint>
      <feature-module>
      services/
      entities/
      value_objects/
      policies/
      infra/
  shared/
    http/
    config/
    security/
    observability/
    infra/
      persistence/
      clients/
      observability/
  dev/
```

Select one placement for the application; never recommend a hybrid of root and feature-local API directories. In the preferred default the entrypoint registers controllers and composes the application; shared/http contains only genuinely reusable inbound mechanisms and never feature-specific endpoints. Use conventional names and omit unnecessary folders. Both alternatives use the same infrastructure and development conventions below. Both preserve an explicit public boundary for cross-feature calls, separate from external API exposure. See api-design.md for selection criteria.

## Alternative: centralized API

```text
src/
  <entrypoint>
  <composition-root>
  api/
    controllers/
    dto/
      requests/
      responses/
    middleware/
  features/
    <feature>/
      <public-entrypoint>
      <feature-module>
      services/
      entities/
      value_objects/
      policies/
      infra/
  shared/
    config/
    security/
    observability/
    exceptions/
    infra/
      persistence/
      clients/
      observability/
  dev/
```

Choose this alternative only when justified by requirements or existing conventions. In the centralized alternative, do not group the external api by feature. Group by conventional responsibility names (controllers, dto, routes, middleware, filters, guards and mappers as needed); group distinct transports before these roles when justified. Prefer established framework vocabulary across all layers rather than inventing grouping names. DTOs represent boundary data; contracts also include behavioral promises and interfaces. See api-design.md for the inbound structure and feature-design.md for capability identification and granularity. Do not create empty folders. Collapse application/domain subdivisions when flat feature modules are easier to understand; introduce them when orchestration and business rules have distinct complexity. Adapt names and exposure mechanisms to framework conventions, frontend, CLI, jobs or event-driven systems.

| Boundary | Responsibility | Exclude |
| --- | --- | --- |
| api (root or feature-local) | Inbound communication: controllers, transport DTOs, middleware, transport handlers | Business rules, database access |
| Feature public entry point | Explicit public entry points and consumer-facing contracts | Transport controllers, private implementation details |
| Application orchestration | Cohesive services by default; dedicated use cases or application handlers when justified | Transport parsing, low-level SDK calls |
| Feature-owned ports | Feature-owned outbound contracts when isolation pays off | Interfaces for every class by default |
| entities, value_objects, policies, events | Entities own identity/state/invariants; values represent concepts; policies own decisions; events describe domain occurrences | Infrastructure, transport dependencies |
| features/<feature>/infra | Concrete adapters implementing the feature's outbound ports, including repositories, projections, clients, storage, locks and messaging | Business policy, unrelated adapters |
| shared/infra | Feature-agnostic external communication and resource mechanisms | Feature ports, types or behavior |
| shared (outside infra) | Neutral foundations: configuration, HTTP contracts and helpers, exceptions, observability interfaces, formatting, validation, hashing and security primitives | Feature-owned behavior or concrete infrastructure dependencies |
| dev | Local-only scenarios, fixtures, simulators and development dependency assembly | Production paths or runtime policy |
| entrypoint/composition | Dependency assembly and lifecycle | Business rules |

A feature is a cohesive business or application capability, not an endpoint, table or technical mechanism. Define its purpose, ownership, operations and public boundary before subdividing it. Feature public entry points may re-export selected existing services; no facade class required. Other features consume public contracts, not private repositories or internal classes. Keep feature-specific contracts, persistence and behavior with their owner; do not move feature logic into shared just because it has multiple callers.

## Infrastructure ownership and composition

At the source root, keep only the entrypoint/composition files, features/, shared/, dev/ when needed, and api/ only for centralized API placement. Do not create a separate src/infra/ in this layout. Use the framework's idiomatic names for entrypoints, module registration and dependency binding.

- **shared/infra/** owns feature-agnostic external mechanisms: connection pools, generic storage and cache primitives, object storage, external platform clients and their errors, transport and TLS helpers, generic storage schemas, readiness probes and log writers. It may provide local and remote implementations and resource lifecycle management through an explicit shared infrastructure module. Keep contracts used exclusively by infrastructure with their implementations; keep neutral contracts needed by production core code outside shared/infra/. A schema, client or adapter that knows a feature's data, ports or policy belongs to that feature instead.
- **features/<feature>/infra/** owns implementations of that feature's outbound ports: repositories and persistence mappings, projections, feature-specific external clients, locks, storage or channels. Keep small adapter collections flat; more than about four files is a signal to consider conventional responsibility folders (clients/, persistence/, storage/, messaging/, observability/), not a fixed threshold. Group by actual responsibility only when navigation improves.
- **Shared adapter ownership:** split an implementation serving several feature ports into one adapter per feature/port when this preserves behavior and avoids duplicated technical mechanisms. Extract only feature-agnostic mechanics to shared/infra/. If splitting would break a shared invariant, resource lifecycle or behavior, retain one implementation with the owner of the primary port, justify the choice, and expose the necessary capability through that feature's intentional public boundary rather than exporting concrete adapters. Other features consume that public boundary, optionally through their own port adapters.
- **Wiring:** keep outbound ports near their owning orchestration; bind ports to concrete adapters in the owning feature's composition module (or idiomatic equivalent). Only that module may import its private infra implementations from outside the infra folder, apart from tests. Select local/remote implementations through explicit configuration at composition time; keep the top-level entrypoint thin and responsible for application lifecycle and assembly. Do not select implementations inside business operations.

## Development and test locality

- Keep executable local-development scenarios, mocks, simulators and dev-only dependency wiring in src/dev/ when needed. Register them conditionally from the composition root in an explicitly local/development mode; all other production code must not import dev/. Ensure production startup does not register or execute local-only dependencies.
- Place unit and focused integration specs in a tests/ subfolder next to the responsibility they verify, such as `<folder>/tests/<subject>_test`. Keep application-wide end-to-end tests, golden contract fixtures and application-level route tests in repository-root tests/. Use the ecosystem's recognized test naming and discovery conventions; document a justified exception if a tool requires another placement. Keep test-only dependencies out of production modules.

## Feature responsibility catalog

Prefer direct responsibility folders before introducing application/ or domain/ wrappers. Create only populated folders; avoid generic models/, util/, or contracts/ catch-alls when a precise role exists. Retain established framework conventions when clearer.

| Role | May contain | Must not contain |
| --- | --- | --- |
| services/ | Cohesive application operations and transactions by default; meaningful domain services where appropriate | Transport parsing or low-level SDK implementation |
| use_cases/ (optional) | Dedicated application operations when independent ownership or complexity warrants them | Duplicated service methods or transport dispatch |
| handlers/ (optional) | Application-level command/query/event dispatch and orchestration when adopted | Protocol-specific inbound adapters, duplicated use cases |
| entities/ | Identity, lifecycle and invariants | Transport DTOs or persistence concerns |
| value_objects/ | Validated business values | I/O or service orchestration |
| schemas/ | Feature-owned structural data definitions | Unrelated wire or storage schemas |
| policies/ | Authoritative business decisions | Framework or infrastructure dependencies |
| events/ | Feature-owned event definitions | Broker implementation |
| errors/ | Feature-specific failure semantics | Protocol-specific exception mapping |
| mappers/ | Nontrivial internal representation conversion | Hidden business decisions or I/O |
| prompts/ | Pure construction of LLM input from explicit values and policies | I/O, business decisions, duplicated authoritative vocabulary |

Keep feature-owned ports near orchestration when small; add a dedicated folder only when it improves navigation. Introduce ports for meaningful substitution, isolation or test-double needs. Keep readiness and observability implementations with the infrastructure owner; shared observability outside infra contains neutral contracts and primitives, not duplicate implementations.

Use consistent code vocabulary; English is a reasonable convention for internationally maintained projects, not a universal requirement. Document unavoidable external naming and translate it at an adapter or anticorruption boundary where useful.

## Services, use cases and handlers

These describe responsibilities, not mandatory consecutive layers. Prefer cohesive application services as the default; retain established project conventions when they are clearer.

| Role | What it owns | When to introduce it |
| --- | --- | --- |
| Application service | A cohesive capability's related application operations, including orchestration and transaction boundaries | Default when operations have related behavior and dependencies; split broad or unrelated services |
| Domain service | A cohesive domain rule or computation that has no natural entity or value-object owner | When distinct business knowledge merits its own owner; not an extra orchestration layer or an infrastructure wrapper |
| Use case | One operation achieving a specific application outcome | Use a dedicated class/function when operations have independent ownership, distinct dependencies or substantial complexity; a service method can itself implement a use case |
| Transport handler | Inbound protocol lifecycle, envelope parsing, dispatch and outcome translation | When an external request, event, or message needs an adapter; place it in the owning inbound API |
| Application handler | Handling an application command, query or event and producing its outcome | When a dispatch-based architecture such as CQRS (command-query responsibility segregation) or internal event handling is justified; it can itself implement the use case |

A use case is a behavior, not inherently a class or folder. An application service method, dedicated use-case class, or application handler may implement the same operation. Choose **one orchestration owner** for each operation. Domain entities, policies, services and outbound ports can be collaborators when they have distinct responsibilities.

### Abstract reading-flow examples

These sketches use placeholders; they are alternatives, not a required class hierarchy.

```python
class FeatureService:
    def perform(self, request):
        item = self.repository.get(request.id)
        item.apply(request.change)
        self.repository.save(item)
        return item

    def inspect(self, item_id):
        return self.repository.get(item_id)
```

A cohesive application service groups related operations. The domain object owns its state change; the service orchestrates retrieval, behavior and persistence.

If the operation needs its own ownership and dependencies, place the orchestration in a dedicated use case instead:

```python
class PerformOperation:
    def execute(self, request):
        item = self.repository.get(request.id)
        item.apply(request.change)
        self.repository.save(item)
        return item
```

An inbound handler may translate an envelope into an application request and delegate to the selected owner:

```python
class InboundHandler:
    def handle(self, envelope):
        request = self.to_request(envelope)
        return self.feature_service.perform(request)
```

In a command-dispatch design, an application handler can implement the operation directly instead of adding a dedicated use case and service wrapper.

Avoid a controller -> handler -> use case -> service forwarding chain when these components only pass the same request along. Use separate components only when each adds a meaningful responsibility, such as transport translation, dispatch, a reusable domain policy or an independently owned operation. Apply Intent First to the orchestration itself; direct semantic calls and explicit effects should explain the flow before lower-level details.

## Flow and dependencies

Runtime: inbound API -> feature public boundary -> application orchestration -> domain and outbound collaborators -> external systems. Shared supports independent layers. Runtime flow is not the import graph.

Recommended import rules when this layout is adopted:
- Centralized API accesses feature public boundaries and neutral shared code. Feature-local API may also access its own application layer; access other features only through their public boundaries. Composition registers inbound entry points.
- Application, domain and public modules do not import inbound API code or concrete infrastructure. Feature application orchestration (services, dedicated use cases or application handlers) depends on its own outbound ports, own domain, neutral shared and other features' public interfaces. Domain model roles do not import API, infrastructure, application orchestration or framework dependencies. Pure prompt builders may depend on feature values, policies and neutral shared helpers; they do not perform I/O.
- Feature infra may import its own ports and model types, neutral shared, shared/infra and other features' public entry points, but not its own orchestration implementations or other features' private internals. Dependency inversion keeps the domain and orchestration independent of concrete adapters.
- Outside tests and the feature's own infra folder, only the owning feature's composition module may import its concrete adapters. The application composition root assembles feature modules and shared infrastructure; it does not bypass the feature module to access private adapters.
- Shared/infra may import only shared within application source. The rest of shared must not import shared/infra, features, API, dev or composition files. Public exports must not expose concrete feature adapters.
- Keep dev imports restricted to the application composition root's conditional registration and tests; do not introduce cycles. Use narrow, explicit public exports, not blanket re-exports.

If a simpler design without ports or a different structure better fits the project, justify that alternative and enforce its own dependency rules instead of imposing this layout mechanically.

## Choose and evolve

Small: flat feature modules, simple controllers and only necessary adapters; no mandatory public folder if the module itself has a clear entry point. Consider a direct implementation where inversion offers no benefit. Growing: responsibility folders and explicit public exports; extract dedicated operations or handlers when their independent complexity or dispatch requirements justify them. Complex: application/domain subdivisions, narrower ports and adapter contracts where warranted. Complexity, not file count, determines the choice.

For significant changes record drivers, alternatives (including simpler), chosen boundaries, dependency direction, ownership, risk and validation in the project's existing decision record. For minor changes a short rationale suffices. Preserve behavior and use incremental vertical slices. See architecture-enforcement.md for executable checks; enforce only adopted rules.
