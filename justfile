set shell := ["bash", "-euo", "pipefail", "-c"]

[private]
default:
    @just --list --unsorted

# --- Development & Execution ---

[group('dev')]
run-vm HOSTNAME='polaris': (build-vm HOSTNAME)
    ./result/bin/run-{{HOSTNAME}}-vm

alias run := run-vm

[group('dev')]
build-vm HOSTNAME='polaris':
    nixos-rebuild build-vm --flake .#{{HOSTNAME}}-vm

alias build := build-vm

# --- Quality & Formatting ---

[group('quality')]
fmt:
    nixfmt . 2>/dev/null

# Run tests and flake checks
[group('quality')]
check: fmt
    nix flake check

alias test := check # alias check to test due to habit

# --- Nix Maintenance ---

# Update flake inputs (or a single input: `just update nixpkgs`)
[group('nix')]
update input="":
    @if [ -z "{{input}}" ]; then \
        nix flake update; \
    else \
        nix flake update {{input}}; \
    fi

# Clean build artifacts and result symlinks
[group('nix')]
clean:
    rm -rf result result-*

