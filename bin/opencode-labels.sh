#!/bin/bash
# opencode-labels.sh
#
# Fix opencode credential labels. New logins reset the label shown by
# `opencode auth list` to the org name ("Personal"), so identical-looking
# rows pile up. This script renames them using our own mapping.
#
# HOW MATCHING WORKS
#   cred_... id      : NOT stable - new row per login, never use it here.
#   rt_/st_ tokens   : rotate per login, never use them here.
#   metadata.accountID (user_01M...): STABLE server-side identity,
#     survives logout/login. This is the match key below.
#
# ADD A NEW ACCOUNT
#   1. Log in once: opencode auth login
#   2. Get its accountID:
#      sqlite3 ~/.local/share/opencode/opencode.db \
#        "select value from credential;" | grep -o '"accountID":"[^"]*"'
#   3. Add the line "accountID label" to the MAPPING block below.
#
# WHEN TO RUN
#   After any `opencode auth login` (labels get reset then). Safe to
#   re-run anytime - it is idempotent.
#
# RUN: ~/.agent/bin/opencode-labels.sh
# Requires: sqlite3, opencode on PATH.
set -euo pipefail

DB="$HOME/.local/share/opencode/opencode.db"

# "accountID label" pairs - the mapping this script enforces
MAPPING=$(cat <<'EOF'
user_01M4RFBQV9XHG3XP1GQD1MP6K0 gmail-personal
user_01M3C5BYQ7P0TD8NGNGJWSNJH9 zoho-official
EOF
)

echo "$MAPPING" | while read -r accountID label; do
  [ -z "$accountID" ] && continue
  row=$(sqlite3 "$DB" "select id from credential where value like '%\"accountID\":\"${accountID}\"%';")
  if [ -z "$row" ]; then
    echo "skip: no credential for ${accountID}"
    continue
  fi
  sqlite3 "$DB" "update credential set label='${label}' where id='${row}';"
  echo "renamed ${row} -> ${label}"
done

opencode auth list
