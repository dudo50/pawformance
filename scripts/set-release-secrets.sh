#!/usr/bin/env bash
# Stores the code-signing and notarization secrets the release workflow needs, as GitHub Actions
# secrets of dudo50/pawformance. Run it yourself: it checks the files, asks for the .p12 password
# without echoing it, and never prints a secret. See RELEASING.md for how to get the two files.
#
#   ./scripts/set-release-secrets.sh DeveloperID.p12 AuthKey_ABCDE12345.p8 <issuer-id>
set -euo pipefail

REPO="dudo50/pawformance"
TEAM_ID="FXXAHXZ4H8"

if [ $# -ne 3 ]; then
  echo "usage: $0 <Developer ID Application .p12> <App Store Connect API key .p8> <issuer ID>" >&2
  exit 64
fi
P12="$1" P8="$2" ISSUER="$3"
[ -f "$P12" ] || { echo "No such file: $P12" >&2; exit 66; }
[ -f "$P8" ] || { echo "No such file: $P8" >&2; exit 66; }
command -v gh >/dev/null || { echo "Install the GitHub CLI first: brew install gh" >&2; exit 69; }
gh auth status >/dev/null 2>&1 || { echo "Sign in to GitHub first: gh auth login" >&2; exit 69; }

# The key ID is part of the file name Apple gives the key: AuthKey_<KEY ID>.p8
KEY_ID="$(basename "$P8" .p8)"
KEY_ID="${KEY_ID#AuthKey_}"
grep -q "BEGIN PRIVATE KEY" "$P8" || { echo "$P8 doesn't look like an App Store Connect API key" >&2; exit 65; }
[[ "$ISSUER" =~ ^[0-9a-fA-F-]{36}$ ]] || { echo "The issuer ID should look like 69a6de7e-…-…: $ISSUER" >&2; exit 65; }

read -rsp "Password you gave $P12 when exporting it: " P12_PASSWORD
echo
export P12_PASSWORD
SUBJECT="$(/usr/bin/openssl pkcs12 -in "$P12" -nokeys -passin env:P12_PASSWORD 2>/dev/null | grep -m1 "subject=" || true)"
if [ -z "$SUBJECT" ]; then
  echo "Couldn't open $P12 with that password." >&2
  exit 65
fi
case "$SUBJECT" in
  *"Developer ID Application"*"$TEAM_ID"* | *"$TEAM_ID"*"Developer ID Application"*) ;;
  *) echo "$P12 isn't a Developer ID Application certificate for team $TEAM_ID:" >&2
     echo "  $SUBJECT" >&2
     exit 65 ;;
esac
/usr/bin/openssl pkcs12 -in "$P12" -nocerts -nodes -passin env:P12_PASSWORD 2>/dev/null | grep -q "PRIVATE KEY" || {
  echo "$P12 has no private key. Export the certificate together with its key (Keychain Access → My Certificates)." >&2
  exit 65
}

echo "Storing secrets in ${REPO}…"
base64 -i "$P12" | gh secret set MACOS_CERTIFICATE --repo "$REPO"
printf %s "$P12_PASSWORD" | gh secret set MACOS_CERTIFICATE_PASSWORD --repo "$REPO"
base64 -i "$P8" | gh secret set NOTARY_KEY --repo "$REPO"
printf %s "$KEY_ID" | gh secret set NOTARY_KEY_ID --repo "$REPO"
printf %s "$ISSUER" | gh secret set NOTARY_ISSUER --repo "$REPO"
unset P12_PASSWORD

echo "✓ Done. The next release (or re-running the Release workflow on a tag) is signed and notarized."
gh secret list --repo "$REPO"
