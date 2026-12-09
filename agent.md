# Working inside a sandbox

You're running inside a sandbox.
It changes what you can do, and some of what you see.
If a limit below blocks a task, stop and say which one, instead of looking for a way around it.

## Files

- You can write only in the folder you were started in.
  The rest of the home folder and the shared temp folders are hidden.
- Git hooks, `.git/config`, `.vscode/`, `.idea/`,
  `.claude/commands/`, `.claude/agents/`, `.mcp.json`
  and shell startup files such as `.bashrc` can't be written.
  If a task needs one changed, say so in your summary or pull request.
- Where one of those names doesn't exist yet in the working folder,
  the sandbox covers it with a placeholder, which disappears when the run ends.
  Don't commit, delete or report them.

## Git and GitHub

- The git excludes file (`core.excludesFile`) belongs to the sandbox, not to the repo:
  it only hides the placeholders above.
  When you decide what a repo's `.gitignore` needs, ignore it:
  a clone outside the sandbox doesn't have it.
- Your git name and email are set outside the sandbox. Don't change them.
- `git push -u` can't record an upstream, because `.git/config` is read-only.
  A bare `git push` pushes the current branch to a branch of the same name.
- When the run has a GitHub token, git over HTTPS and `gh` use it on their own.
  It's replaced before it expires, so never copy it into a file, a variable or a command.
- Follow the repo's own instructions (its `AGENTS.md` or `CLAUDE.md`)
  for branches and pull requests.

## Network

- Only a few hosts are reachable, such as Claude, GitHub and the Python package index.
  A refused connection to anything else is the sandbox, not an outage.
