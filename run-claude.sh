#!/bin/bash
# Runs Claude Code inside the sandbox (run-in-sandbox.sh), from the current folder.
# Claude keeps its login and settings in a folder of its own, outside every repo
# and apart from any Claude Code you run outside the sandbox:
#   AGENT_SANDBOX_CLAUDE_HOME in the config file (config.sh),
#   or by default ~/.local/share/agent-sandbox-lab/claude
# Every run installs agent.md there as Claude's user-level CLAUDE.md,
# so Claude knows what the sandbox changes (replacing any edits to it).
# If the config file sets up a GitHub App, Claude also gets a GitHub token for as long as it runs
# (run-in-sandbox.sh --github).
#
# Usage: run-claude.sh [claude arguments...]
set -euo pipefail

here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
# shellcheck source=config.sh
. "$here/config.sh"
load_agent_sandbox_config
claude_dir="$here/node_modules/@anthropic-ai/claude-code-linux-x64"
claude_home=${AGENT_SANDBOX_CLAUDE_HOME:-$HOME/.local/share/agent-sandbox-lab/claude}

if [ ! -x "$claude_dir/claude" ]; then
    echo "run-claude: Claude Code isn't installed; run 'npm ci --ignore-scripts' in $here" >&2
    exit 1
fi
mkdir -p "$claude_home"
chmod 700 "$claude_home"
install -m 644 "$here/agent.md" "$claude_home/CLAUDE.md"

github_options=()
if [ -n "${AGENT_SANDBOX_GITHUB_APP_CLIENT_ID:-}" ]; then
    github_options=(--github)
fi

# Claude's arguments go to srt as one quoted shell command,
# so srt's own option parser never sees them.
exec bash "$here/run-in-sandbox.sh" \
    --allow-read "$claude_dir" \
    --allow-write "$claude_home" \
    --env CLAUDE_CONFIG_DIR="$claude_home" \
    --env CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1 \
    "${github_options[@]}" \
    -- -c "$(printf '%q ' "$claude_dir/claude" "$@")"
