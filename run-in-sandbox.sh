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
# And once:
#   --github              give the command a GitHub App's token for as long as it runs (below)
#
# Settings that stay the same from run to run come from the config file (config.sh says how it's read).
# This script uses:
#   AGENT_SANDBOX_GITHUB_APP_CLIENT_ID, AGENT_SANDBOX_GITHUB_APP_INSTALLATION_ID,
#   AGENT_SANDBOX_GITHUB_APP_KEY        the App for --github, and the path of its private key
#   AGENT_SANDBOX_GITHUB_TOKEN_REFRESH  seconds between tokens (default 1800)
#   AGENT_SANDBOX_GIT_USER_NAME, AGENT_SANDBOX_GIT_USER_EMAIL
#                                       who git commits as inside the sandbox, if set
#
# On top of srt-settings.json, for every run:
# - a private run folder holds srt's network bridge sockets (srt/) and the command's temp folder (tmp/),
#   since the shared temp folders are hidden from the sandbox;
# - srt's own helper programs stay readable;
# - the command starts from a clean environment: only the variables passed below and with --env,
#   so a token set in the caller's shell doesn't come in;
# - git ignores the /dev/null covers srt puts on protected paths (sandbox-git-excludes),
#   so `git add -A` works;
# - git gets its github.com credentials from git-credential-github-token,
#   and `gh` is sandbox-gh, which sets GH_TOKEN before running the real gh;
#   both use a token only in a run with --github;
# - a bare `git push` pushes the current branch to one of the same name,
#   since `git push -u` can't record an upstream in the read-only .git/config.
#
# With --github, the App's private key stays outside the sandbox. A loop on the host mints a fresh token every $AGENT_SANDBOX_GITHUB_TOKEN_REFRESH seconds
# (default 1800; GitHub expires each one after an hour) into a file in the run folder,
# which the sandbox can read but not write; the command finds it in $AGENT_SANDBOX_GITHUB_TOKEN_FILE.
# When the command ends, every token the run minted is revoked.
set -euo pipefail

here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
srt="$here/node_modules/.bin/srt"
helpers="$here/node_modules/@anthropic-ai/sandbox-runtime/vendor"
git_excludes="$here/sandbox-git-excludes"
git_credentials="$here/git-credential-github-token"
gh_wrapper="$here/sandbox-gh"
# shellcheck source=config.sh
. "$here/config.sh"
load_agent_sandbox_config
refresh_seconds=${AGENT_SANDBOX_GITHUB_TOKEN_REFRESH:-1800}

usage() {
    echo "usage: run-in-sandbox.sh [--allow-read <path>] [--allow-write <path>] [--env NAME=value] [--github] [--] <command> [arguments...] | -c '<shell command>'" >&2
    exit 2
}

extra_paths=()
extra_env=()
github=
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
        --github)
            github=yes
            shift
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
refresher=
cleanup() {
    if declare -F stop_github_tokens > /dev/null; then
        stop_github_tokens
    fi
    rm -rf "$run_dir" "$settings"
}
trap cleanup EXIT
mkdir "$run_dir/srt" "$run_dir/tmp" "$run_dir/bin"
# Installed rather than run from the repo, which may not have kept its executable bit.
install -m 755 "$gh_wrapper" "$run_dir/bin/gh"

if [ -n "$github" ]; then
    # (No apostrophes in these messages: bash would read one as a quote.)
    : "${AGENT_SANDBOX_GITHUB_APP_CLIENT_ID:?run-in-sandbox: --github needs AGENT_SANDBOX_GITHUB_APP_CLIENT_ID}"
    : "${AGENT_SANDBOX_GITHUB_APP_INSTALLATION_ID:?run-in-sandbox: --github needs AGENT_SANDBOX_GITHUB_APP_INSTALLATION_ID}"
    : "${AGENT_SANDBOX_GITHUB_APP_KEY:?run-in-sandbox: --github needs AGENT_SANDBOX_GITHUB_APP_KEY}"

    # The sandbox reads the current token in github/;
    # the list of every token minted, for revoking them, stays where only the host can read it.
    mkdir "$run_dir/github"
    token_file="$run_dir/github/token"
    minted="$run_dir/github-minted"
    : > "$minted"

    # Writes the new token beside the old one, then renames it over it,
    # so a reader in the sandbox never sees half a token.
    mint_github_token() {
        node "$here/github-app-token.mjs" \
            "$AGENT_SANDBOX_GITHUB_APP_CLIENT_ID" "$AGENT_SANDBOX_GITHUB_APP_INSTALLATION_ID" \
            "$AGENT_SANDBOX_GITHUB_APP_KEY" > "$token_file.new" &&
            { cat "$token_file.new"; echo; } >> "$minted" &&
            mv -f "$token_file.new" "$token_file"
    }

    # A token goes to curl on stdin, not in its arguments, where other processes could see it.
    stop_github_tokens() {
        local token
        if [ -n "$refresher" ]; then
            kill "$refresher" 2> /dev/null || true
            wait "$refresher" 2> /dev/null || true
        fi
        while IFS= read -r token; do
            [ -n "$token" ] || continue
            printf 'Authorization: Bearer %s\n' "$token" |
                curl -sS -o /dev/null -X DELETE -H @- -H "Accept: application/vnd.github+json" \
                    https://api.github.com/installation/token || true
        done < "$minted"
    }

    mint_github_token
    (
        sleeper=
        trap 'kill "$sleeper" 2> /dev/null; exit 0' TERM
        while :; do
            sleep "$refresh_seconds" &
            sleeper=$!
            wait "$sleeper"
            mint_github_token ||
                echo "run-in-sandbox: couldn't refresh the GitHub token; the current one expires within the hour" >&2
        done
    ) &
    refresher=$!
    extra_paths+=(--read "$run_dir/github")
    extra_env+=(AGENT_SANDBOX_GITHUB_TOKEN_FILE="$token_file")
fi

# The run's temp folder is a sibling of srt's, not inside it:
# a read-only folder would cover a writable one nested in it.
node "$here/effective-settings.mjs" "$here/srt-settings.json" \
    --read "$helpers" \
    --read "$git_excludes" \
    --read "$git_credentials" \
    --read "$run_dir/srt" \
    --read "$run_dir/bin" \
    --write "$run_dir/tmp" \
    "${extra_paths[@]}" > "$settings"

# git's settings for the run, passed as GIT_CONFIG_* variables, which srt continues the numbering of.
git_settings=(
    core.excludesFile "$git_excludes"
    credential.helper "!sh '$git_credentials'"
    push.default current
)
if [ -n "${AGENT_SANDBOX_GIT_USER_NAME:-}" ]; then
    git_settings+=(user.name "$AGENT_SANDBOX_GIT_USER_NAME")
fi
if [ -n "${AGENT_SANDBOX_GIT_USER_EMAIL:-}" ]; then
    git_settings+=(user.email "$AGENT_SANDBOX_GIT_USER_EMAIL")
fi
git_env=(GIT_CONFIG_COUNT=$((${#git_settings[@]} / 2)))
for ((i = 0; i < ${#git_settings[@]} / 2; i++)); do
    git_env+=("GIT_CONFIG_KEY_$i=${git_settings[2 * i]}" "GIT_CONFIG_VALUE_$i=${git_settings[2 * i + 1]}")
done

status=0
env -i \
    HOME="$HOME" \
    USER="${USER:-}" \
    LOGNAME="${LOGNAME:-}" \
    PATH="$run_dir/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin" \
    LANG="${LANG:-C.UTF-8}" \
    TERM="${TERM:-dumb}" \
    SHELL=/bin/bash \
    TMPDIR="$run_dir/srt" \
    CLAUDE_CODE_TMPDIR="$run_dir/tmp" \
    "${git_env[@]}" \
    "${extra_env[@]}" \
    "$srt" --settings "$settings" "$@" || status=$?
exit "$status"
