// Prints an installation access token for a GitHub App, which GitHub expires after an hour.
// Run it on the host: the App's private key must stay where the sandbox can't read it,
// and only the short-lived token goes in.
// Usage: node github-app-token.mjs <client ID or App ID> <installation ID> <private key .pem>
import { createSign } from "node:crypto";
import { readFileSync } from "node:fs";

const [issuer, installationId, keyPath] = process.argv.slice(2);
if (!issuer || !installationId || !keyPath) {
    console.error("usage: node github-app-token.mjs <client ID or App ID> <installation ID> <private key .pem>");
    process.exit(2);
}

// The App proves who it is with a JWT signed by its private key.
// GitHub accepts one that lives at most 10 minutes;
// it starts a minute early to allow for clock drift.
const base64url = (text) => Buffer.from(text).toString("base64url");
const now = Math.floor(Date.now() / 1000);
const header = base64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
const claims = base64url(JSON.stringify({ iat: now - 60, exp: now + 540, iss: issuer }));
const signature = createSign("RSA-SHA256")
    .update(`${header}.${claims}`)
    .sign(readFileSync(keyPath), "base64url");

const response = await fetch(`https://api.github.com/app/installations/${installationId}/access_tokens`, {
    method: "POST",
    headers: {
        Accept: "application/vnd.github+json",
        Authorization: `Bearer ${header}.${claims}.${signature}`,
        "X-GitHub-Api-Version": "2022-11-28",
        "User-Agent": "agent-sandbox-lab",
    },
});
const body = await response.json();
if (!response.ok) {
    console.error(`github-app-token: GitHub answered ${response.status}: ${body.message}`);
    process.exit(1);
}
process.stdout.write(body.token);
