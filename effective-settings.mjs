// Prints the srt settings for one run: this repo's srt-settings.json,
// plus the paths that depend on the machine and the run,
// so srt-settings.json itself names no one's paths.
// Usage: node effective-settings.mjs <srt-settings.json> [--read <path>]... [--write <path>]...
//   --read   re-allows reading a path, even where the settings hide its parent
//   --write  allows writing a path (which can then also be read)
import { readFileSync } from "node:fs";

const [settingsPath, ...options] = process.argv.slice(2);
const reads = [];
const writes = [];
for (let i = 0; i < options.length; i += 2) {
    const [flag, path] = [options[i], options[i + 1]];
    if (path === undefined || (flag !== "--read" && flag !== "--write")) {
        console.error(`effective-settings: expected --read <path> or --write <path>, got: ${options.slice(i).join(" ")}`);
        process.exit(2);
    }
    (flag === "--read" ? reads : writes).push(path);
}

const settings = JSON.parse(readFileSync(settingsPath, "utf8"));
const filesystem = settings.filesystem;
filesystem.allowRead = [...(filesystem.allowRead ?? []), ...reads];
filesystem.allowWrite = [...(filesystem.allowWrite ?? []), ...writes];

process.stdout.write(JSON.stringify(settings, null, 2));
