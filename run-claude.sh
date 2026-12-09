#!/bin/bash
# Runs Claude Code inside the sandbox (run-in-sandbox.sh), from the current folder.
# Claude keeps its login and settings in a folder of its own, outside every repo
# and apart from any Claude Code you run outside the sandbox:
#   $AGENT_SANDBOX_CLAUDE_HOME, or by default ~/.local/share/agent-sandbox-lab/claude
# Every run installs agent.md there as Claude's user-level CLAUDE.md,
# so Claude knows what the sandbox changes (replacing any edits to it).
# If a GitHub App is configured, Claude also gets a GitHub token for as long as it runs
# (run-in-sandbox.sh --github-app):
#   $AGENT_SANDBOX_GITHUB_APP, or by default ~/.config/agent-sandbox-lab/github-app.env
#
# Usage: run-claude.sh [claude arguments...]
set -euo pipefail

here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
claude_dir="$here/node_modules/@anthropic-ai/claude-code-linux-x64"
claude_home=${AGENT_SANDBOX_CLAUDE_HOME:-$HOME/.local/share/agent-sandbox-lab/claude}
github_app=${AGENT_SANDBOX_GITHUB_APP:-$HOME/.config/agent-sandbox-lab/github-app.env}

if [ ! -x "$claude_dir/claude" ]; then
    echo "run-claude: Claude Code isn't installed; run 'npm ci --ignore-scripts' in $here" >&2
    exit 1
fi
mkdir -p "$claude_home"
chmod 700 "$claude_home"
install -m 644 "$here/agent.md" "$claude_home/CLAUDE.md"

github_options=()
if [ -f "$github_app" ]; then
    github_options=(--github-app "$github_app")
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
