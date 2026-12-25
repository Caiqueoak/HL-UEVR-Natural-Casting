# API organization and inbound flow

The application API is the inbound boundary. It converts external requests into calls to feature public capabilities and translates outcomes back to the external protocol. Keep business policy, persistence, outbound SDK calls and use-case orchestration outside it.

## Choose exactly one API placement

The preferred default is feature-local API under src/features/<feature>/api/. Centralized API is a justified alternative, not an equally preferred starting point. Select exactly one placement per application; do not recommend a hybrid or split feature controllers between the two locations.

| Alternative | Ownership | Trade-off |
| --- | --- | --- |
| Feature-local API: src/features/<feature>/api/ (preferred default) | Each feature owns its inbound controllers, DTOs and transport-specific mappings | Stronger locality and vertical slicing; endpoint discovery may require framework tooling |
| Centralized API: src/api/ (alternative) | All inbound controllers, DTOs and transport-specific concerns are centralized, organized by responsibility or transport, not business feature | Central discovery and protocol governance; lower feature locality |

Start with feature-local placement; justify centralized placement when independent transport governance or centralized discovery materially outweighs locality. Respect the existing architecture and justify any migration. Neither alternative is mandatory for projects where another architecture is more appropriate.

In feature-local placement, do not create a root api/ directory. Compose routes and server lifecycle at the application entrypoint; put genuinely reusable inbound middleware or filters under shared/ (for example shared/http/), without feature imports. Feature-specific middleware stays in the owning feature's api/. The composition root may register feature controllers; other features must consume the feature's public boundary rather than controllers. Keep API DTOs distinct from internal public contracts where necessary.

## Conventional folder vocabulary

Prefer widely recognized responsibility names and the framework's idiomatic conventions rather than inventing a taxonomy. DTO means Data Transfer Object: a representation used to transfer data across a boundary, not a domain entity. Use dto/ (or the framework's established dtos/ or schemas/ convention) for transport data. A contract is a broader concept than a DTO and can include interfaces, error semantics and behavioral promises.

For a single transport, start with direct responsibility folders at the selected API location:

```text
api/
  controllers/
  dto/
    requests/
    responses/
  middleware/
  routes/
  mappers/
  filters/
  guards/
```

Create only the folders needed. Requests and responses may live directly in dto/ until separating them improves navigation. Routes may be declared in controllers when the framework supports it; do not duplicate registration.

| Folder | Responsibility |
| --- | --- |
| controllers | Inbound entry points that delegate to feature public operations |
| dto | Transport-specific request and response data shapes and their syntactic validation |
| routes | Endpoint registration where separate from controllers |
| middleware | Cross-cutting request/response processing |
| guards | Entry-point access checks when supported by the framework |
| filters | Transport exception translation or other framework-defined filtering |
| interceptors | Framework-defined interception of execution or responses |
| mappers | Nontrivial conversions between transport DTOs and internal representations |
| pipes | Framework-specific input transformation and validation where supported |
| validators | Transport-specific validation when separate from DTOs |
| handlers | Inbound protocol listeners or event/message adapters where applicable; not internal application command/query handlers |

Do not introduce routing/, contracts/ or pipeline/ as mandatory wrapper folders. They describe conceptual groups, not universal naming conventions. Keep roles adjacent unless a real transport or framework boundary justifies another level.

## Group by transport when necessary

When multiple distinct transports exist, group transport-specific responsibilities together within the selected API boundary (within each feature by default; never by feature in a centralized API):

```text
api/
  http/
    controllers/
    dto/
      requests/
      responses/
    routes/
    middleware/
    filters/
  websocket/
    handlers/
    dto/
  common/
```

This is an abstract transport example, not a required technology choice. Common is optional and only for genuinely transport-neutral inbound concerns; it is not the application-wide shared layer. Prefer existing framework terminology if it communicates the role more clearly.

## Reading and dependency flow

Inbound request -> route and middleware/guards -> controller -> feature public operation -> response DTO or error translation. The exact lifecycle order depends on the framework.

Transport handlers and controllers should read as small orchestrators of transport concerns: interpret validated input, delegate, translate output. They should not call infra directly. Centralized controllers call feature public interfaces; feature-local controllers may call their own application or public interfaces. Feature public interfaces are protocol-neutral where feasible; application, domain and public modules must not import inbound API code. The composition root assembles dependencies. Preserve protocol-specific status, error, authentication and authorization semantics. An application handler for an internal command, query or event belongs to the feature application code rather than inbound API; it may own the use case directly. See architecture-guide.md for service, use-case and handler responsibilities.

Do not duplicate feature data contracts unless transport compatibility or representation differences justify a separate DTO. Transport validation does not replace domain invariants or resource-level authorization.

For non-HTTP applications adapt the entry points, DTOs and lifecycle components to the actual inbound mechanism (commands, consumed events, jobs or UI). Do not force a transport abstraction when there is no meaningful boundary.

## Choose and verify

Start with direct folders or files; subdivide DTOs or group distinct transports only when it improves locality and discovery. Avoid mandatory migrations of existing framework conventions and empty scaffolding. Check that developers can trace an external operation from entry point to its feature boundary and response. Validate adopted dependency boundaries and transport contracts; test malformed input, authorization, mapping and failure semantics where relevant.
