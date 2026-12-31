#!/usr/bin/env bash
# Usage: bash tools/exercise-release.sh <verified release directory> <unused Xvfb number>
# Requires tools/ui-harness.sh dependencies. No model acquisition or external services.
set -euo pipefail
dist=$(realpath "${1:?release directory}")
n=${2:?unused Xvfb number}
[[ $n =~ ^[1-9][0-9]*$ && ! -e /tmp/.X11-unix/X$n ]] || exit 2
harness=$(realpath "$(dirname "$0")/ui-harness.sh")
(cd "$dist" && sha256sum -c SHA256SUMS)
root=$(mktemp -d)
echo "Evidence and disposable homes in $root"
cd "$root"
export CORVID_RELEASE_URL=file://$dist CORVID_APP_RENDERER=software UI_HARNESS_STATE=$root/ui
unset CORVID_PREFIX CORVID_CONFIG DOTNET_BUNDLE_EXTRACT_BASE_DIR
ui() { local cmd=$1; shift; bash "$harness" "$cmd" "$n" "$@"; }
for variant in cuda cpu; do
    export HOME=$root/$variant
    export XDG_DATA_HOME=$HOME/.local/share XDG_CONFIG_HOME=$HOME/.config XDG_RUNTIME_DIR=$HOME/run
    export XDG_STATE_HOME=$HOME/.local/state XDG_CACHE_HOME=$HOME/.cache
    export STARLING_MODELS=$HOME/models CORVID__Models__Cache=$HOME/models
    mkdir -m700 "$HOME" "$HOME/run" "$HOME/models"
    opts=(--cuda)
    if [[ $variant == cpu ]]; then opts=(--app); fi
    sh "$dist/install.sh" "${opts[@]}" | tee "$variant-install.log"
    bin=$HOME/.local/bin
    readlink -e "$bin/corvid" "$bin/corvid-vault"
    "$bin/corvid" --version | tee "$variant-version.log"
    status=0
    "$bin/corvid" doctor > "$variant-doctor.log" 2>&1 || status=$?
    echo "doctor $variant status $status"
    grep -q 'corvid model download qwen3.5-0.8b' "$variant-doctor.log"
    grep -q 'corvid-sandbox' "$variant-doctor.log"
    grep -Fq "${variant^^} build:" "$variant-doctor.log"
done
# A mirror missing the optional app must leave a CLI installation usable.
mkdir mirror
ln -s "$dist/corvid-linux-x64.tar.gz" mirror/
cp "$dist/SHA256SUMS" mirror/
export CORVID_RELEASE_URL=file://$root/mirror
if sh "$dist/install.sh" --app > absent.log 2>&1; then exit 1; fi
grep -q 'could not download .*corvid-app-linux-x64.tar.gz' absent.log
printf 'bad  corvid-linux-x64.tar.gz\n' > mirror/SHA256SUMS
if sh "$dist/install.sh" > checksum.log 2>&1; then exit 1; fi
grep -q 'checksum mismatch' checksum.log
"$bin/corvid" --version | cmp - cpu-version.log
grep -q 'corvid-app.*installed' cpu-doctor.log
readlink -e "$bin/corvid-app"
grep -Fx "Exec=\"$bin/corvid-app\"" "$HOME/.local/share/applications/corvid-app.desktop"
ui start
trap 'ui stop --xvfb' EXIT
for mode in demo engine; do
    ui launch 1440x900 -- "$bin/corvid-app" "--$mode"
    ui shot "$root/$mode.png"
    ui alive
    ui stop
    cp "$UI_HARNESS_STATE/app-$n.log" "$mode.log"
    [[ -z $(find "$STARLING_MODELS" -type f -print -quit) ]]
done
