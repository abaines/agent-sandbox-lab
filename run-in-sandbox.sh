#!/bin/bash
# Runs a command inside Anthropic's sandbox runtime (srt) with this repo's srt-settings.json.
# The current folder is the one the command can write to.
#
# Usage: run-in-sandbox.sh [options] [--] <command> [arguments...]
#        run-in-sandbox.sh [options] [--] -c '<shell command>'
# Options, each repeatable, for what one kind of run needs on top of the settings:
#   --allow-read <path>   make a path readable, even where the settings hide its parent
#   --allow-write <path>  make a path writable (and readable)
#   --env NAME=value      add a variable to the command's clean environment
#
# On top of srt-settings.json, for every run:
# - a private run folder holds srt's network bridge sockets (srt/) and the command's temp folder (tmp/),
#   since the shared temp folders are hidden from the sandbox;
# - srt's own helper programs stay readable;
# - the command starts from a clean environment: only the variables passed below and with --env,
#   so a token set in the caller's shell doesn't come in;
# - git ignores the /dev/null covers srt puts on protected paths (sandbox-git-excludes),
#   so `git add -A` works.
set -euo pipefail

here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
srt="$here/node_modules/.bin/srt"
helpers="$here/node_modules/@anthropic-ai/sandbox-runtime/vendor"
git_excludes="$here/sandbox-git-excludes"

usage() {
    echo "usage: run-in-sandbox.sh [--allow-read <path>] [--allow-write <path>] [--env NAME=value] [--] <command> [arguments...] | -c '<shell command>'" >&2
    exit 2
}

extra_paths=()
extra_env=()
while [ "$#" -gt 0 ]; do
    case "$1" in
        --allow-read)
            [ "$#" -ge 2 ] || usage
            extra_paths+=(--read "$2")
            shift 2
            ;;
        --allow-write)
            [ "$#" -ge 2 ] || usage
            extra_paths+=(--write "$2")
            shift 2
            ;;
        --env)
            [ "$#" -ge 2 ] && [[ "$2" == *=* ]] || usage
            extra_env+=("$2")
            shift 2
            ;;
        --)
            shift
            break
            ;;
        *)
            break
            ;;
    esac
done
[ "$#" -gt 0 ] || usage

if [ ! -x "$srt" ]; then
    echo "run-in-sandbox: srt isn't installed; run 'npm ci --ignore-scripts' in $here" >&2
    exit 1
fi

run_dir=$(mktemp -d "${TMPDIR:-/tmp}/agent-sandbox-run.XXXXXX")
settings=$(mktemp "${TMPDIR:-/tmp}/agent-sandbox-settings.XXXXXX")
trap 'rm -rf "$run_dir" "$settings"' EXIT
mkdir "$run_dir/srt" "$run_dir/tmp"

# The run's temp folder is a sibling of srt's, not inside it:
# a read-only folder would cover a writable one nested in it.
node "$here/effective-settings.mjs" "$here/srt-settings.json" \
    --read "$helpers" \
    --read "$git_excludes" \
    --read "$run_dir/srt" \
    --write "$run_dir/tmp" \
    "${extra_paths[@]}" > "$settings"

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
    GIT_CONFIG_COUNT=1 \
    GIT_CONFIG_KEY_0=core.excludesFile \
    GIT_CONFIG_VALUE_0="$git_excludes" \
    "${extra_env[@]}" \
    "$srt" --settings "$settings" "$@" || status=$?
exit "$status"
