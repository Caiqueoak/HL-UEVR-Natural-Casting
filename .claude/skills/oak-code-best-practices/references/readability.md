# Intent First: readability and orchestration

Code should communicate **what it does before how it does it**. A reader should understand the main operation without opening its helpers. This applies equally to service, use-case, controller, handler, job and other orchestration methods or functions. Correctness, security and integrity remain constraints.

## Orchestration standard

1. Read the operation from top to bottom: its name and high-level statements should explain the complete purpose, meaningful steps and outcome.
2. Keep a consistent level of abstraction within each orchestration method. Extract significant validation, decisions, algorithms, transformations and mechanism-level details into semantically named private methods or local functions, even when used only once.
3. Keep important branches, ordering, transaction scopes, failure behavior and side effects explicit. Encapsulate invariant checks with their owners, not in unrelated helpers.
4. Order public entry points before supporting methods, approximately in call order where language conventions permit. A reader should be able to progressively inspect details.
5. Use direct calls to already intention-revealing collaborators. Do not extract obvious operations or add forwarding wrappers, new classes or interfaces merely to satisfy this principle. Prefer cohesive local extraction before moving logic across boundaries.

Read fluently, not mechanically: never enforce a fixed line count, maximum number of statements, or an extraction for every conditional. Short, clear logic at the same abstraction level may remain inline.

## Examples

These examples use abstract placeholders to demonstrate reading flow, not a prescribed technology or product.

### Incorrect: mixed abstraction levels (Python)

```python
class Operation:
    def execute(self, item, values):
        if not item.is_valid or item.is_locked:
            raise ValueError("Invalid state")

        prepared = [
            value.strip().lower()
            for value in values
            if value.strip()
        ]
        result = self.processor.process(prepared)
        self.store.write(item.key, result)
        return result
```

The reader needs to decode validation and transformation mechanics alongside high-level processing and persistence to understand the workflow.

### Correct: Intent First (Python)

```python
class Operation:
    def execute(self, item, values):
        self._ensure_eligible(item)
        prepared = self._prepare_values(values)
        result = self.processor.process(prepared)
        self.store.write(item.key, result)
        return result

    def _ensure_eligible(self, item):
        if not item.is_valid or item.is_locked:
            raise ValueError("Invalid state")

    def _prepare_values(self, values):
        return [
            value.strip().lower()
            for value in values
            if value.strip()
        ]
```

The reader understands eligibility, preparation, processing, persistence and return before inspecting their mechanics. Each extracted operation has a meaningful name; the external write remains visible. If eligibility belongs to the item, move that rule to its owner where appropriate.

### Incorrect: orchestration obscured by local mechanics (TypeScript)

```typescript
class Operation {
  execute(entries: Entry[]): Result {
    const selected: Entry[] = [];
    for (const entry of entries) {
      if (entry.isEligible && !entry.isExpired) {
        selected.push(entry);
      }
    }
    if (selected.length === 0) {
      return Result.empty();
    }
    const result = this.processor.process(selected);
    this.publisher.publish(result);
    return result;
  }
}
```

### Correct: keep the decision visible (TypeScript)

```typescript
class Operation {
  execute(entries: Entry[]): Result {
    const selected = this.selectEligibleEntries(entries);
    if (selected.length === 0) {
      return Result.empty();
    }
    const result = this.processor.process(selected);
    this.publisher.publish(result);
    return result;
  }

  private selectEligibleEntries(entries: Entry[]): Entry[] {
    return entries.filter(entry => entry.isEligible && !entry.isExpired);
  }
}
```

The selection implementation is local; the meaningful no-result branch and publishing effect remain visible. Types and collaborators are placeholders.

### Unnecessary extraction (counterexample)

```python
def execute(self, value):
    result = self._process(value)
    self._save(result)
    return result

def _process(self, value):
    return self.processor.process(value)

def _save(self, result):
    self.store.save(result)
```

Prefer the direct semantic calls:

```python
def execute(self, value):
    result = self.processor.process(value)
    self.store.save(result)
    return result
```

The additional methods add navigation without clarifying purpose. Conversely, a meaningful single-line expression whose intent is not clear may deserve an extraction. Favor clarity over arbitrary length.

## Review and evaluation

Before finishing a change, inspect each relevant operation independently:

- Can a reader describe the purpose and main flow without opening helpers?
- Are low-level details delegated to meaningful operations at the appropriate owner? Are names truthful?
- Are significant branches, side effects, ordering and failures still explicit?
- Does every extra abstraction improve understanding rather than merely shorten a method?

Use these abstract evaluation scenarios when assessing whether an implementation or review applies Intent First:

- A method mixes a transformation loop and high-level collaborator calls: identify the transformation, extract it locally, and preserve observable behavior.
- A method contains clear semantic collaborator calls and an explicit outcome branch: leave those calls and branch inline; do not introduce forwarding wrappers.
- A method is already short but contains a dense, non-obvious rule: clarify its name or extract the rule when doing so improves reading fluency, regardless of reuse.
- A service hides a transaction or external write behind a misleading helper: make that effect and its ordering apparent without exposing SDK mechanics.

The expected result is a fluent high-level operation whose contract and effects are unchanged, not a specific method count.
