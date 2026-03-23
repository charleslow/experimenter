# Experiment Harness — Questions & Commentary

## What's Strong

- **Clean separation of concerns.** The harness is deliberately thin — it orchestrates but doesn't reason. Claude reasons, resource-gate gates money, Docker isolates execution. Each piece is independently testable.

- **Human-in-the-loop at the right level.** You're not reviewing every line of code in real-time — you're reviewing *outcomes and direction* via story.md. That's the right abstraction for staying in control without being a bottleneck.

- **Git as changelog.** Free rollback, diffing, and `diff.patch` feeds directly into code-stories. No custom versioning needed.

## Questions & Concerns

### 1. Sprint resumability

The sprint does a lot: plan → code → submit proposal → run → collect artifacts → generate story. If anything fails mid-sprint (e.g. at the RUN step), where does it resume? There's no mention of sprint state checkpointing. A sprint that fails at step 4 should be resumable without re-doing steps 1-3.

### 2. One proposal per sprint may be too rigid

Open question #1 in the concept doc is right to raise this. In practice, you often want a quick sanity check (5 min, cheap) before committing to a full training run (30 min, expensive). Forcing that into two sprints with two review cycles adds friction. A "sub-request" concept within a sprint would help.

### 3. The `review.md` bottleneck

The whole loop blocks on a human writing review.md. That's fine for daily cadence, but if you want faster iteration, you'll want a lightweight approval path — maybe Telegram inline reactions ("👍 continue as planned" / "📝 I have feedback") that auto-generate a minimal review.md.

### 4. Dataset management is the real hard problem

Open question #2 in the concept doc. Symlinks work for local data, but once you're on Modal/RunPod, you need data in the container or mounted from cloud storage. This probably needs first-class support in `experiment.toml` — a `[data]` section with source URIs and mount points.

### 5. Auto-approve is almost a must

Open question #5. If you're iterating on something small (eval runs under $0.50), manually approving each one via Telegram will get tedious fast. Resource-gate could support a `max_auto_approve_usd` threshold per agent token. The budget enforcement is already there — this just moves the approval point.

### 6. State between sprints

Open question #6. Simplest answer: a `shared/` directory in the experiment root that's mounted into every container. Checkpoints and preprocessed data go there. The agent knows about it, resource-gate doesn't need to.

## Suggested Approach

Get a single happy-path sprint working first (even with a CPU-only `python:3.11-slim` job), then layer on the open questions iteratively. The main risk is overcomplicating sprints before the basic loop works end-to-end.
