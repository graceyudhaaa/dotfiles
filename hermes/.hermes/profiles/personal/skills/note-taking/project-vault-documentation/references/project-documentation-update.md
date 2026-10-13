# Project Documentation Update Reference

Use this as a compact starting structure when a project has a ticket note, a project write-up, and several new follow-up requirements.

## Ticket note update

```markdown
## Latest Project Update

- [Reported or verified current state]
- [Completed implementation with evidence]
- [New requirement or follow-up]
- Detailed steps: [[TICKET Dedicated implementation steps]]

## Acceptance Criteria

- [ ] [Concrete artifact/data contract]
- [ ] [Concrete CI/CD or environment behavior]
- [ ] [Concrete branch/approval/validation rule]

## Follow-up Work

- [ ] [Implementation task]
- [ ] [Test or verification task]
```

## Dedicated implementation note

```markdown
---
status: Planned
category: project follow-up
projects:
  - [[TICKET Ticket title]]
  - [[TICKET Project write-up title]]
---

# TICKET Requirement implementation steps

## Context

[What is already working and why these changes are needed.]

## Required Changes

### 1. [Data or artifact contract]

- Required format and example.
- Compatibility constraints.
- Test expectations.

### 2. [Build or delivery automation]

- Jobs/stages and environment names.
- Ordering and dependencies.
- Branch/ref rules.
- Approval and production safety boundaries.

## Suggested Implementation Order

1. [Smallest contract change]
2. [Consumers and tests]
3. [Automation]
4. [Validation]

## Acceptance Checklist

- [ ] [Requirement]
- [ ] [Requirement]
- [ ] Ticket links to this note.

## References

- Ticket: [[TICKET Ticket title]]
- Project write-up: [[TICKET Project write-up title]]
```

## Example constraints to preserve

For artifact archival requirements, record the exact date-key format, such as `YYYY/MM/DD`, and explicitly note the date source/timezone decision. For CI/CD requirements, record image-build and trigger jobs separately, make environment names explicit, and encode exceptional branch rules literally when a conventional branch (for example, `develop`) is unavailable.
