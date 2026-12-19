#!/usr/bin/env bash
# PreCompact hook: stdout becomes instructions for the compaction summary.
# Keeps what a resumed session needs and names the file to resume from.
# Never blocks compaction. Shared by both config dirs.

set -euo pipefail

focus=""
if command -v jq >/dev/null; then
	focus=$(jq -r '.custom_instructions // empty' 2>/dev/null || true)
fi

if [ -n "$focus" ]; then
	printf 'User focus for this summary: %s\n\n' "$focus"
fi

cat <<'EOF'
Start the summary with one line: `Resume file: <path>` naming the HANDOFF.md, DECISIONS.md or TASKS.md this conversation is working from, or `Resume file: none`.

Then keep, verbatim where short:
- every settled decision, with its id if it has one;
- open questions and who they wait on;
- files changed, each with its state (committed <hash> / uncommitted) and branch;
- the exact next step;
- preferences or corrections the user stated in this conversation.
EOF
