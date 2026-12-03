---
name: symbolic-eval
description: Describe a text in RDF using an ontology, and have the description checked by the ontology's OWL rules and by SHACL shapes, all kept on Solid Pods. The person gives an ontology URI, the text, and shapes to check before and after reasoning (URI or null) in the prompt; or names a configuration saved on a Pod. The run reports whether the description is well-formed, consistent and complete, and is stored on the caller's Pod. Use when the person asks for a symbolic eval or an OWL eval, gives an ontology to describe something with, asks to check RDF against an ontology, OWL rules or SHACL shapes, or names a symbolic-eval configuration.
version: 0.2.0
allowed-tools:
  - Bash(${CLAUDE_SKILL_DIR}/scripts/*)
---

# Symbolic Eval

You describe a text in RDF using an ontology. A script then checks your description against OWL rules and SHACL shapes, and reports the result. There are two ways to run it: with everything given in the prompt, or with a configuration saved on a Pod, whose rules you do not see.

**Depends on the `solid-webid-pod` skill** for the agent's identity and credential.

A **configuration** is kept on a Pod under a name. It names, by IRI:

- an **ontology**, the classes and properties you answer with;
- the **logic**, the OWL axioms the reasoner applies (OWL 2 RL, by the EYE reasoner);
- optional **shapes** (SHACL), checked on your answer before reasoning and on the result after it;

and it can carry its own **instructions**. A configuration can also have **named requests**, saved so people do not retype them.

A name is looked up in the caller's own Pod first, then in the team Pod.

## Given in the prompt: an ontology, a text, and shapes

The person may give everything in the prompt, for example: *use this ontology `<URI>` to describe `<text>`, and validate with shapes-before=`<URI | null>` and shapes-after=`<URI | null>`*. Here the ontology holds both the terms you describe with and the OWL rules the reasoner applies, so you will see the rules; that is expected. Someone is watching: **show every step on screen as you go**, each under its own short heading, and keep the wording plain.

1. **The ontology.**

   ```bash
   ${CLAUDE_SKILL_DIR}/scripts/symbolic-eval.sh --agent <name> ontology <ontology URI>
   ```

   Show its URI, the classes and properties it defines, and how many rules it has, then the Turtle in a code block.

2. **The description.** Describe the text using only the ontology's classes and properties. State every fact the text gives that the ontology has a term for, each as its own triple; add nothing the text does not say, and do **not** correct the text to fit the rules: finding where the text and the rules disagree is the check's job. Name things in a namespace the ontology uses for them, or else `https://example.org/<plural of the class>#`. Show the Turtle in a code block, and write it to a local file (in the scratchpad when there is one).

3. **The checks.**

   ```bash
   ${CLAUDE_SKILL_DIR}/scripts/symbolic-eval.sh --agent <name> check --ontology <ontology URI> --answer <file> \
     --text "<the text, as given>" --shapes-before <URI|null> --shapes-after <URI|null>
   ```

   Show each step of the result in order:

   - **Shapes before reasoning:** skipped, or met, or each shape not met;
   - **Reasoning:** consistent or not; each contradiction as given, with its plain words; then what the reasoner added (`inferredTriples`), in a code block, with one sentence on what it means;
   - **Shapes after reasoning:** skipped, or met, or each shape not met;
   - **Result:** **Passed** or **Failed**;
   - **Saved:** the link to the run on the Pod.

   Report the result as it came back. Do not soften a failure or explain it away. A failed run is a result, not an error: the command still exits 0.

## A configuration saved on a Pod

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
