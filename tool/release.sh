#!/usr/bin/env bash
# Publishes a GitHub release that the in-app updater can install.
#   1. Bump `version:` in pubspec.yaml (e.g. 1.0.0+2; the +N code must grow).
#   2. Commit it and push: the release tags that exact commit.
#   3. tool/release.sh "Qué cambió en esta versión"
# Needs android/key.properties, JAVA_HOME and `gh` logged in.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="${JAVA_HOME:+$JAVA_HOME/bin:}$PATH" # apksigner runs `java`
repo=Ranta2025/marea
# SHA-256 of the certificate of every published APK: phones reject updates
# signed by another. It is public; the key is not.
cert_file=tool/release_certificate.sha256
notes=${1:?Usage: tool/release.sh "release notes"}
fail() { echo "$1" >&2; exit 1; }

[[ -f android/key.properties ]] || fail "android/key.properties is missing."
git ls-files --error-unmatch "$cert_file" >/dev/null 2>&1 && [[ -f $cert_file ]] ||
  fail "$cert_file is missing: commit the SHA-256 digest of the release certificate."
# Accepts the form of `apksigner` and the one with colons of `keytool`.
cert=$(tr -d ': \t\r\n' <"$cert_file" | tr 'A-F' 'a-f')
[[ "$cert" =~ ^[0-9a-f]{64}$ ]] || fail "$cert_file is not a SHA-256 digest."
[[ -z "$(git status --porcelain)" ]] || fail "There are uncommitted changes."
commit=$(git rev-parse HEAD)
version=$(sed -n 's/^version: *//p' pubspec.yaml)
[[ "$version" =~ ^([0-9.]+)\+([0-9]+)$ ]] || fail "Bad version '$version'."
name=${BASH_REMATCH[1]}
code=${BASH_REMATCH[2]}
# A draft is what a run that was cut short leaves behind: it is reused.
draft=$(gh release view "v$name" --repo "$repo" --json isDraft --jq .isDraft \
  2>/dev/null || true)
[[ "$draft" != true && -n "$draft" ]] &&
  fail "Release v$name already exists; bump the version first."
gh api "repos/$repo/commits/$commit" --silent 2>/dev/null ||
  fail "Commit $commit is not on GitHub yet: push first."
# Empty before the first release; a failure to ask stops the script.
previous=$(gh release list --repo "$repo" --limit 100 --json tagName,isLatest \
  --jq '.[] | select(.isLatest) | .tagName')
if [[ -n "$previous" ]]; then
  manifest=$(gh release download "$previous" --repo "$repo" \
    --pattern update.json --output -) ||
    fail "Could not read update.json of $previous."
  prev_code=$(python3 -c 'import json,sys; print(json.load(sys.stdin)["versionCode"])' \
    <<<"$manifest")
  (( code > prev_code )) ||
    fail "versionCode $code must be greater than the published $prev_code."
fi

flutter analyze
flutter test

flutter build apk --release --target-platform android-arm,android-arm64 \
  --android-project-arg armOnly=true
apk=build/app/outputs/flutter-apk/app-release.apk
# Read whole before searching: `grep -q` on a pipe would hide a match behind
# the broken pipe of the writer.
contents=$(unzip -l "$apk")
if grep -q ' lib/x86' <<<"$contents"; then
  fail "The APK contains libraries for emulators."
fi
signer=$(ls -d "${ANDROID_HOME:-$HOME/Android/Sdk}"/build-tools/*/apksigner |
  sort -V | tail -1)
certs=$("$signer" verify --print-certs "$apk")
grep -q "SHA-256 digest: $cert" <<<"$certs" ||
  fail "The APK is not signed with the key of the published versions."

mkdir -p build/release
cp "$apk" build/release/marea.apk
sha=$(sha256sum build/release/marea.apk | cut -d' ' -f1)
NAME=$name CODE=$code SHA=$sha NOTES=$notes REPO=$repo python3 - \
  > build/release/update.json <<'PY'
import json, os
env = os.environ
print(json.dumps({
    "versionName": env["NAME"],
    "versionCode": int(env["CODE"]),
    "apkUrl": f"https://github.com/{env['REPO']}/releases/download/v{env['NAME']}/marea.apk",
    "sha256": env["SHA"],
    "notes": env["NOTES"],
}, ensure_ascii=False, indent=2))
PY

# A draft is never "latest": the app keeps seeing the previous version until
# both files are online. If an upload fails, run this script again.
if [[ -z "$draft" ]]; then
  gh release create "v$name" --repo "$repo" --target "$commit" --draft \
    --title "Marea $name" --notes "$notes"
else
  gh release edit "v$name" --repo "$repo" --target "$commit" --notes "$notes"
fi
gh release upload "v$name" build/release/marea.apk --repo "$repo" --clobber
gh release upload "v$name" build/release/update.json --repo "$repo" --clobber
gh release edit "v$name" --repo "$repo" --draft=false --latest
echo "Published v$name ($code) sha256=$sha"
