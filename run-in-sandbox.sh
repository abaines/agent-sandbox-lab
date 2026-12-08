#!/bin/bash
# Runs a command inside Anthropic's sandbox runtime (srt) with this repo's srt-settings.json.
# The current folder is the one the command can write to.
#
# Usage: run-in-sandbox.sh <command> [arguments...]
#        run-in-sandbox.sh -c '<shell command>'
#
# On top of srt-settings.json, for this run only:
# - a private run folder holds srt's network bridge sockets (srt/) and the command's temp folder (tmp/),
#   since the shared temp folders are hidden from the sandbox;
# - srt's own helper programs stay readable (effective-settings.mjs adds both);
# - the command starts from a clean environment: only the variables passed below,
#   so a token set in the caller's shell doesn't come in.
set -euo pipefail

here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
srt="$here/node_modules/.bin/srt"
helpers="$here/node_modules/@anthropic-ai/sandbox-runtime/vendor"

if [ ! -x "$srt" ]; then
    echo "run-in-sandbox: srt isn't installed; run 'npm ci --ignore-scripts' in $here" >&2
    exit 1
fi
if [ "$#" -eq 0 ]; then
    echo "usage: run-in-sandbox.sh <command> [arguments...] | -c '<shell command>'" >&2
    exit 2
fi

run_dir=$(mktemp -d "${TMPDIR:-/tmp}/agent-sandbox-run.XXXXXX")
settings=$(mktemp "${TMPDIR:-/tmp}/agent-sandbox-settings.XXXXXX")
trap 'rm -rf "$run_dir" "$settings"' EXIT
mkdir "$run_dir/srt" "$run_dir/tmp"

node "$here/effective-settings.mjs" "$here/srt-settings.json" "$helpers" "$run_dir/srt" "$run_dir/tmp" > "$settings"

status=0
env -i \
    HOME="$HOME" \
    USER="${USER:-}" \
    LOGNAME="${LOGNAME:-}" \
    PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin" \
    LANG="${LANG:-C.UTF-8}" \
    TERM="${TERM:-dumb}" \
    SHELL=/bin/bash \
    TMPDIR="$run_dir/srt" \
    CLAUDE_CODE_TMPDIR="$run_dir/tmp" \
    "$srt" --settings "$settings" "$@" || status=$?
exit "$status"
