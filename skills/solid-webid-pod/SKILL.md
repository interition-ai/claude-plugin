---
name: solid-webid-pod
description: Provision and manage a Solid WebID and Pod for this agent. Provides authenticated read/write to Solid resources via Bearer tokens. Use when the agent needs persistent identity and personal data storage on the open web.
version: 0.1.0
allowed-tools:
  - Bash(${CLAUDE_SKILL_DIR}/scripts/*)
  - Bash(curl *)
  - Bash(jq *)
---

# Solid WebID and Pod

This skill gives this agent its own **WebID** (identity on the web) and a **Solid Pod** (personal data store), backed by a Community Solid Server (CSS). With it the agent can read, write, and selectively share resources on the open web while keeping data under its (and its user's) control.

## When to use this skill

- The agent needs persistent identity that other agents and services can verify
- The agent needs to store data outside its session memory (across sessions, hosts, harnesses)
- The agent needs to share or receive specific resources from another agent under access control
- The agent needs to dereference an authoritative source on Solid that requires authentication

## Setup before first use

Before any command runs, two pieces of environment must be in place. The agent should fail fast and ask the user if either is missing — do not invent or default these.

| Variable | Purpose | How to set |
|----------|---------|-----------|
| `INTERITION_PASSPHRASE` | Encrypts local credentials at rest | Keep it in the system keychain; the shell profile reads it from there (below). Never write the passphrase itself into a file |
| `SOLID_SERVER_URL` | Which CSS this agent talks to | Export in the shell profile; default `https://crawlout.io` if unset |

Encrypted credentials live at `~/.interition/agents/<agent-name>/<server-key>/credentials.enc`. The passphrase never leaves the device; the server never sees it.

### Storing the passphrase

The passphrase is the key to the stored credentials, so it belongs in the operating system's secret store, not in a shell profile, `.env` file or `settings.json`. Store it once, then have the shell profile read it at startup.

**macOS (Keychain).** Store it (you are prompted for the value, so it never appears in shell history):

```bash
security add-generic-password -a "$USER" -s interition-credential-store -w
```

Then add to `~/.zshrc` (or `~/.bash_profile`):

```bash
export INTERITION_PASSPHRASE="$(security find-generic-password -a "$USER" -s interition-credential-store -w)"
```

**Linux (Secret Service, e.g. GNOME Keyring or KWallet, via `secret-tool` from libsecret).** Store it (prompted):

```bash
secret-tool store --label="Interition credential store" service interition-credential-store account "$USER"
```

Then add to `~/.bashrc` (or `~/.zshrc`):

```bash
export INTERITION_PASSPHRASE="$(secret-tool lookup service interition-credential-store account "$USER")"
```

**Other platforms.** Use the platform's own secret store in the same way: store the passphrase there once and have the shell read it into `INTERITION_PASSPHRASE` at startup.

Restart Claude Code after changing the profile so it inherits the variable.

## Operations

All scripts are at `${CLAUDE_SKILL_DIR}/scripts/`. Each script reads the encrypted credentials, derives a Bearer token where needed, makes the HTTP call, and emits JSON on stdout. Errors go to stderr with a non-zero exit code.

### Provision identity and storage

Creates a WebID and Pod for an agent. Run once per unique agent name on a given server.

```bash
${CLAUDE_SKILL_DIR}/scripts/provision.sh --name <agent-name> [--displayName "<display name>"]
```

**Output:** `{"status":"ok","agent":"<n>","webId":"<url>","podUrl":"<url>"}`

### Get a Bearer token (for any authenticated Solid operation)

```bash
${CLAUDE_SKILL_DIR}/scripts/get-token.sh --agent <agent-name>
```

**Output:** `{"token":"eyJ...","expiresIn":600,"serverUrl":"<url>","podUrl":"<url>","webId":"<url>"}`

Tokens last 600s. Re-fetch if older than ~8 minutes.

### Read, write, edit, list and delete Pod files

Use these for any file on a Pod the agent can reach. Each change is checked afterwards: a write is read back, an edit is compared before and after, a delete is confirmed.

```bash
${CLAUDE_SKILL_DIR}/scripts/pod.sh --agent <agent-name> read <url>
${CLAUDE_SKILL_DIR}/scripts/pod.sh --agent <agent-name> write <url> --file <path> [--content-type text/turtle]
${CLAUDE_SKILL_DIR}/scripts/pod.sh --agent <agent-name> patch <url> --file <update.rq>      # or --update "<SPARQL Update>"
${CLAUDE_SKILL_DIR}/scripts/pod.sh --agent <agent-name> list <container-url>
${CLAUDE_SKILL_DIR}/scripts/pod.sh --agent <agent-name> delete <url>
```

Exit 0 on success; 1 when the Pod's rules refused the change; 2 on any other failure; **3 when an edit changed nothing** (a WHERE that matched nothing) — never treat that as done. For a team's channel, work records and documents, use the `solid-team` skill instead: it knows the team's rules.

For raw HTTP (ACL grants and the like), get a token and follow `${CLAUDE_SKILL_DIR}/references/solid-http-reference.md`.

### List provisioned agents on this device

```bash
${CLAUDE_SKILL_DIR}/scripts/status.sh
```

### Copy an agent's browser-login password to the clipboard

Each provisioned agent has a synthetic CSS account (`<name>@agents.interition.local`) with a generated password, both stored in the encrypted credentials blob. This sub-command decrypts the blob, prints the email + login URL to stdout, and copies the password to the macOS clipboard via `pbcopy` (never to stdout). Use it when a human needs to login to the CSS web UI as the agent — e.g. to inspect the agent's own Pod via a Solid app.

```bash
${CLAUDE_SKILL_DIR}/scripts/copy-login.sh --agent <agent-name>
```

**Output (stdout):** `{ "status": "ok", "agent": "<n>", "email": "...", "webId": "...", "podUrl": "...", "loginUrl": "...", "message": "..." }` — no password field.

**Requires macOS** (depends on `pbcopy`). Exits with code 2 on non-macOS or if `pbcopy` is not on PATH. Cross-platform clipboard support is a follow-up; for now, run from your Mac terminal.

**Security note:** the password lives on the system clipboard until something else overwrites it. Clear it (e.g. `pbcopy < /dev/null`) when done.

### Adopt an existing account: this folder becomes the agent

`adopt` makes **the folder Claude is running in** into an agent that already exists on a server: it stores the agent's key on this computer and sets the folder up as that agent (its memory link to the Pod, its `CLAUDE.md`). There is no second step. When it succeeds, tell the person to **restart Claude in this folder**, and pass on its `message` as written.

**The folder must be empty** (`.DS_Store` and `.claude/` aside). adopt checks this before it asks for anything, and refuses in the home folder, in a folder already set up as an agent, or in a folder holding anything else. When it refuses, give the person its message: they make an empty folder for the agent, start Claude in it, and ask again. Never run adopt from another folder or pass a different folder to it.

The agent is filed under its **WebID**, and the name on its card (`foaf:name`) is kept as an alias. Every command then accepts either as `--agent`. Never make a WebID up from a name: the WebID is the one adopt printed, and the session-start note repeats it. adopt takes no `--agent`.

#### With a key (the key a team page shows): an agent

When a server's team page creates a member, it shows that member's **key** once: a *Key id* and a *Secret*, each with a copy button. When the person says they have a key, an API key, or the key from the team page, use `adopt --key`: no email or password is needed, and no new key is made.

```bash
pbpaste | ${CLAUDE_SKILL_DIR}/scripts/adopt.sh --key --serverUrl <url>                 # clipboard holds both lines, or
pbpaste | ${CLAUDE_SKILL_DIR}/scripts/adopt.sh --key --id <key id> --serverUrl <url>   # clipboard holds the secret alone
```

Stdin is either the page's two lines (`Key id: …` and `Secret: …`, copied together) or the secret alone, with the key id passed as `--id` (the key id is not secret). The WebID is the one the server issues the key's token for; the Pod is found from the storage description the WebID's profile links. The key is proved with one signed-in read of the Pod before it is saved. The folder gets a rule that stops its own sessions running `forget`.

#### With the account's email and password: a person's own account, an operator

An account made on the server's website is a person's. adopt signs in with its email and password, makes a key on the server (named `interition-<pod>-<date>` in the account's key list, so it can be revoked there), proves it with one signed-in read of the Pod, and saves it. The password is read from **stdin**, never from an argument, with the same rules as `set-password` below.

```bash
${CLAUDE_SKILL_DIR}/scripts/adopt.sh --email <login-email> --serverUrl <url>
# prompts:  Password for <email>:  (input hidden, not echoed)
```

If the account holds more than one WebID or Pod, pass `--webId` / `--podUrl` to say which. Such a folder is an **operator's**: from it the person can forget their team's agents on this computer (see below), and adopt says so.

**Output (stdout):** `{ "status": "ok", "webId", "name", "podUrl", "folder", "message" }`. Refusals exit 1 with `{ "error" }`.

`init-project` (in `solid-context-memory`) is no longer a step anyone takes: it is kept only to repair a folder's setup.

### Re-sync a changed account password into the local store

Use this after the agent's CSS account password has been changed directly on the server (e.g. via the web UI). It updates the `password` field in the local encrypted credentials blob so a later `copy-login` hands out the current password.

The new password is read from **stdin**, never from an argument — so it never appears in this command's own `ps` entry. The remaining risk is **shell history**: anything you type on the command line is logged in cleartext, so the password must reach stdin from a source that is *not* a literal on the line.

**Preferred — interactive hidden prompt** (nothing sensitive is typed on the command line at all):

```bash
${CLAUDE_SKILL_DIR}/scripts/set-password.sh --agent <agent-name> --serverUrl <url>
# prompts:  New password:  (input hidden, not echoed)
```

**Non-interactive — feed stdin from a non-literal source** (the secret value never appears in the typed line):

```bash
op read "op://vault/<agent-name>/password" | ${CLAUDE_SKILL_DIR}/scripts/set-password.sh --agent <agent-name> --serverUrl <url>   # password manager
pbpaste | ${CLAUDE_SKILL_DIR}/scripts/set-password.sh --agent <agent-name> --serverUrl <url>                                       # clipboard
${CLAUDE_SKILL_DIR}/scripts/set-password.sh --agent <agent-name> --serverUrl <url> < ./secret.txt                                  # file
```

**Do NOT** inline the literal password — both of these write it to your shell history in cleartext:

```bash
printf '%s' 'the-password' | ... set-password.sh ...   # WRONG — password lands in ~/.zsh_history
... set-password.sh ... <<< 'the-password'             # WRONG — same leak
```

**Output (stdout):** `{ "status": "ok", "agent": "...", "serverUrl": "...", "email": "...", "webId": "...", "changed": true|false, "scope": "local-store-only", "message": "..." }`

**Scope:** this changes only the local store. It does **not** change the password on the CSS server, and it does not affect runtime auth (which uses the client id/secret, not the password). `changed` is `false` when the supplied password already matched (idempotent).

### Forget an agent on this computer (the server is untouched)

Removes the parts of a Claude Code agent that live on this computer, so its WebID can be adopted again in a new folder without a clash: its folder and Claude Code's project data (memory cache, memory-mirroring config, transcripts) go to the macOS Trash (deleted on other systems); its entry in `~/.claude.json` and its credential store entry are deleted. Its WebID, Pod and memory stay on the server; a new folder that adopts it gets its memory back from the Pod.

```bash
${CLAUDE_SKILL_DIR}/scripts/forget.sh --agent <WebID or alias>            # preview: removes nothing
${CLAUDE_SKILL_DIR}/scripts/forget.sh --agent <WebID or alias> --confirm  # remove
```

Always run the preview first and show the operator everything it lists, including any other files in the agent's folder; run `--confirm` only once they have approved it.

It refuses unless all hold:
- **Who asks may.** The session runs in a folder set up as an agent, and that agent's WebID has **Control on the target's Pod**, asked of the server as that WebID. For an agent made on the team page that is the person it acts for (its Principal Operator). An agent cannot forget itself.
- **Nothing is running there.** No Claude Code session is running in the target's folder (close it first), and this session is not inside it.
- **Only the agent's setup is removed.** The target's folder holds nothing beyond what adopt made (`CLAUDE.md`, `.claude/`). Anything else must be moved out first.

Agents' own folders (adopted with a key) carry a deny rule for this command; an operator's folder (adopted with a password) has none. The deny rule is a guard against an agent being asked to do it, not a security boundary: anything running as this computer's user can delete these files.

**Output (stdout):** preview `{ "status": "preview", "agent", "askedBy", "pod", "credentialStore", "projects": [{ "claudeProjectData", "folder", "otherFilesInFolder", "settingsEntry" }] }`; after `--confirm`, `{ "status": "ok", "removed": [...], "serverUntouched" }`. Refusals exit 1 with `{ "status": "refused", "error" }`.

### Deprovision identity and storage

Tears down a WebID + Pod completely. Requires confirmation (the script will prompt) before destructive action.

```bash
${CLAUDE_SKILL_DIR}/scripts/deprovision.sh --name <agent-name>
```

## Pod structure (after provision)

```
<podUrl>/
├── profile/card           — public WebID profile (foaf:Agent + solid:oidcIssuer)
├── memory/                — agent's private memory (default ACL: owner only)
├── shared/                — for resources the agent will share with named WebIDs
└── inbox/                 — incoming notifications (W3C ActivityStreams)
```

The container layout is opinionated for agent use. The agent can create additional containers/resources as needed — Solid is open.

## Error handling

| Error | Likely cause | Fix |
|-------|--------------|-----|
| `No credentials found for agent X on server Y. Run provision first.` | First-run, or server-keyed creds missing | Run `provision.sh --name X` (and confirm `SOLID_SERVER_URL` is set to Y) |
| `401 Unauthorized` | Token expired, or token from wrong server | Get a fresh token; verify `SOLID_SERVER_URL` matches the resource |
| `403 Forbidden` | Authenticated, but ACL denies access | Resource owner needs to grant access to this agent's WebID |
| `INTERITION_PASSPHRASE not set` | Env var missing | Set it up as in *Storing the passphrase*, then restart Claude Code |

## Security caveats

- Credentials encrypted at rest with AES-256-GCM, file mode `0600`. Loss of the passphrase means re-provisioning.
- Tokens are NOT persisted; they're fetched fresh on demand and live in process memory only.
- The skill never sends `INTERITION_PASSPHRASE` over the wire.

See `${CLAUDE_SKILL_DIR}/references/security.md` for the full threat model.

## Distribution

Currently distributed as a directory copy. To install on another machine:

```bash
cp -r solid-webid-pod ~/.claude/skills/
```

Future: published via the Claude Code skill registry when one is available.
