#!/usr/bin/env bash
# Push mirror to Community git over I2P HTTP (Gitea).
# Credentials are read from the environment only — never commit them.
#
#   I2P_GIT_USER=your_user I2P_GIT_PASSWORD='your_pass' ./scripts/sync-community-i2p-git.sh
#
# Optional:
#   I2P_HTTP_PROXY=http://127.0.0.1:4444  (default)
#   I2P_GIT_REMOTE=http://git.community.i2p/Metanoic_Armor/gui-i2pd.git
#   I2P_GIT_BRANCH=main

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

I2P_HTTP_PROXY="${I2P_HTTP_PROXY:-http://127.0.0.1:4444}"
I2P_GIT_REMOTE="${I2P_GIT_REMOTE:-http://git.community.i2p/Metanoic_Armor/gui-i2pd.git}"
I2P_GIT_BRANCH="${I2P_GIT_BRANCH:-main}"
REMOTE_NAME="${I2P_GIT_REMOTE_NAME:-community-i2p}"

if [[ -z "${I2P_GIT_USER:-}" || -z "${I2P_GIT_PASSWORD:-}" ]]; then
  echo "Set I2P_GIT_USER and I2P_GIT_PASSWORD in the environment (not in git config)." >&2
  exit 1
fi

if git remote get-url "$REMOTE_NAME" &>/dev/null; then
  current="$(git remote get-url "$REMOTE_NAME")"
  if [[ "$current" == *"@"* && "$current" == *":"* ]]; then
    echo "Remote $REMOTE_NAME contains credentials in URL — fix locally, refusing to continue." >&2
    exit 1
  fi
  if [[ "$current" != "$I2P_GIT_REMOTE" ]]; then
    git remote set-url "$REMOTE_NAME" "$I2P_GIT_REMOTE"
  fi
else
  git remote add "$REMOTE_NAME" "$I2P_GIT_REMOTE"
fi

echo "Checking tracked files for common secret patterns..."
if git grep -n -E '(ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|sk-[A-Za-z0-9]{20,}|BEGIN (RSA |OPENSSH |EC )?PRIVATE KEY)' -- ':!scripts/sync-community-i2p-git.sh' 2>/dev/null; then
  echo "Possible secret in tree — fix before pushing." >&2
  exit 1
fi

ASKPASS="$(mktemp)"
chmod 700 "$ASKPASS"
cat > "$ASKPASS" <<'EOF'
#!/usr/bin/env bash
case "$1" in
  *Username*) printf '%s' "${I2P_GIT_USER}" ;;
  *Password*) printf '%s' "${I2P_GIT_PASSWORD}" ;;
esac
EOF

export I2P_GIT_USER I2P_GIT_PASSWORD
export GIT_TERMINAL_PROMPT=0
export GIT_ASKPASS="$ASKPASS"

trap 'rm -f "$ASKPASS"; unset I2P_GIT_PASSWORD' EXIT

echo "Pushing $I2P_GIT_BRANCH and tags to $I2P_GIT_REMOTE via $I2P_HTTP_PROXY ..."
git -c "http.proxy=$I2P_HTTP_PROXY" \
  -c credential.helper= \
  push --porcelain "$REMOTE_NAME" "$I2P_GIT_BRANCH" --tags

echo "Done."