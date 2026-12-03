#!/bin/sh
# Drops a .solid-memory-bridge.json config into the matching ~/.claude/projects
# slug for a given project directory, AND patches the project's CLAUDE.md with
# an orientation block so the agent knows the bridge is installed and how to
# narrate Pod-resident memory correctly. Idempotent — re-running replaces the
# CLAUDE.md block in place between markers.
set -eu

usage() {
  echo "Usage: init-project.sh --project-dir <abs-path> --agent <name> --server-url <url>"
  echo "  Optional: --ipv4-first false   (default: true)"
  echo "  Optional: --no-claude-md       (skip CLAUDE.md patch)"
  echo "  Optional: --operator           (this folder manages other agents: no deny rule for forget)"
  exit 1
}

PROJECT_DIR=""
AGENT=""
SERVER_URL=""
IPV4FIRST="true"
PATCH_CLAUDE_MD="true"
OPERATOR="false"

while [ $# -gt 0 ]; do
  case "$1" in
    --project-dir) PROJECT_DIR="$2"; shift 2 ;;
    --agent) AGENT="$2"; shift 2 ;;
    --server-url) SERVER_URL="$2"; shift 2 ;;
    --ipv4-first) IPV4FIRST="$2"; shift 2 ;;
    --no-claude-md) PATCH_CLAUDE_MD="false"; shift ;;
    --operator) OPERATOR="true"; shift ;;
    -h|--help) usage ;;
    *) echo "unknown arg: $1" >&2; usage ;;
  esac
done

[ -n "$PROJECT_DIR" ] || usage
[ -n "$AGENT" ] || usage
[ -n "$SERVER_URL" ] || usage

# Compute the Claude Code slug: replace / with - in the absolute path
SLUG=$(printf '%s' "$PROJECT_DIR" | sed 's:/:-:g')
TARGET_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects/$SLUG"
mkdir -p "$TARGET_DIR"

CONFIG_PATH="$TARGET_DIR/.solid-memory-bridge.json"
printf '{\n  "agent": "%s",\n  "serverUrl": "%s",\n  "ipv4First": %s\n}\n' \
  "$AGENT" "$SERVER_URL" "$IPV4FIRST" > "$CONFIG_PATH"

CLAUDE_MD_STATUS="skipped"
if [ "$PATCH_CLAUDE_MD" = "true" ]; then
  CLAUDE_MD="$PROJECT_DIR/CLAUDE.md"
  SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
  SNIPPET_PATH="$SCRIPT_DIR/../references/claude-md-orientation.md"
  BEGIN_MARKER="<!-- BEGIN solid-context-memory orientation -->"
  END_MARKER="<!-- END solid-context-memory orientation -->"

  if [ ! -f "$SNIPPET_PATH" ]; then
    CLAUDE_MD_STATUS="snippet-missing"
  else
    if [ ! -f "$CLAUDE_MD" ]; then
      cat "$SNIPPET_PATH" > "$CLAUDE_MD"
      CLAUDE_MD_STATUS="created"
    else
      # Strip any existing block between the markers (inclusive). We always
      # re-insert at the top so the orientation primes the agent before any
      # older prescriptive directives lower in the file ("use X for all
      # operations") that would otherwise win by primacy.
      if grep -qF "$BEGIN_MARKER" "$CLAUDE_MD"; then
        TMP=$(mktemp)
        awk -v begin="$BEGIN_MARKER" -v endm="$END_MARKER" '
          $0 == begin { strip = 1; next }
          $0 == endm  { strip = 0; next }
          !strip      { print }
        ' "$CLAUDE_MD" > "$TMP"
        mv "$TMP" "$CLAUDE_MD"
        CLAUDE_MD_STATUS="updated"
      else
        CLAUDE_MD_STATUS="inserted"
      fi

      # Insert near the top: keep the file's first H1 as the title, then the
      # orientation block, then the rest. If the file does not start with an
      # H1, the orientation goes at the very top.
      TMP=$(mktemp)
      FIRST_LINE=$(head -n 1 "$CLAUDE_MD")
      case "$FIRST_LINE" in
        "# "*)
          printf '%s\n\n' "$FIRST_LINE" > "$TMP"
          cat "$SNIPPET_PATH" >> "$TMP"
          printf '\n' >> "$TMP"
          tail -n +2 "$CLAUDE_MD" >> "$TMP"
          ;;
        *)
          cat "$SNIPPET_PATH" > "$TMP"
          printf '\n' >> "$TMP"
          cat "$CLAUDE_MD" >> "$TMP"
          ;;
      esac
      mv "$TMP" "$CLAUDE_MD"
    fi
  fi
fi

# An agent's own session may not run forget: a deny rule in the folder's
# Claude Code settings (deny always wins). A folder that manages other agents,
# its Principal Operator's, is set up with --operator and gets no deny rule;
# forget itself still checks Control on the target's Pod.
FORGET_RULE_STATUS="skipped (operator)"
if [ "$OPERATOR" = "false" ]; then
  mkdir -p "$PROJECT_DIR/.claude"
  FORGET_RULE_STATUS=$(node -e '
    const fs = require("fs");
    const file = process.argv[1];
    const rules = ["Bash(*forget.sh*)", "Bash(*bin/forget.js*)"];
    let s = {};
    if (fs.existsSync(file)) { try { s = JSON.parse(fs.readFileSync(file, "utf8")); } catch { console.log("unreadable"); process.exit(0); } }
    s.permissions = s.permissions || {};
    const deny = s.permissions.deny || [];
    const added = rules.filter((r) => !deny.includes(r));
    s.permissions.deny = deny.concat(added);
    fs.writeFileSync(file, JSON.stringify(s, null, 2) + "\n");
    console.log(added.length ? "added" : "present");
  ' "$PROJECT_DIR/.claude/settings.json")
fi

printf '{"status":"ok","configPath":"%s","slug":"%s","agent":"%s","claudeMd":"%s","forgetDenyRule":"%s"}\n' \
  "$CONFIG_PATH" "$SLUG" "$AGENT" "$CLAUDE_MD_STATUS" "$FORGET_RULE_STATUS"
