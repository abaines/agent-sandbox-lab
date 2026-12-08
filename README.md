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

Then install the pinned `srt`, with install scripts off:

```
npm ci --ignore-scripts
```
