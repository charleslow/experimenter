#!/usr/bin/env bash
set -euo pipefail

# prompt.sh — Assemble the full prompt for claude -p

build_prompt() {
    local sprint_number="$1"
    local toml_content="$2"
    local concept_content="$3"
    local insights_content="$4"
    local feedback_content="${5:-}"
    local src_listing="$6"
    local rg_endpoint="$7"

    cat <<PROMPT_EOF
You are an AI experiment agent. You are running Sprint $sprint_number of an experiment.

Your job is to execute one full sprint cycle: PLAN → CODE → RUN → REPORT.

## Experiment Configuration

\`\`\`toml
$toml_content
\`\`\`

## Experiment Concept

$concept_content

## Accumulated Insights

$insights_content

PROMPT_EOF

    # Include feedback if present
    if [[ -n "$feedback_content" ]]; then
        cat <<PROMPT_EOF
## Human Feedback from Previous Sprint

$feedback_content

PROMPT_EOF
    fi

    cat <<PROMPT_EOF
## Current Source Files

$src_listing

## Sprint Instructions

Execute the following phases in order:

### 1. PLAN
- Read all the context above carefully.
- Consider what has been learned so far (insights.md) and any human feedback.
- Propose a clear plan for this sprint. State what you will do and why.

### 2. CODE
- Modify files in src/ as needed to implement your plan.
- Write clean, well-documented code.
- Create or update training scripts, model definitions, evaluation code, etc.

### 3. RUN
- Request a resource-gate lease and run your experiments.
- Use the resource-gate API at: $rg_endpoint

#### Resource-Gate API Reference

**Request a lease:**
\`\`\`bash
curl -s -X POST "$rg_endpoint/leases" \\
  -H "Content-Type: application/json" \\
  -d '{"provider": "PROVIDER_NAME", "gpu": "GPU_TYPE", "duration_seconds": SECONDS}'
\`\`\`
Response: {"lease_id": "...", "status": "pending_approval"}

**Poll lease status (wait for human approval):**
\`\`\`bash
curl -s "$rg_endpoint/leases/LEASE_ID"
\`\`\`
Response includes: {"id": "...", "status": "approved|pending_approval|expired|revoked", "time_remaining_seconds": ...}
Poll every 10 seconds until status is "approved".

**Submit a proposal (run a job):**
\`\`\`bash
curl -s -X POST "$rg_endpoint/proposals" \\
  -H "Content-Type: application/json" \\
  -d '{
    "sprint_name": "sprint-$sprint_number",
    "description": "...",
    "provider": "PROVIDER_NAME",
    "resource_request": {"gpu": "GPU_TYPE", "gpu_count": 1, "timeout_seconds": SECONDS, "docker_image": "IMAGE"},
    "config": {"command": "COMMAND", "env": {}},
    "lease_id": "LEASE_ID",
    "budget_cap_usd": null,
    "estimated_minutes": MINUTES
  }'
\`\`\`
Response: {"proposal_id": "...", "status": "pending"}

**Poll proposal status:**
\`\`\`bash
curl -s "$rg_endpoint/proposals/PROPOSAL_ID"
\`\`\`
Poll every 15 seconds until status is "completed", "failed", or "killed".
Response includes: result_payload, error, kill_reason, runtime_seconds.

### 4. REPORT
- Summarize what happened during the sprint: what you did, what worked, what didn't.
- Update insights.md: add new verified findings, remove anything disproven.
- Write a brief sprint report to stdout at the end.

## Output Format

Structure your work clearly with headers for each phase:
- Print [PLAN] before your planning output
- Print [CODE] before describing code changes
- Print [RUN] before running experiments
- Print [REPORT] before your final report

At the very end, output a single line:
SPRINT_SUMMARY: <one-line summary of what was accomplished>

This summary will be used as the git commit message.
PROMPT_EOF
}
