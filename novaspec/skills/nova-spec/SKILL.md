---
name: nova-spec
description: Run the Nova Spec ticket-to-PR workflow in this repository. Use when the user asks to start, specify, plan, build, review, wrap, sync, or check the status of a Nova Spec change.
---

# Nova Spec workflow

This is the Codex entry point for the Nova Spec workflow. It replaces the
Claude/OpenCode slash-command discovery mechanism; it does not expose
`/nova-*` commands in Codex.

Interpret the user's requested phase, read the matching command instruction
below, and carry it out as the source of truth:

| User intent | Read first |
| --- | --- |
| Start a ticket or change | `novaspec/commands/nova-start.md` |
| Clarify requirements or write the spec | `novaspec/commands/nova-spec.md` |
| Create the implementation plan | `novaspec/commands/nova-plan.md` |
| Implement the next task | `novaspec/commands/nova-build.md` |
| Review the completed change | `novaspec/commands/nova-review.md` |
| Commit, open the PR/MR, and archive | `novaspec/commands/nova-wrap.md` |
| Address review feedback | `novaspec/commands/nova-rework.md` |
| Report workflow status | `novaspec/commands/nova-status.md` |
| Update framework files | `novaspec/commands/nova-sync.md` |
| Compare a locally customized framework file | `novaspec/commands/nova-diff.md` |

If the phase is not stated, infer it from the current branch and
`context/changes/active/` when that is sufficient. Otherwise ask which phase
or ticket the user wants to work on. Do not start a ticket, change branches,
commit, push, or create a PR/MR without the authorization required by the
selected command instructions.

Use it explicitly in Codex as `$nova-spec`, for example:

```text
$nova-spec start PROJ-123
$nova-spec plan the active change
$nova-spec review the current ticket
```
