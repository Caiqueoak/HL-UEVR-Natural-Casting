# Frontend organization and authority

Organize around user-facing screens and interaction responsibilities, not a mirror of backend modules. Use the simplest structure that preserves locality, clear ownership and reusable presentation.

## Optional responsibility layout

```text
src/
  core/
  layout/
  pages/
    <page>/
      components/
  components/
  services/
    api/
    ui/
  state/
  models/
    api/
    view/
  mappers/
  utils/
  prompts/
```

Create only necessary folders and keep screen-specific code local. Adopt framework vocabulary rather than forcing this structure.

| Role | Responsibility |
| --- | --- |
| core | Application-wide initialization and infrastructure |
| layout | Shared shells and navigation |
| pages | Screen-level interaction and orchestration |
| page-local components | Presentation specific to one screen |
| components | Reusable presentation with explicit inputs and outputs |
| services/api | Remote communication and wire contract handling |
| services/ui | Reusable UI mechanisms |
| state | Owned client state and synchronization |
| models/api | Wire representations or generated contract types |
| models/view | Presentation-specific shapes |
| mappers | Explicit wire-to-view conversion |
| utils | Small neutral helpers; avoid catch-all ownership |
| prompts | Pure interpolation of user inputs when client-side prompt composition is genuinely needed |

## Dependency direction

Pages coordinate their own components, state and services; avoid direct page-to-page imports. Extract genuinely shared behavior only when justified. Presentational components should not import API services or application state directly; pass inputs and emit events. API clients do not depend on pages or presentation. Keep wire models separate from view models when representations differ. Avoid cycles and unnecessary global state.

## Single source of truth

When a backend owns business policy, it remains authoritative for decisions, derived business values, normalization, catalogs and invariants. Do not independently reproduce those rules in frontend code. Request missing authoritative values through the backend contract rather than inventing them locally.

The frontend owns presentation, formatting, grouping, visibility, input-format validation and interaction state. Client validation improves usability but does not replace authoritative validation. Offline-first and optimistic workflows may require local execution: explicitly define the authority, shared rules or synchronization contract and test parity. For standalone clients, identify the actual local authority rather than assuming a server exists.

Prefer generated wire types or contract tests against representative golden fixtures. Verify mappings, nullability, compatibility and authoritative calculations; do not recalculate server-owned decisions in views. Use lint or targeted literal searches as supplemental signals, not proof of semantic equivalence.

## Framework-specific conventions

For Angular, where separate component files improve navigation, colocate the component TypeScript, HTML template, stylesheet and relevant spec in its own directory. Use templateUrl/styleUrl or styleUrls as supported by the installed version; enforce a selected convention with lint. Small inline components may be clearer in other contexts. Other frameworks should use idiomatic component organization instead of copying Angular file conventions.

## Verification

Use architecture-enforcement.md to protect adopted boundaries. Validate permitted and prohibited imports, contract fixtures, presentation behavior, and absence of duplicated authoritative policy. Document exceptions and their rationale. Avoid imposing new directories, global stores or component abstractions without demonstrated benefit.
