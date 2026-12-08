// Prints the srt settings for one run: this repo's srt-settings.json,
// plus the paths that depend on the machine and the run,
// so srt-settings.json itself names no one's paths.
// Usage: node effective-settings.mjs <srt-settings.json> <srt helpers folder> <srt run folder> <command temp folder>
import { readFileSync } from "node:fs";

const [settingsPath, helpersDir, srtRunDir, commandTempDir] = process.argv.slice(2);
const settings = JSON.parse(readFileSync(settingsPath, "utf8"));
const filesystem = settings.filesystem;

// srt runs its own helper programs inside the sandbox, and its network bridge sockets
// live in its run folder, so both must stay readable even where the settings hide their parents.
filesystem.allowRead = [...(filesystem.allowRead ?? []), helpersDir, srtRunDir];
// The command's own temp folder (its TMPDIR): a sibling of srt's run folder, not inside it,
// since a read-only folder would cover a writable one nested in it.
filesystem.allowWrite = [...(filesystem.allowWrite ?? []), commandTempDir];

process.stdout.write(JSON.stringify(settings, null, 2));
