#!/bin/zsh
# Sürüm çıkarır: Developer ID ile imzalar, Apple'a notarize ettirir, tag atar, GitHub release açar.
# Kullanım: scripts/release.sh v0.3.1        (DRY_RUN=1 ile tag ve yayın atlanır)
# Gerekenler: Mac'te "Developer ID Application" sertifikası ve `notary` adlı notarytool girişi.
set -euo pipefail

APP_NAME=HeadsUp
TEAM_ID=9MQKV6XDB4
TAG=${1:?"sürüm ver, örn: scripts/release.sh v0.3.1"}
VERSION=${TAG#v}
cd "$(dirname "$0")/.."

# Yanlış sürüm çıkmasın diye önce kontroller.
[[ -z "$(git status --porcelain)" ]] || { echo "Kaydedilmemiş değişiklik var."; exit 1; }
[[ "$(git branch --show-current)" == main ]] || { echo "main dalında değilsin."; exit 1; }
[[ -n "${DRY_RUN:-}" ]] || ! git rev-parse -q --verify "refs/tags/$TAG" >/dev/null || { echo "$TAG zaten var."; exit 1; }
grep -q "MARKETING_VERSION = $VERSION;" "$APP_NAME.xcodeproj/project.pbxproj" || { echo "Projedeki sürüm $VERSION değil."; exit 1; }
NOTES=$(awk -v tag="## $TAG" '$0 == tag {f=1; next} /^## / {f=0} f' CHANGELOG.md)
[[ -n "$NOTES" ]] || { echo "CHANGELOG.md'de '## $TAG' bölümü yok."; exit 1; }

OUT=$(mktemp -d)
APP="$OUT/Build/Products/Release/$APP_NAME.app"
ZIP="$OUT/$APP_NAME-$TAG.zip"

echo "→ Derleniyor ve imzalanıyor"
# Sandbox sadece App Store'da: açılırsa macOS verileri ayrı klasöre alır, GitHub kullanıcılarının kaydı sıfırlanır.
xcodebuild build -quiet -scheme "$APP_NAME" -configuration Release -destination 'platform=macOS' \
  -derivedDataPath "$OUT" CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="Developer ID Application" \
  DEVELOPMENT_TEAM=$TEAM_ID PROVISIONING_PROFILE_SPECIFIER= \
  ENABLE_APP_SANDBOX=NO \
  CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO OTHER_CODE_SIGN_FLAGS=--timestamp

echo "→ Apple'a gönderiliyor (birkaç dakika sürebilir)"
ditto -c -k --keepParent "$APP" "$OUT/submit.zip"
xcrun notarytool submit "$OUT/submit.zip" --keychain-profile notary --wait | tee "$OUT/notary.txt"
grep -q "status: Accepted" "$OUT/notary.txt" || { echo "Apple reddetti. Neden: xcrun notarytool log <id> --keychain-profile notary"; exit 1; }
xcrun stapler staple "$APP"
spctl -a -t execute "$APP"
ditto -c -k --keepParent "$APP" "$ZIP"

if [[ -n "${DRY_RUN:-}" ]]; then
  echo "✓ Deneme bitti, yayınlanmadı: $ZIP"
  exit 0
fi

echo "→ Yayınlanıyor"
git tag "$TAG"
git push origin main "$TAG"
gh release create "$TAG" "$ZIP" --title "$TAG" --notes "$NOTES"
echo "✓ $TAG yayında"
