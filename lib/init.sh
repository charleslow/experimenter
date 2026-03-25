#!/usr/bin/env bash
set -euo pipefail

# init.sh — Scaffold a new experiment directory

do_init() {
    local name="$1"
    local dir="$name"

    if [[ -d "$dir" ]]; then
        echo "Error: directory '$dir' already exists"
        exit 1
    fi

    echo "Scaffolding experiment: $name"

    mkdir -p "$dir/src"
    mkdir -p "$dir/data"

    # Create .gitignore for data/
    cat > "$dir/.gitignore" <<'EOF'
data/
EOF

    # Create experiment.toml
    local created_at
    created_at="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"

    cat > "$dir/experiment.toml" <<EOF
[experiment]
name = "$name"
description = ""
created_at = "$created_at"
sprint_counter = 0

[runtime]
base_image = "nvcr.io/nvidia/pytorch:24.01-py3"
default_gpu = "A100-40GB"
default_lease_minutes = 30

[resource_gate]
endpoint = "http://localhost:8420"
token_env = "EXPERIMENT_AGENT_TOKEN"

[agent]
model = "claude-sonnet-4-6"
EOF

    # Create concept.md template
    cat > "$dir/concept.md" <<'EOF'
# Experiment Concept

## Objective
<!-- What are you trying to achieve? -->

## Success Criteria
<!-- How will you measure success? -->

## Approach
<!-- Initial ideas on methodology -->

## Data
<!-- What data will you use? Where does it come from? -->

## Constraints
<!-- Time, compute, or other constraints -->
EOF

    # Create empty insights.md
    cat > "$dir/insights.md" <<'EOF'
# Insights

<!-- Accumulated verified knowledge from experiment sprints. -->
<!-- Updated by the agent at the end of each sprint. -->
EOF

    # Initialize git repo
    (
        cd "$dir"
        git init -q
        git add -A
        git commit -q -m "Initialize experiment: $name"
    )

    echo ""
    echo "Experiment scaffolded at ./$name"
    echo ""
    echo "Next steps:"
    echo "  1. cd $name"
    echo "  2. Edit concept.md to describe your experiment"
    echo "  3. Run: experiment run"
}
