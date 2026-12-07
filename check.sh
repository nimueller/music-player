#!/usr/bin/env bash
# The repository's checks, run by CI (.github/workflows/check.yml). The tools
# come from the flake's devShell, so from the nixpkgs in flake.lock. The
# formatters fix what they complain about:
#   cargo fmt
#   nix fmt
#   shfmt --write .
#   git ls-files -z '*.qml' | xargs -0 qmlformat -i
set -uo pipefail
cd "$(dirname "$(readlink -f "$0")")" || exit 1

if [ -z "${CHECK_SH_TOOLS:-}" ]; then
    exec env CHECK_SH_TOOLS=1 nix develop .# --command "$0" "$@"
fi

status=0

step() {
    echo "== $1"
    shift
    if ! "$@"; then
        status=1
    fi
}

# shellcheck disable=SC2329 # called through step
node_syntax() {
    local script
    local result=0
    for script in pear/*.js; do
        node --check "$script" || result=1
    done
    return "$result"
}

# shellcheck disable=SC2329 # called through step
qml_format() {
    local file
    local result=0
    while IFS= read -r -d '' file; do
        if ! diff --unified "$file" <(qmlformat "$file"); then
            result=1
        fi
    done < <(git ls-files -z '*.qml')
    return "$result"
}

step "cargo fmt" cargo fmt --check
step "cargo clippy" cargo clippy --all-targets --locked -- -D warnings
step "cargo test" cargo test --locked
step "node --check" node_syntax
step "node tests" node --test tests/*.mjs
step "shellcheck" shellcheck ./*.sh
step "shfmt" shfmt --diff .
step "nixfmt" nixfmt --check ./*.nix
step "qmlformat" qml_format

if ((status == 0)); then
    echo "All checks passed"
fi
exit "$status"
