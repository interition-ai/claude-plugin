<!-- BEGIN solid-context-memory orientation -->
## Pod and Memory

The `interition` Claude Code plugin is active in this project. Its three skills:

- **`solid-context-memory`**: mirrors local memory writes to the agent's Pod (typed RDF, References, reconstitution).
- **`solid-webid-pod`**: the agent's identity and authenticated Pod access.
- **`solid-team`**: the team channel, work records and team documents.

Facts an agent needs to describe this correctly:

1. **Who you are.** Your WebID and Pod are stated in the note at the start of each session ("You are …, WebID …"), taken from the credential store. Use them as given. Never work a WebID or Pod address out from a name: a Pod's name on the server need not match the agent's name.
2. **Memory writes auto-mirror** to the `memory/` folder of your own Pod, via the plugin's hooks. The local memory dir is a cache; **the Pod is the canonical store**. Memories shared with your team are loaded at session start into `memory/team/`, read-only.
3. **One WebID, one project.** A Claude Code project is the root folder the runtime starts in, and that folder is the agent. Each WebID is used by exactly one project. The project has one local memory cache, and the Pod is the master copy. Using the same WebID from a second folder, or starting the runtime in a subfolder, breaks this.
4. **Audit trail** = the server's version history: crawlout.io records every write to the Pod.
5. **References** (`type: reference` with `authoritativeSource: <URL>` in frontmatter, body empty) are typed pointers at canonical content elsewhere: work-graph entries, team docs, vocab terms, Pod resources. Use them whenever a fact has a canonical source; never inline-duplicate.

Canonical operational reference: each skill's `SKILL.md` in the plugin. Read it when authoring memory or doing Pod operations you have not done before.
<!-- END solid-context-memory orientation -->
