#!/usr/bin/env bash
# Sets up the key that signs Pawformance's in-app updates (Sparkle). Run it yourself, once:
#
#   ./scripts/set-sparkle-key.sh
#
# The first time, Sparkle's generate_keys creates an EdDSA key pair in your login keychain (macOS
# asks you to allow that). The script then stores the private key as the SPARKLE_PRIVATE_KEY
# Actions secret of dudo50/pawformance, without printing it, and writes the public key to
# Resources/sparkle-public-key.txt, which build-app.sh puts in the app. Commit that file.
#
# Running it again reuses the key in your keychain. Back the key up (see the end of the output):
# if it's lost, existing installs can't verify new updates any more.
set -euo pipefail
cd "$(dirname "$0")/.."

REPO="dudo50/pawformance"
ACCOUNT="pawformance" # the key's name in the keychain, kept apart from any other Sparkle app

command -v gh >/dev/null || { echo "Install the GitHub CLI first: brew install gh" >&2; exit 69; }
gh auth status >/dev/null 2>&1 || { echo "Sign in to GitHub first: gh auth login" >&2; exit 69; }

swift package resolve >/dev/null
GENERATE_KEYS="$(find .build/artifacts -type f -name generate_keys -path '*Sparkle*' | head -1)"
[ -x "$GENERATE_KEYS" ] || { echo "Sparkle's generate_keys wasn't found in .build/artifacts" >&2; exit 1; }

# Creates the key the first time; afterwards it finds the existing one.
"$GENERATE_KEYS" --account "$ACCOUNT" >/dev/null
PUBLIC="$("$GENERATE_KEYS" --account "$ACCOUNT" -p | tr -d '[:space:]')"
[[ "$PUBLIC" =~ ^[A-Za-z0-9+/]{43}=$ ]] || { echo "Unexpected public key: $PUBLIC" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
chmod 700 "$TMP"
"$GENERATE_KEYS" --account "$ACCOUNT" -x "$TMP/key"
gh secret set SPARKLE_PRIVATE_KEY --repo "$REPO" < "$TMP/key"

printf '%s\n' "$PUBLIC" > Resources/sparkle-public-key.txt
echo "✓ SPARKLE_PRIVATE_KEY is set on $REPO, and the public key is in Resources/sparkle-public-key.txt:"
echo "  $PUBLIC"
echo
echo "Back up the private key, e.g. into your password manager, with:"
echo "  $GENERATE_KEYS --account $ACCOUNT -x ~/Desktop/pawformance-sparkle-key.txt"
echo "(then delete that file). It's also in your login keychain as \"$ACCOUNT\" (https://sparkle-project.org)."
