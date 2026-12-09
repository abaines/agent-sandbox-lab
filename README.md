# agent-sandbox-lab

Runs coding agents inside
[Anthropic's sandbox runtime (`srt`)](https://github.com/anthropic-experimental/sandbox-runtime),
with the sandbox's settings kept here, outside the repos the agents work on,
so an agent can't loosen its own sandbox.

## Prerequisites

Linux, or WSL2 on Windows, with:

- Node.js at the version `srt` requires
  (the `engines` field in its
  [package.json](https://github.com/anthropic-experimental/sandbox-runtime/blob/main/package.json)).
  Ubuntu's own `nodejs` package may be too old;
  [NodeSource's apt repository](https://github.com/nodesource/distributions)
  is one signed source of newer releases.
- `bubblewrap`, `socat` and `ripgrep`, which `srt` uses on Linux. On Ubuntu:

  ```
  sudo apt install bubblewrap socat ripgrep
  ```

Then install the pinned `srt` and Claude Code (its Linux x64 build), with install scripts off:

```
npm ci --ignore-scripts
```

## Usage

Start Claude Code from the folder it should work in:
that folder is the only one it can write to.

```
cd ~/agent-work/some-repo
/path/to/agent-sandbox-lab/run-claude.sh
```

The first run asks you to log in.
That login and Claude Code's settings stay in a folder of their own,
apart from any Claude Code you run outside the sandbox;
[run-claude.sh](run-claude.sh) says where.

To run any other command in the same sandbox, use [run-in-sandbox.sh](run-in-sandbox.sh):

```
/path/to/agent-sandbox-lab/run-in-sandbox.sh -c 'git status'
```

Each run starts from a clean environment, so tokens set in your shell don't come in.
The options at the top of the script grant one run extra reads, writes or variables.

Settings that stay the same from run to run go in `~/.config/agent-sandbox-lab/config.env`,
as `AGENT_SANDBOX_<SETTING>=value` lines.
[config.sh](config.sh) says how it's read, and each script's header lists the settings it uses.

## GitHub access

For the agent to push branches and open pull requests, give it a GitHub App's token,
not a person's or a machine account's:
the App reaches only the repos it's installed on, with only the permissions it was given,
and each token expires after an hour.

1. Register a GitHub App (Settings → Developer settings → GitHub Apps → New GitHub App):
   webhook off,
   repository permissions Contents and Pull requests (both read and write) and nothing else,
   and installable only on your account.
2. Generate its private key, and keep it on the host, outside every repo,
   readable only by you (`chmod 600`).
3. Install the App on the repos the agent works on, and only those.
4. Add the App's details, and its bot as who the agent commits as, to the config file:

   ```
   AGENT_SANDBOX_GITHUB_APP_CLIENT_ID=<the App's client ID>
   AGENT_SANDBOX_GITHUB_APP_INSTALLATION_ID=<the number at the end of the installation's URL>
   AGENT_SANDBOX_GITHUB_APP_KEY=~/.config/agent-sandbox-lab/<the private key>.pem
   AGENT_SANDBOX_GIT_USER_NAME=<app-slug>[bot]
   AGENT_SANDBOX_GIT_USER_EMAIL=<bot user ID>+<app-slug>[bot]@users.noreply.github.com
   ```

   The bot user ID is the `id` at `https://api.github.com/users/<app-slug>%5Bbot%5D`.
5. For pull requests, install `gh` on the host (on Ubuntu, `sudo apt install gh`).

`run-claude.sh` then gives every run a token, which git and `gh` in the sandbox use on their own;
[run-in-sandbox.sh](run-in-sandbox.sh) (`--github`) says how it's refreshed and revoked.

## Sandbox settings

[srt-settings.json](srt-settings.json) holds no names or paths of any one person or machine:

- **Reads:** all of `/mnt` (on WSL, every Windows drive), the home folder,
  the shared temp folders and the login session's runtime folder (`/run/user`) are hidden,
  except the folder the agent works in.
- **Writes:** only the folder the agent works in.
  `srt` itself also blocks writes to git hooks and config, `.vscode/`, shell startup files
  and other paths that run code outside the sandbox later
  (its [mandatory deny paths](
  https://github.com/anthropic-experimental/sandbox-runtime#mandatory-deny-paths-auto-protected-files)).
- **Network:** only the hosts the agent needs: Claude, GitHub and the Python package index.
  Everything else is refused at `srt`'s proxy.
