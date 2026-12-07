set ignore-comments := true

# List the recipes.
[private]
default:
    @just --list --unsorted

# Run the CI jobs (the MSRV and current-dependencies jobs are not).
ci: fmt clippy test package doc audit deny browser-build test-browser

# Check formatting.
fmt:
    cargo fmt --all --check

# Run clippy.
clippy:
    cargo clippy --workspace --all-targets --locked -- --deny warnings

# The workspace run exercises the facade with `syntax-highlighting`, because the fixture enables it;
# the facade-only run covers the default, feature-off path.
[doc("Run the native test suite, with and without syntax highlighting.")]
test:
    cargo test --workspace --all-targets --locked
    cargo test --package dioxus-registry-preview --all-targets --locked
    cargo test --workspace --doc --locked

# `cargo publish` without uploading, as the Release workflow packages: catches files missing from
# the packages and dev-dependencies that `cargo publish` strips.
[doc("Build the published crates from their packaged sources.")]
package:
    cargo publish --dry-run --workspace --locked

# Build the documentation, denying rustdoc warnings.
[env("RUSTDOCFLAGS", "--deny warnings")]
doc:
    cargo doc --workspace --no-deps --locked

# Audit Cargo.lock for vulnerable crates.
audit:
    cargo audit

# Check advisories, bans, licenses and sources.
deny:
    cargo deny --locked check

# Build the fixture Registries' Previews into target/dx for `just test-browser`.
browser-build:
    dx build --package docs-registry-fixture --bin fixture-preview --features web --platform web --release
    dx build --package docs-registry-fixture --bin custom-home-preview --features web --platform web --release

# The DOM protocol, the Playwright helpers and the default chrome, on chromium. The specs run in the
# Playwright image of the `@playwright/test` version tests/browser/package-lock.json pins, which
# ships the browsers that release was tested against, so Docker (or Podman) has to be running.
# Arguments go to `playwright test`.
[doc("Drive the built fixture Previews (`just browser-build`) with the browser specs.")]
[positional-arguments]
test-browser *args:
    #!/usr/bin/env bash
    set -euo pipefail

    version="$(jq --raw-output --exit-status '.packages["node_modules/@playwright/test"].version' tests/browser/package-lock.json)"

    # Rootless Podman maps `--user` to a subordinate ID that cannot write to the checkout;
    # keep-id maps the caller's own instead. Docker has no such option and needs none.
    userns=()
    if docker version 2>/dev/null | grep -qi podman; then
        userns=(--userns=keep-id)
    fi

    # The helper package (the repository root) resolves `@playwright/test` from its own
    # node_modules, so both installs happen in the container.
    docker run --rm --init \
        "${userns[@]}" \
        --platform linux/amd64 \
        --ipc=host \
        --volume "$PWD:/repo" \
        --workdir /repo/tests/browser \
        --user "$(id -u):$(id -g)" \
        --env HOME=/tmp \
        --env CI \
        "mcr.microsoft.com/playwright:v$version-noble" \
        sh -c 'npm ci --prefix /repo --no-audit --no-fund && npm ci --no-audit --no-fund && exec npx playwright test "$@"' playwright "$@"
