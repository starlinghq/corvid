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
    # Wait for the actual socket, then signal the foreground child with SIGINT enabled.
    python3 - "$vault" "$HOME/corvid-vault/vault.sock" <<'PYTHON'
import pathlib
import signal
import subprocess
import sys
import time

sock = pathlib.Path(sys.argv[2])
with subprocess.Popen([sys.argv[1], "serve", "--key-provider", "file"]) as server:
    try:
        deadline = time.monotonic() + 10
        while not sock.is_socket():
            if server.poll() is not None or time.monotonic() >= deadline:
                raise SystemExit("Vault failed to open its socket")
            time.sleep(0.05)
        print("Vault socket present, sending SIGINT", flush=True)
        server.send_signal(signal.SIGINT)
        if server.wait(timeout=5) != 0:
            raise SystemExit("Vault shutdown failed")
    finally:
        if server.poll() is None:
            server.kill()
PYTHON
    test ! -e "$HOME/corvid-vault/vault.sock"
    "$vault" list --key-provider file | grep '^qa '
done
