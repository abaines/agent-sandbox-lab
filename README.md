# agent-sandbox-lab

Runs coding agents inside
[Anthropic's sandbox runtime (`srt`)](https://github.com/anthropic-experimental/sandbox-runtime),
with the sandbox's settings kept here, outside the repos the agents work on,
so an agent can't loosen its own sandbox.

## Prerequisites

Linux, or WSL2 on Windows, with:

- Node.js at the version `srt` requires
  (the `engines` field in its [package.json](https://github.com/anthropic-experimental/sandbox-runtime/blob/main/package.json)).
  Ubuntu's own `nodejs` package may be too old;
  [NodeSource's apt repository](https://github.com/nodesource/distributions) is one signed source of newer releases.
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

## Sandbox settings

[srt-settings.json](srt-settings.json) holds no names or paths of any one person or machine:

- **Reads:** all of `/mnt` (on WSL, every Windows drive), the home folder,
  the shared temp folders and the login session's runtime folder (`/run/user`) are hidden,
  except the folder the agent works in.
- **Writes:** only the folder the agent works in.
  `srt` itself also blocks writes to git hooks and config, `.vscode/`, shell startup files
  and other paths that run code outside the sandbox later
  (its [mandatory deny paths](https://github.com/anthropic-experimental/sandbox-runtime#mandatory-deny-paths-auto-protected-files)).
- **Network:** only the hosts the agent needs: Claude, GitHub and the Python package index.
  Everything else is refused at `srt`'s proxy.
