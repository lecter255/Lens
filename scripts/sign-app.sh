#!/bin/bash
# Signs Lens.app for a release.
#
#   scripts/sign-app.sh path/to/Lens.app
#
# With LENS_SIGNING_P12 (a base64 .p12 holding Lens's self-signed code-signing certificate) and
# LENS_SIGNING_PASSWORD set, the app is signed with that certificate and a designated requirement of
# "this bundle identifier, signed by this certificate". That requirement stays the same from one
# release to the next, so macOS keeps the Accessibility permission when Lens is updated. Without
# them the app is ad-hoc signed, which macOS treats as a new app on every build.
set -euo pipefail

app="${1:?usage: sign-app.sh path/to/Lens.app}"
bundle_id="$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$app/Contents/Info.plist")"

if [ -z "${LENS_SIGNING_P12:-}" ] || [ -z "${LENS_SIGNING_PASSWORD:-}" ]; then
  echo "::warning::LENS_SIGNING_P12 is not set, so this build is ad-hoc signed. Users will need to turn Accessibility on again after updating."
  codesign --force --deep --sign - "$app"
  codesign --verify --deep --strict --verbose=2 "$app"
  exit 0
fi

work="$(mktemp -d)"
keychain="$work/lens-signing.keychain-db"
keychain_password="$(uuidgen)"
cleanup() {
  security delete-keychain "$keychain" >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT

printf '%s' "$LENS_SIGNING_P12" | base64 --decode > "$work/lens.p12"

security create-keychain -p "$keychain_password" "$keychain"
security set-keychain-settings -lut 3600 "$keychain"
security unlock-keychain -p "$keychain_password" "$keychain"
security import "$work/lens.p12" -k "$keychain" -P "$LENS_SIGNING_PASSWORD" -T /usr/bin/codesign >/dev/null
security set-key-partition-list -S apple-tool:,apple: -s -k "$keychain_password" "$keychain" >/dev/null
# Put the keychain on the search list so codesign can build the certificate chain.
existing_keychains=()
while IFS= read -r line; do
  line="${line#"${line%%[![:space:]]*}"}"
  existing_keychains+=("${line//\"/}")
done < <(security list-keychains -d user)
security list-keychains -d user -s "$keychain" "${existing_keychains[@]}"

# The certificate is self-signed, so tell this machine to trust it for code signing. CI runners
# allow sudo without a password; if this fails, codesign still signs but logs a trust warning.
openssl pkcs12 -in "$work/lens.p12" -passin env:LENS_SIGNING_PASSWORD -nokeys -out "$work/lens-cert.pem" 2>/dev/null \
  || openssl pkcs12 -legacy -in "$work/lens.p12" -passin env:LENS_SIGNING_PASSWORD -nokeys -out "$work/lens-cert.pem"
sudo security add-trusted-cert -d -r trustRoot -p codeSign -k /Library/Keychains/System.keychain "$work/lens-cert.pem" \
  || echo "::warning::Could not mark the signing certificate as trusted on this runner."

identity="$(security find-identity -p codesigning "$keychain" | awk '/\)/ && $2 ~ /^[0-9A-F]{40}$/ {print $2; exit}')"
if [ -z "$identity" ]; then
  echo "::error::No code-signing identity found in LENS_SIGNING_P12."
  security find-identity -p codesigning "$keychain" || true
  exit 1
fi
cert_sha1="$(openssl x509 -in "$work/lens-cert.pem" -noout -fingerprint -sha1 | sed 's/.*=//; s/://g')"
echo "Signing with certificate $cert_sha1"

requirement="designated => identifier \"$bundle_id\" and certificate leaf = H\"$cert_sha1\""

# Sign nested code first (deepest paths first), then the app itself. No --deep, no hardened runtime.
while IFS= read -r nested; do
  codesign --force --keychain "$keychain" --sign "$identity" "$nested"
done < <(find "$app/Contents" \( -name "*.app" -o -name "*.framework" -o -name "*.xpc" -o -name "*.appex" -o -name "*.dylib" \) -print \
  | awk '{ print length($0) "\t" $0 }' | sort -rn | cut -f2-)

codesign --force --keychain "$keychain" --sign "$identity" \
  --identifier "$bundle_id" \
  --requirements "=$requirement" \
  "$app"

codesign --verify --deep --strict --verbose=2 "$app"
echo "Designated requirement:"
codesign --display --requirements - "$app" 2>&1 | grep designated
codesign --display --requirements - "$app" 2>&1 | grep -qi "$cert_sha1" \
  || { echo "::error::The designated requirement does not name the Lens certificate."; exit 1; }
