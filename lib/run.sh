#!/usr/bin/env bash
set -euo pipefail

# run.sh — Sprint execution logic

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/prompt.sh"

# Simple TOML reader: extract a value by key
# Handles both top-level and sectioned keys (flat search)
toml_get() {
    local file="$1"
    local key="$2"
    grep -E "^${key}\s*=" "$file" | head -1 | sed 's/^[^=]*=\s*//' | sed 's/^"\(.*\)"$/\1/' | sed "s/^'\(.*\)'$/\1/"
}

# Write a value back to TOML file
toml_set() {
    local file="$1"
    local key="$2"
    local value="$3"
    if grep -qE "^${key}\s*=" "$file"; then
        sed -i "s|^${key}\s*=.*|${key} = ${value}|" "$file"
    else
        echo "${key} = ${value}" >> "$file"
    fi
}

do_run() {
    local toml="experiment.toml"

    # Verify we're in an experiment directory
    if [[ ! -f "$toml" ]]; then
        echo "Error: experiment.toml not found. Are you in an experiment directory?"
        echo "Run this command from inside an experiment directory created by 'experiment init'."
        exit 1
    fi

    if [[ ! -f "concept.md" ]]; then
        echo "Error: concept.md not found. Please create it before running."
        exit 1
    fi

    # Read current sprint counter and increment
    local sprint_counter
    sprint_counter="$(toml_get "$toml" "sprint_counter")"
    sprint_counter="${sprint_counter:-0}"
    local sprint_number=$((sprint_counter + 1))

    echo "========================================="
    echo "  Sprint $sprint_number starting..."
    echo "========================================="
    echo ""

    # Update sprint counter in TOML
    toml_set "$toml" "sprint_counter" "$sprint_number"

    # Read experiment context
    local toml_content
    toml_content="$(cat "$toml")"

    local concept_content
    concept_content="$(cat concept.md)"

    local insights_content=""
    if [[ -f "insights.md" ]]; then
        insights_content="$(cat insights.md)"
    fi

    local feedback_content=""
    if [[ -f "feedback.md" ]]; then
        feedback_content="$(cat feedback.md)"
        echo "[FEEDBACK] Found feedback.md — including in sprint context"
    fi

    # Build src/ listing
    local src_listing="(no files in src/)"
    if [[ -d "src" ]] && [[ -n "$(ls -A src/ 2>/dev/null)" ]]; then
        src_listing="$(find src/ -type f | sort)"
    fi

    # Read resource-gate config
    local rg_endpoint
    rg_endpoint="$(toml_get "$toml" "endpoint")"
    rg_endpoint="${rg_endpoint:-http://localhost:8420}"

    local agent_model
    agent_model="$(toml_get "$toml" "model")"
    agent_model="${agent_model:-claude-sonnet-4-6}"

    # Build the prompt
    local prompt
    prompt="$(build_prompt "$sprint_number" "$toml_content" "$concept_content" "$insights_content" "$feedback_content" "$src_listing" "$rg_endpoint")"

    echo "[AGENT] Invoking claude ($agent_model) for sprint $sprint_number..."
    echo ""

    # Call claude -p
    local claude_output
    claude_output="$(claude -p --model "$agent_model" "$prompt" 2>&1)" || {
        echo "Error: claude invocation failed"
        echo "$claude_output"
        # Revert sprint counter on failure
        toml_set "$toml" "sprint_counter" "$sprint_counter"
        exit 1
    }

    echo "$claude_output"
    echo ""

    # Extract sprint summary from claude output
    local summary
    summary="$(echo "$claude_output" | grep "^SPRINT_SUMMARY:" | head -1 | sed 's/^SPRINT_SUMMARY:\s*//')"
    if [[ -z "$summary" ]]; then
        summary="Sprint $sprint_number completed"
    fi

    # Remove feedback.md (consumed)
    if [[ -f "feedback.md" ]]; then
        rm feedback.md
        echo "[CLEANUP] Removed feedback.md (consumed)"
    fi

    # Commit all changes
    echo "[COMMIT] Committing sprint $sprint_number changes..."
    git add -A
    if git diff --cached --quiet; then
        echo "[COMMIT] No changes to commit"
    else
        git commit -q -m "Sprint $sprint_number: $summary"
        echo "[COMMIT] Committed: Sprint $sprint_number: $summary"
    fi

    echo ""
    echo "========================================="
    echo "  Sprint $sprint_number complete"
    echo "========================================="
    echo ""
    echo "Review the results above, then:"
    echo "  1. Write feedback in feedback.md"
    echo "  2. Run: experiment run"
    echo ""
}
