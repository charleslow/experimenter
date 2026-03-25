# Experiment Harness — Concept

> Sister project to charleslow/resource-gate. A CLI tool that orchestrates
> AI agent experiment loops, using resource-gate for gated compute access.

## Problem

You want an AI agent to iteratively develop, train, and evaluate ML experiments —
but you need human oversight at every turn. The agent should propose what to do,
execute against real compute, and present results for review before continuing.

Today this requires manually wiring together: an agent runtime, a compute
provider, a review workflow, and a resource approval flow. This project bundles
all of that into a single CLI.

## Core Concepts

### Experiment

A git repository with code, config, data, and accumulated knowledge. Created
once via `init`, then evolved over multiple sprints. Git commits record the
state at each sprint boundary — no separate sprint folders.

```
my-experiment/
├── experiment.toml          # experiment config (name, base image, resource profile, etc.)
├── concept.md               # user-authored experiment concept and goals
├── insights.md              # best up-to-date verified knowledge (carried forward)
├── src/                     # agent-managed code (model, training, eval scripts)
├── data/                    # gitignored; local shared state between sprints
├── resource-gate.toml       # resource-gate client config (endpoint, token)
└── .git/
```

**Key files:**

- **concept.md** — Written by the user to describe the experiment. The agent
  interrogates the user until it is satisfied that the concept is clear enough
  to proceed.
- **insights.md** — Accumulated verified knowledge from previous sprints. Only
  contains things we know to be true and want to carry forward. Updated by the
  agent at the end of each sprint, pruned of anything disproven.
- **data/** — Always gitignored. Local shared state that persists between
  sprints (checkpoints, preprocessed data, intermediate results). Can be
  populated from remote sources (or local Docker) via resource-gate.

### Sprint

One iteration of the experiment loop. The unit of work and review.
State for each sprint is recorded as a git commit on main — no sprint branches.

```
┌─────────────────────────────────────────────────────────────┐
│                        SPRINT N                             │
│                                                             │
│  1. PLAN     — Agent reads insights.md and review from      │
│                previous sprint, proposes plan                │
│                                                             │
│  2. CODE     — Agent modifies src/ based on the plan        │
│                                                             │
│  3. RUN      — Agent requests a resource-gate lease and     │
│                runs experiments in Docker container(s).      │
│                Agent can run as many experiments as it       │
│                wants within the lease timeframe.             │
│                                                             │
│  4. REPORT   — Agent collects artifacts, updates            │
│                insights.md with verified findings,           │
│                generates sprint report                       │
│                                                             │
│  5. REVIEW   — Human reads the report, provides feedback    │
│                and direction for next sprint                 │
│                                                             │
│  → Commit sprint state to main                              │
│  → Sprint N+1 begins at step 1                              │
└─────────────────────────────────────────────────────────────┘
```

### Experiment Initialization Flow

1. User creates `concept.md` describing the experiment goals, constraints, and
   initial ideas.
2. User runs `experiment init`.
3. The agent reads `concept.md` and interrogates the user — asking clarifying
   questions about objectives, success criteria, data sources, compute needs,
   and constraints — until it is satisfied that the experiment is well-defined.
4. The agent scaffolds `experiment.toml`, `src/`, and an initial `insights.md`.
5. The experiment is ready for its first sprint.

### Resource Gate Integration

The harness connects to a resource-gate instance and configures the agent with a
scoped token. The agent **cannot** access provider credentials directly — it
must go through resource-gate.

Resource-gate now uses **lease-based resourcing**: the agent requests a time-bound
lease (e.g., 30 minutes of A100 access) rather than individual per-request
approvals. Within an approved lease, the agent can run as many experiments as it
wants. This removes the friction of per-run approval while maintaining budget
control at the lease level.

### Data Management

`data/` is always gitignored and serves as local shared state between sprints.
It can contain:
- Downloaded datasets
- Model checkpoints
- Preprocessed features
- Intermediate results

Data can be pulled from remote sources (cloud storage, APIs) or local Docker
volumes via resource-gate. The `experiment.toml` `[data]` section defines
data sources and how to populate `data/` when starting fresh.

## CLI Interface

### `experiment init`

Interactive scaffolding for a new experiment.

```bash
$ experiment init my-kaggle-comp

# User has already written concept.md describing the experiment.
# Agent reads it and begins asking questions:

Agent: I've read your concept.md. A few questions before we begin:
  1. What metric will you use to measure success?
  2. You mention tabular data — is this CSV? How large?
  3. Any constraints on model type or training time?

# ... interactive Q&A until agent is satisfied ...

Agent: Got it. Scaffolding experiment now.
  Created experiment.toml
  Created src/ with starter code
  Created insights.md with initial hypotheses
  Ready for first sprint: run `experiment run`
```

### `experiment run [--sprint N] [--auto]`

Starts or continues the experiment loop.

```bash
$ experiment run

Sprint 003 starting...
[PLAN]    Agent reading insights.md and previous review...
[PLAN]    Agent proposing plan for sprint 003...

[CODE]    Agent modifying src/...
          → 3 files changed

[RUN]     Requesting resource-gate lease: A100-40GB x1 | 30m
          ⏳ Waiting for lease approval...
          ✓ Lease granted (30m window)
          Launching experiment 1 in Docker...
          ├── Training epoch 1/10... loss=2.341
          ├── Training epoch 2/10... loss=1.872
          └── ... (streaming logs)
          ✓ Experiment 1 complete (18m32s)
          Launching experiment 2 (ablation)...
          ✓ Experiment 2 complete (8m15s)
          Lease expired.

[REPORT]  Collecting artifacts...
          Updating insights.md...
          Generating sprint report...

[REVIEW]  Sprint 003 complete.
          Review the report and provide feedback.
          Then run: experiment run
```

### `experiment status`

Shows current experiment state, sprint history, and resource usage.

### `experiment resources`

Queries resource-gate for budget status and available providers.

## Architecture

```
┌──────────────┐     ┌──────────────────┐     ┌────────────────┐
│              │     │                  │     │                │
│  Human       │────▶│  Experiment CLI   │────▶│  Claude CLI    │
│  (terminal)  │◀────│                  │     │  (agent brain) │
│              │     │  Orchestrates the │     │                │
└──────┬───────┘     │  sprint loop     │     └────────────────┘
       │             │                  │
       │ feedback    └────────┬─────────┘
       │                      │
       │                      ▼
       │              ┌──────────────┐
       │              │              │
       │              │ Resource-Gate │
       └─────────────▶│ (lease-based │
          approve      │  resourcing) │
          lease        │              │
                       └──────┬───────┘
                              │
                              ▼
                       ┌──────────────┐
                       │ Docker /      │
                       │ Modal /       │
                       │ RunPod        │
                       └──────────────┘
```

**Key design decisions:**

1. **Claude CLI as the agent brain.** The harness calls `claude` with
   appropriate context (insights, previous review, current code, experiment
   config) rather than reimplementing agent logic. This keeps the harness thin
   and lets Claude handle reasoning.

2. **Docker for isolation.** Each run executes in a container. The agent writes
   code locally, but execution is sandboxed. The container mounts the experiment
   workspace so artifacts persist to `data/`.

3. **Resource-gate for the money boundary.** Every compute lease goes through
   resource-gate. The human approves the lease, then the agent operates freely
   within it. The harness never holds provider credentials.

4. **Git as the changelog.** Each sprint commits its changes to main. The full
   history is always recoverable via git log.

5. **No sprint folders.** Git commits delineate sprints. This keeps the
   workspace clean and avoids confusing the agent with deeply nested paths.

6. **insights.md as institutional memory.** Rather than accumulating sprint
   folders of stories and reviews, verified knowledge is distilled into a single
   living document that the agent reads at the start of each sprint.

## experiment.toml

```toml
[experiment]
name = "my-kaggle-comp"
description = "Kaggle competition - predict housing prices"
created_at = "2026-03-20T10:00:00Z"

[runtime]
base_image = "nvcr.io/nvidia/pytorch:24.01-py3"
default_gpu = "A100-40GB"
default_gpu_count = 1
default_lease_minutes = 30

[resource_gate]
endpoint = "http://localhost:8420"
token_env = "EXPERIMENT_AGENT_TOKEN"   # read from env, never stored in file

[agent]
model = "claude-sonnet-4-6"
system_prompt_file = "agent_prompt.md"  # optional custom instructions

[data]
# Data sources — populated into data/ via resource-gate or direct download
sources = [
    { name = "train", uri = "s3://bucket/train.csv", mount = "data/train.csv" },
    { name = "test", uri = "s3://bucket/test.csv", mount = "data/test.csv" },
]
```

## Sprint Agent Context

When the agent is invoked for a sprint, it receives:

1. **Experiment config** — what this experiment is about, constraints
2. **Current src/ contents** — the code as it stands
3. **insights.md** — accumulated verified knowledge from all previous sprints
4. **Previous sprint review** — human feedback and direction (from git history)
5. **Resource lease** — what compute window it has this sprint
6. **Available resources** — what resource-gate offers (GPU types, providers)

The agent outputs:
1. **Plan** — what it intends to do and why
2. **Code changes** — modifications to src/
3. **Experiment runs** — as many as needed within the lease
4. **Updated insights.md** — new verified findings added, disproven ones removed
5. **Sprint report** — summary of what was done and results

## Open Questions

1. **Sprint resumability.** If a sprint fails mid-way (e.g., during the RUN
   step), how does it resume without re-doing earlier steps? Need some form of
   sprint state checkpointing.

2. **Data download flow.** How exactly does resource-gate facilitate downloading
   data back to `data/`? Does the lease include data transfer, or is that a
   separate operation?

3. **Auto-approve mode.** For trusted experiments under a budget ceiling, should
   there be a mode that auto-approves lease requests below a threshold?
   Resource-gate would need to support this.

4. **Review format.** How does the human provide feedback between sprints? Free
   text? Structured form? Inline in the terminal? Via Telegram?
