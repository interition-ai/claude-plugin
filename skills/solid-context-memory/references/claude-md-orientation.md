<!-- BEGIN solid-context-memory orientation -->
## Pod and Memory

Two Claude Code skills are installed at `~/.claude/skills/` and active in this project:

- **`solid-context-memory`** — mirrors local memory writes to the agent's Pod (typed RDF, References, reconstitution).
- **`solid-webid-pod`** — agent identity + authenticated Pod access.

Load-bearing facts an agent needs to narrate this correctly:

1. **Memory writes auto-mirror** to `<server-url>/<agent>/memory/` via a PostToolUse hook. The local memory dir is a cache; **the Pod is the canonical store**.
2. **One WebID, one project.** A Claude Code project is the root folder the runtime starts in, and that folder is the agent. Each WebID is used by exactly one project. The project has one local memory cache, and the Pod is the master copy. Using the same WebID from a second folder, or starting the runtime in a subfolder, breaks this.
3. **Audit trail** = the server's version history: crawlout.io records every write to the Pod.
4. **References** (`type: reference` with `authoritativeSource: <URL>` in frontmatter, body empty) are typed pointers at canonical content elsewhere — work-graph entries, team docs, vocab terms, Pod resources. Use them whenever a fact has a canonical source; never inline-duplicate.

Canonical operational reference: each skill's `SKILL.md` under `~/.claude/skills/`. Read when authoring memory or doing Pod ops you have not done before.
<!-- END solid-context-memory orientation -->
