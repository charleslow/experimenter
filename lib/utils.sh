#!/usr/bin/env bash
# utils.sh — Shared utility functions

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
