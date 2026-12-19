#!/usr/bin/env bash
# SessionStart hook (matcher "compact"): after a compaction, point the model
# back at the resume file named in the summary. Shared by both config dirs.

set -euo pipefail

cat <<'EOF'
{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"The conversation was just compacted. If the summary names a `Resume file:`, read that file before your next action."}}
EOF
