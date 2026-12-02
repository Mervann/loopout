#!/usr/bin/env bash
# Push'tan önce depoda kişisel / makineye özel bilgi olup olmadığını tarar.
# Kullanım:  ./scripts/check-secrets.sh        (git'e eklenmiş dosyaları tarar)
# Çıkış kodu 0 = temiz, 1 = bulgu var.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

fail=0
report() { echo "✗ $1"; fail=1; }
okay()   { echo "✓ $1"; }

files=$(git ls-files)

# 1) Team ID: pbxproj ya da xcconfig içinde dolu DEVELOPMENT_TEAM
if git grep -nE 'DEVELOPMENT_TEAM *= *[A-Z0-9]{10}' -- ':!Config/Local.xcconfig.example' >/dev/null; then
  report "Dolu DEVELOPMENT_TEAM bulundu:"; git grep -nE 'DEVELOPMENT_TEAM *= *[A-Z0-9]{10}' -- ':!Config/Local.xcconfig.example'
else okay "Team ID yok"; fi

# 2) Kişisel paket kimliği: com.example dışında bir önek pbxproj/xcconfig'e yazılmış mı
if git grep -nE 'PRODUCT_BUNDLE_IDENTIFIER *= *[a-z]' -- '*.pbxproj' >/dev/null; then
  report "pbxproj içinde sabit paket kimliği (xcconfig'te olmalı):"; git grep -nE 'PRODUCT_BUNDLE_IDENTIFIER' -- '*.pbxproj'
else okay "Paket kimliği yalnızca xcconfig'te"; fi

# 3) E-posta adresleri (örnek/placeholder ve noreply hariç)
emails=$(git grep -nIoE '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' -- ':!scripts/check-secrets.sh' \
          | grep -viE 'noreply|example\.(com|org)|@[0-9]x\.' || true)
if [ -n "$emails" ]; then report "E-posta adresi:"; echo "$emails"; else okay "E-posta yok"; fi

# 4) Kişisel yollar
if git grep -nIE '/Users/[^/ ]+/|/home/[^/ ]+/' -- ':!scripts/check-secrets.sh' >/dev/null; then
  report "Kişisel dosya yolu:"; git grep -nIE '/Users/[^/ ]+/|/home/[^/ ]+/' -- ':!scripts/check-secrets.sh'
else okay "Kişisel yol yok"; fi

# 5) Kullanıcıya özel Xcode verisi, derlenmiş uygulama, imza dosyaları
bad=$(echo "$files" | grep -E 'xcuserdata/|\.xcuserstate$|\.ipa$|\.app/|\.mobileprovision$|\.p12$|\.cer$|Local\.xcconfig$|\.DS_Store$' || true)
if [ -n "$bad" ]; then report "Depoya girmemesi gereken dosyalar:"; echo "$bad"; else okay "xcuserdata / IPA / imza dosyası yok"; fi

# 6) Commit yazar bilgileri (yalnızca bilgi: e-posta noreply mi?)
authors=$(git log --format='%ae' | sort -u)
echo "ℹ Commit yazar e-postaları: $authors"

exit $fail
