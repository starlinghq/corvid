#!/usr/bin/env bash
# Verify native Vault can handle Ctrl+C and restart using only synthetic state.
set -euo pipefail
vault=$(realpath "${1:?path to corvid-vault}")
fixture=$(mktemp -d)
export HOME=$fixture
export XDG_CONFIG_HOME=$HOME/config XDG_DATA_HOME=$HOME/data XDG_RUNTIME_DIR=$HOME
trap 'rm -rf -- "$fixture"' EXIT
"$vault" init --key-provider file
echo 'fixture-F4wRG8S9-8x7y' | "$vault" set qa --key-provider file
for attempt in 1 2; do
    echo "Vault start $attempt"
    # timeout runs the child in the foreground with SIGINT enabled, unlike a shell background job.
    timeout --preserve-status --signal=INT --kill-after=5s 2s "$vault" serve --key-provider file
    test ! -e "$HOME/corvid-vault/vault.sock"
    "$vault" list --key-provider file | grep '^qa '
done
