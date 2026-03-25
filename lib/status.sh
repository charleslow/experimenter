#!/usr/bin/env bash
set -euo pipefail

# status.sh — Display current experiment state

# Simple TOML reader
toml_get() {
    local file="$1"
    local key="$2"
    grep -E "^${key}\s*=" "$file" | head -1 | sed 's/^[^=]*=\s*//' | sed 's/^"\(.*\)"$/\1/' | sed "s/^'\(.*\)'$/\1/"
}

do_status() {
    local toml="experiment.toml"

    if [[ ! -f "$toml" ]]; then
        echo "Error: experiment.toml not found. Are you in an experiment directory?"
        exit 1
    fi

    local name
    name="$(toml_get "$toml" "name")"

    local description
    description="$(toml_get "$toml" "description")"

    local sprint_counter
    sprint_counter="$(toml_get "$toml" "sprint_counter")"
    sprint_counter="${sprint_counter:-0}"

    local created_at
    created_at="$(toml_get "$toml" "created_at")"

    echo "========================================="
    echo "  Experiment: $name"
    echo "========================================="
    echo ""
    echo "  Description:  ${description:-(none)}"
    echo "  Created:      $created_at"
    echo "  Sprints:      $sprint_counter"
    echo ""

    # Show last sprint commit
    if git rev-parse --is-inside-work-tree &>/dev/null; then
        local last_commit
        last_commit="$(git log --oneline -1 2>/dev/null || echo "(no commits)")"
        echo "  Last commit:  $last_commit"
    fi
    echo ""

    # Check for feedback.md
    if [[ -f "feedback.md" ]]; then
        echo "  [READY] feedback.md exists — ready for next sprint"
    else
        echo "  [WAITING] No feedback.md — write feedback before next sprint"
    fi
    echo ""

    # Query resource-gate for lease status if configured
    local rg_endpoint
    rg_endpoint="$(toml_get "$toml" "endpoint")"
    rg_endpoint="${rg_endpoint:-http://localhost:8420}"

    echo "  Resource Gate: $rg_endpoint"

    # Try to reach resource-gate
    local rg_status
    if rg_status="$(curl -s --connect-timeout 3 "$rg_endpoint/leases" 2>/dev/null)"; then
        echo "  Gate Status:   reachable"
        # Show active leases if any
        local active_count
        active_count="$(echo "$rg_status" | grep -c '"status":\s*"approved"' 2>/dev/null || echo "0")"
        echo "  Active Leases: $active_count"
    else
        echo "  Gate Status:   unreachable"
    fi
    echo ""
}
