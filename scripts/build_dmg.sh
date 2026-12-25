#!/bin/zsh
# Builds Cargora.dmg and its SHA-256 in dist-<version>, so earlier versions stay. Needs Xcode's Swift 6.2 or later. No administrator rights are used.
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
[[ "$(uname -m)" == arm64 ]] || { echo "Build this on an Apple Silicon Mac." >&2; exit 1; }

# Source paths are replaced so nothing about the building Mac ends up in the app. Two jobs keep memory use low.
flags=(-c release --arch arm64 -j 2 -Xswiftc -file-prefix-map -Xswiftc "$root=/cargora" -Xcc "-ffile-prefix-map=$root=/cargora" -Xswiftc -gnone)
swift build $flags --product Cargora
bin="$(swift build $flags --show-bin-path)"

out="dist-$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
app="$out/Cargora.app"
rm -rf "$out"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/Licenses"
cp "$bin/Cargora" "$app/Contents/MacOS/Cargora"
cp Resources/Info.plist "$app/Contents/Info.plist"
printf 'APPL????' > "$app/Contents/PkgInfo"
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
cp LICENSE NOTICE.md "$app/Contents/Resources/Licenses/"
cp README.md "$app/Contents/Resources/README.md"
strip -S -x "$app/Contents/MacOS/Cargora"
exe="$app/Contents/MacOS/Cargora"
# Only the system's own library folders are searched at run time.
for p in $(otool -l "$exe" | awk '/LC_RPATH/{f=1} f&&/ path /{print $2; f=0}'); do
  [[ "$p" == /usr/lib/swift ]] || install_name_tool -delete_rpath "$p" "$exe" 2>/dev/null
done
if otool -L "$exe" | tail -n +2 | awk '{print $1}' | grep -vE '^(/usr/lib/|/System/Library/)'; then echo "A library outside macOS is needed." >&2; exit 1; fi
if strings -a "$exe" | grep -F "$HOME"; then echo "The app holds a path from this Mac." >&2; exit 1; fi
xattr -cr "$app"
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --deep --strict --verbose=2 "$app"

stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
cp -R "$app" "$stage/"
cp README.md LICENSE NOTICE.md "$stage/"
ln -s /Applications "$stage/Applications"
hdiutil create -volname Cargora -srcfolder "$stage" -fs HFS+ -format UDZO -ov "$out/Cargora.dmg"
hdiutil verify "$out/Cargora.dmg"
(cd "$out" && shasum -a 256 Cargora.dmg | tee Cargora.dmg.sha256)
