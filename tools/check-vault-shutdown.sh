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
    # Wait for a successful connection, then signal the foreground child with SIGINT enabled.
    python3 - "$vault" "$HOME/corvid-vault/vault.sock" <<'PYTHON'
import socket
import signal
import subprocess
import sys
import time

address = sys.argv[2]
with subprocess.Popen([sys.argv[1], "serve", "--key-provider", "file"]) as server:
    try:
        deadline = time.monotonic() + 10
        while True:
            if server.poll() is not None:
                raise SystemExit("Vault exited before accepting connections")
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                raise SystemExit("Vault did not accept a connection before the deadline")
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as client:
                client.settimeout(remaining)
                try:
                    client.connect(address)
                    break
                except (FileNotFoundError, ConnectionRefusedError):
                    time.sleep(0.05)
        print("Vault connection established, sending SIGINT", flush=True)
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
