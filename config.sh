# Reads agent-sandbox-lab's config file, for run-in-sandbox.sh and run-claude.sh to source:
#   $AGENT_SANDBOX_CONFIG, or by default ~/.config/agent-sandbox-lab/config.env
# It holds the settings that stay the same from run to run,
# as AGENT_SANDBOX_<SETTING>=value lines.
# The file is read as data, never run: blank lines and # comments are skipped,
# a value may be wrapped in '...' or "...", and a leading ~/ or $HOME/ is expanded.
# A variable already set in the environment wins over the file, so one run can override a setting.
# Secrets don't go in it: it holds the paths of the files they're in.

load_agent_sandbox_config() {
    local file=${AGENT_SANDBOX_CONFIG:-$HOME/.config/agent-sandbox-lab/config.env}
    local line key value number=0
    [ -f "$file" ] || return 0
    while IFS= read -r line || [ -n "$line" ]; do
        number=$((number + 1))
        line=${line%$'\r'}
        if [[ "$line" =~ ^[[:space:]]*(#.*)?$ ]]; then
            continue
        fi
        if [[ ! "$line" =~ ^(AGENT_SANDBOX_[A-Z0-9_]+)=(.*)$ ]]; then
            echo "agent-sandbox-lab: line $number of $file isn't AGENT_SANDBOX_<SETTING>=value" >&2
            return 1
        fi
        key=${BASH_REMATCH[1]}
        value=${BASH_REMATCH[2]}
        case $value in
            \'*\' | \"*\") value=${value:1:${#value}-2} ;;
        esac
        case $value in
            '~/'* | '$HOME/'*) value="$HOME/${value#*/}" ;;
        esac
        if [ -z "${!key+set}" ]; then
            printf -v "$key" '%s' "$value"
        fi
    done < "$file"
}
