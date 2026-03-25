---
name: project_design_decisions
description: Key architectural decisions for the experimenter harness — sprint storage, data management, scope
type: project
---

Decided 2025-03-25:

- **No sprint folders** — use git commits on main to record sprint state, not numbered directories. Minimizes agent confusion.
- **data/ is always gitignored** — local shared state between sprints. Needs resource-gate integration to download from remote/local Docker.
- **insights.md** — single living document of verified knowledge carried forward. Replaces per-sprint story/review files.
- **No code-stories integration** — user handles that separately. Experimenter's job is running sprints and generating code, reports, artifacts.
- **User writes concept.md, agent interrogates** — init flow starts with user's concept, agent asks clarifying questions until satisfied.
- **Lease-based resourcing** — resource-gate now does lease-based allocation; agent can run as many experiments as it wants within the timeframe.
- **No multi-agent** — single agent per experiment for now.
- **No sprint branching** — always merge back to main.

**Why:** Keep the agent's working environment simple and predictable. A flat repo with git history is easier for an agent to reason about than nested sprint folders.
**How to apply:** All design and implementation choices should favor simplicity for the agent. One branch, one set of files, git as the history mechanism.
