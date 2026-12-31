# Linux x64 desktop acceptance

Use a disposable machine and a synthetic workspace. A manual release workflow
run builds a development version and keeps artifacts for 14 days. Download
the three archive artifacts and release-evidence from **one run** into one
directory. Check evidence/source.txt against the reviewed SHA. Keep SHA256SUMS
with the logs and screenshots. A tag rebuild changes version and bytes. Repeat
these checks on the exact public set before updating the website.

From the repository root on Linux x86_64 with bubblewrap, Xvfb, xdotool,
x11-utils and ImageMagick installed, choose an unused display number.

```bash
dist=$(realpath /path/to/verified-assets)
(cd "$dist" && sha256sum -c SHA256SUMS)
bash tools/exercise-release.sh "$dist" 73
```

Review the reported evidence directory. Both installed versions must match
the reviewed SHA. Inspect the two doctor logs for the correct ONNX provider,
sandbox and missing model guidance. The demo screenshot should show a session
and the engine screenshot should show First run. Neither should have fetched
a model. The CUDA provider check alone says nothing about execution on an
NVIDIA device. Record that separately with the driver, runtime, device and
actual Kev placement. The desktop uses CPU on either installation.

## Upgrade and recover

Use another fresh shell in a disposable Linux account. First download the
published v0.1.0 CPU tarball, install.sh and SHA256SUMS to a separate directory.
Keep both directories outside the test home. Allow at least 5 GiB for the
three required models and about 3 GiB more for optional Kev.

```bash
set -eu
dist=$(realpath /path/to/verified-assets)
old=$(realpath /path/to/v0.1.0)
(cd "$old" && sha256sum -c --ignore-missing SHA256SUMS)
(cd "$dist" && sha256sum -c SHA256SUMS)
unset CORVID_PREFIX CORVID_CONFIG DOTNET_BUNDLE_EXTRACT_BASE_DIR
export HOME="$(mktemp -d)"
export XDG_CONFIG_HOME="$HOME/.config" XDG_DATA_HOME="$HOME/.local/share"
export XDG_STATE_HOME="$HOME/.local/state" XDG_RUNTIME_DIR="$HOME/run" XDG_CACHE_HOME="$HOME/.cache"
export STARLING_MODELS="$HOME/models" CORVID__Models__Cache="$HOME/models"
export PATH="$HOME/.local/bin:$PATH" MALLOC_MMAP_THRESHOLD_=65536
mkdir -m700 "$HOME/run" "$HOME/play"
cd "$HOME/play"
CORVID_RELEASE_URL="file://$old" sh "$old/install.sh" --version v0.1.0
mkdir -p "$XDG_CONFIG_HOME/corvid"
echo '{}' > "$XDG_CONFIG_HOME/corvid/corvid.json"
corvid-vault init --key-provider file
echo 'drill-synthetic-64F5b-P9k3' | corvid-vault set qa --key-provider file
corvid model download qwen3.5-0.8b gliner2-base-v1 embeddinggemma-2
corvid doctor --thorough
echo 'Reply with the capital of France. No tools.' | corvid chat --session cli-paris
corvid traces export --session cli-paris --retention full > before.jsonl
sha256sum "$XDG_CONFIG_HOME/corvid/corvid.json" "$XDG_DATA_HOME/corvid-vault/store.bin" > before.sha
mkdir incomplete
ln -s "$dist/corvid-linux-x64.tar.gz" incomplete/
cp "$dist/SHA256SUMS" incomplete/
if CORVID_RELEASE_URL="file://$PWD/incomplete" sh "$dist/install.sh" --app; then exit 1; fi
corvid --version
sha256sum -c before.sha
export CORVID_RELEASE_URL="file://$dist"
sh "$dist/install.sh"
sh "$dist/install.sh" --app
corvid --version
sha256sum -c before.sha
corvid-vault list --key-provider file
corvid doctor --thorough
corvid traces export --session cli-paris --retention full > after.jsonl
corvid-app --session cli-paris
```

The file key provider is for synthetic fixtures only. Never use it for real
credentials. Compare the old user message and answer in both exports, allowing
for producer metadata changes. Check the Vault name, model integrity and
reopened session. In a fresh desktop session ask a simple question, watch its
Board state change and search by meaning using Ctrl+Shift+F. Restart and reopen
the result. Exercise a benign approval and deny it. Keep screenshots and the
app log. Interrupt one acquisition and retry the same model, then verify its
hash. Record degraded decisions if Kev is absent.

A missing asset, bad checksum or failed binary preflight should leave the
previous links usable. Correct the source and rerun the same verified installer
with the original prefix and options, including --app. After interruption
during link replacement, rerun before launching either program. The installer
does not atomically switch the entire prefix. Preserve configuration, model
cache and data directories, including Vault. Do not remove the data directory
to repair an installation.
