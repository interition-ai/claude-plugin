---
name: symbolic-eval
description: Answer a request in RDF and have the answer checked by OWL rules kept on a Solid Pod. A named configuration on the Pod gives the ontology to answer with, and the logic and SHACL shapes the answer is checked against; the run reports whether the answer is well-formed, consistent and complete, and is stored on the caller's Pod. Use when the person asks for a symbolic eval, asks to check an answer against an ontology or OWL rules, or names a symbolic-eval configuration.
version: 0.1.0
allowed-tools:
  - Bash(${CLAUDE_SKILL_DIR}/scripts/*)
---

# Symbolic Eval

You answer a request as RDF. A script then checks your answer against rules you do not see, and reports the result.

**Depends on the `solid-webid-pod` skill** for the agent's identity and credential.

A **configuration** is kept on a Pod under a name. It names, by IRI:

- an **ontology**, the classes and properties you answer with;
- the **logic**, the OWL axioms the reasoner applies (OWL 2 RL, by the EYE reasoner);
- optional **shapes** (SHACL), checked on your answer before reasoning and on the result after it;

and it can carry its own **instructions**. A configuration can also have **named requests**, saved so people do not retype them.

A name is looked up in the caller's own Pod first, then in the team Pod.

## How a run goes

The person calls `/interition:symbolic-eval <configuration> [<request name> | <request text>]`.

1. **Find the configuration.**

   ```bash
   ${CLAUDE_SKILL_DIR}/scripts/symbolic-eval.sh --agent <name> show <configuration> [<request name>]
   ```

   It prints the instructions to follow, the ontology, the configuration's named requests, and the request text when a request name was given. It never prints the logic or the shapes. **Do not read them yourself**, by this or any other skill: the check only means something if your answer was made without them.

   If no configuration was named, or the name does not exist, list what there is and offer to build one (below).

   ```bash
   ${CLAUDE_SKILL_DIR}/scripts/symbolic-eval.sh --agent <name> list
   ```

2. **Answer the request** following the printed instructions, using only the ontology's terms. Your answer is Turtle and nothing else. Write it to a local file, in the scratchpad when there is one.

3. **Run the checks.**

   ```bash
   ${CLAUDE_SKILL_DIR}/scripts/symbolic-eval.sh --agent <name> run <configuration> --answer <file> --request <request name>
   ${CLAUDE_SKILL_DIR}/scripts/symbolic-eval.sh --agent <name> run <configuration> --answer <file> --text "<the request, as given>"
   ```

4. **Report the result** as it came back. Do not soften a failure or explain it away:

   - **Passed** or **Failed**;
   - **well-formed**: your answer is Turtle and meets the shapes checked before reasoning;
   - **consistent**: the reasoner found no contradiction between your answer and the logic;
   - **complete**: after reasoning, the shapes checked after it are met;
   - each contradiction (`violations`) and each shape not met, as given;
   - what the reasoner added (`inferredTriples`);
   - the link to the run on the Pod.

   A failed run is a result, not an error: the command still exits 0.

## Building a configuration

When the person needs a new configuration, ask, one at a time, for:

1. the **ontology**, as an IRI or a local Turtle file;
2. the **logic**, as an IRI or a local Turtle file;
3. any **shapes** to check before and after reasoning (optional);
4. any **instructions** the configuration adds to the standard ones (optional);
5. a **name**: lower case letters, digits and hyphens. `team` is reserved.

```bash
${CLAUDE_SKILL_DIR}/scripts/symbolic-eval.sh --agent <name> create <configuration> \
  --ontology <IRI|file> --logic <IRI|file> \
  [--shapes-before <IRI|file>] [--shapes-after <IRI|file>] \
  [--instructions "…"] [--description "…"] [--team] [--replace]
```

A local file is checked as Turtle and saved into the configuration's folder. An IRI is used where it is. `--team` puts the configuration on the team Pod. An existing configuration is never overwritten without `--replace`.

The person may write the logic with you. You then have seen it, so say so, and suggest that someone else runs the configuration for a fair check.

## Named requests

```bash
${CLAUDE_SKILL_DIR}/scripts/symbolic-eval.sh --agent <name> save-request <configuration> <request name> --text "…" [--team]
```

A request for your own configuration is saved with it. A request for a team configuration is saved in your own Pod, or on the team Pod with `--team`.

## Where things are kept

| What | Where |
|---|---|
| A configuration | `<pod>/eval/<name>/config.ttl` |
| Its named requests | `<pod>/eval/<name>/requests/<request>.ttl` |
| A run of your own configuration | `<own pod>/eval/<name>/<run>.ttl` |
| A run of a team configuration | `<own pod>/eval/team/<name>/<run>.ttl` |
| Beside each run | `<run>.answer.ttl` (your answer) and `<run>.inferred.ttl` (what the reasoner added) |

The run record says who ran it, when, and with which ontology, logic and shapes (PROV-O), and gives the three checks and the overall result. Terms are from `https://interition.ai/vocab/eval#`.

## Limits of this version

- One request per run. Running many requests and scoring them is not in this version.
- The OWL 2 RL rules only: no full OWL 2 DL, and no SWRL. SHACL Core only: SPARQL-based shape constraints are not checked.
- The check is against the rules, not the world. An answer can pass and still be untrue, and a fact the logic says nothing about is neither confirmed nor contradicted.
- The logic and shapes are kept from you by these instructions, not enforced: you can read the Pod.

## Output and exit codes

JSON on stdout. Exit 0 on success, including a run that fails its checks; 2 on any other failure, with `{"error": …}` on stderr.
