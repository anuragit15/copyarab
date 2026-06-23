#!/usr/bin/env bash
#
# Configure git + GitHub API credentials so copybara can access PRIVATE repos.
#
# Copybara uses git's credential store for BOTH git push/fetch AND GitHub API
# calls (PR creation), so a single Personal Access Token covers everything.
#
# Token scopes:
#   - Classic PAT: 'repo' scope.
#   - Fine-grained PAT: Contents read+write (+ Pull requests read+write for PR
#     mode), granted on BOTH the source and destination repositories.
#
# Usage:
#   GITHUB_TOKEN=ghp_xxx ./setup-credentials.sh
#   GITHUB_TOKEN=ghp_xxx GIT_AUTHOR_NAME="Sync Bot" \
#     GIT_AUTHOR_EMAIL="sync@example.com" ./setup-credentials.sh
#
set -euo pipefail

: "${GITHUB_TOKEN:?Set GITHUB_TOKEN to a PAT with access to both repos}"

GH_USER="${GITHUB_USER:-x-access-token}"
AUTHOR_NAME="${GIT_AUTHOR_NAME:-Copybara Bot}"
AUTHOR_EMAIL="${GIT_AUTHOR_EMAIL:-copybara-bot@users.noreply.github.com}"

cred_file="${HOME}/.git-credentials"
touch "$cred_file"
chmod 600 "$cred_file"

line="https://${GH_USER}:${GITHUB_TOKEN}@github.com"
if ! grep -qxF "$line" "$cred_file" 2>/dev/null; then
  printf '%s\n' "$line" >> "$cred_file"
fi

git config --global credential.helper store
git config --global user.name  "$AUTHOR_NAME"
git config --global user.email "$AUTHOR_EMAIL"

echo "Credentials configured:"
echo "  - ~/.git-credentials updated for github.com (used for git + GitHub API)"
echo "  - git author set to: ${AUTHOR_NAME} <${AUTHOR_EMAIL}>"
echo "Do NOT commit ~/.git-credentials."
