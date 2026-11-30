# Releasing Pawformance

Releases are built by GitHub Actions (`.github/workflows/release.yml`) when a `vX.Y.Z` tag is
pushed: the app is built universal, signed with the **Developer ID** certificate of team
`FXXAHXZ4H8`, notarized by Apple and stapled, then published with a `.dmg`, a `.zip` and
`SHA256SUMS.txt`. A notarized app opens with a plain double-click, without the "Apple could not
verify…" block.

## One-time setup: signing and notarization

You need two files from your Apple Developer account. Creating the certificate takes the
**Account Holder** role.

### 1. Developer ID Application certificate (`.p12`)

Easiest, with Xcode:

1. Xcode → Settings → Accounts → select your Apple ID → choose the team → **Manage Certificates…**
2. Click **+** → **Developer ID Application**.
3. Open **Keychain Access** → *login* keychain → **My Certificates**, find
   **Developer ID Application: … (FXXAHXZ4H8)**, right-click → **Export…** → save as
   `DeveloperID.p12` and choose a password.

If Xcode says *"This operation can only be performed by the Account Holder"* (it can, even
for the Account Holder), or without Xcode: in Keychain Access use *Certificate Assistant → Request a Certificate From a
Certificate Authority…* (saved to disk), upload that request at
[developer.apple.com → Certificates → +](https://developer.apple.com/account/resources/certificates/add)
as **Developer ID Application**, download and double-click the `.cer`, then export it as above.

Keep the `.p12` and its password somewhere safe (a password manager); you'll need them again if
you set up another machine.

### 2. App Store Connect API key (`.p8`) for notarization

1. [App Store Connect → Users and Access → Integrations → App Store Connect API](https://appstoreconnect.apple.com/access/integrations/api)
   → **Team Keys** → **+**.
2. Name it *Pawformance notarization*, access **Developer**, then **Generate**.
3. **Download** the key (`AuthKey_<KEY ID>.p8`; Apple lets you download it only once) and copy the
   **Issuer ID** shown above the list of keys.

### 3. Store them as GitHub secrets

```bash
./scripts/set-release-secrets.sh ~/Downloads/DeveloperID.p12 ~/Downloads/AuthKey_ABCDE12345.p8 <issuer-id>
```

It checks that the certificate is a Developer ID Application certificate for team `FXXAHXZ4H8`
with its private key, asks for the `.p12` password without showing it, and stores
`MACOS_CERTIFICATE`, `MACOS_CERTIFICATE_PASSWORD`, `NOTARY_KEY`, `NOTARY_KEY_ID` and
`NOTARY_ISSUER` in the repository's Actions secrets. You can delete the downloaded files afterwards
(keep the backups from step 1).

## Cutting a release

1. In `CHANGELOG.md`, turn `## [Unreleased]` into `## [X.Y.Z] - date` and update the compare
   links at the bottom; bump `"softwareVersion"` in `docs/index.html`.
2. `./scripts/test.sh`, and `./scripts/render-assets.sh` if anything visual changed.
3. Commit (`Release X.Y.Z`), push `main`, then `git tag -a vX.Y.Z -m "Pawformance X.Y.Z"` and
   `git push origin vX.Y.Z`.
4. Watch the **Release** workflow. It fails loudly if signing or notarization fails, and prints
   Apple's notarization log.
5. Update `Casks/pawformance.rb` in [dudo50/homebrew-tap](https://github.com/dudo50/homebrew-tap)
   with the new version and the `.dmg`'s SHA-256 (from `SHA256SUMS.txt`), unless the
   `TAP_GITHUB_TOKEN` secret is set, in which case the workflow does it.

To replace the downloads of an existing release (for example, to notarize one that was built
before the certificate existed): **Actions → Release → Run workflow** with the tag, or

```bash
gh workflow run release.yml --repo dudo50/pawformance -f tag=vX.Y.Z
```

Its `.dmg` changes, so update the cask's SHA-256 afterwards.

## Checking a download

```bash
spctl --assess --type execute --verbose=2 /Applications/Pawformance.app   # "accepted, source=Notarized Developer ID"
xcrun stapler validate Pawformance.dmg                                     # "The validate action worked!"
```
