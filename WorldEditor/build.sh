#!/bin/bash
# Build locally with Apple's command-line tools. No Xcode project or network required.
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
# Sign outside the Desktop sync provider: it can reapply FinderInfo between
# xattr and codesign. Only the finished bundle and archive go to the repo.
staging="$(mktemp -d "${TMPDIR:-/tmp}/JadeBuild.XXXXXXXX")"
trap 'rm -rf "$staging"' EXIT
app="$staging/Jade Studio.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources" "$root/build"
cp -X WorldEditor/Info.plist "$contents/"
cp -X LearnChinese/Game/WorldKit/Art/{JadeAtlas.png,JadeCatalog.json} WorldEditor/JadeStudio.icns "$contents/Resources/"
mkdir -p "$contents/Resources/Anji"
cp -X WorldEditor/Anji/*.txt "$contents/Resources/Anji/"
mkdir -p "$contents/Resources/PendingMaps"
cp -X WorldEditor/Examples/*.jade.json "$contents/Resources/PendingMaps/"
flags=(-parse-as-library -swift-version 5 -target "$(uname -m)-apple-macosx14.0")
common=("$root"/LearnChinese/Game/WorldKit/*.swift)
for path in "$root"/WorldEditor/*.swift; do
    if [[ "$path" != */StudioApp.swift ]]; then common+=("$path"); fi
done
swiftc "${flags[@]}" -O -whole-module-optimization "${common[@]}" "$root/WorldEditor/StudioApp.swift" \
    -o "$contents/MacOS/JadeStudio"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
ditto -c -k --norsrc --noextattr --keepParent "$app" "$root/build/JadeStudio.zip"
ditto --norsrc --noextattr "$app" "$root/build/Jade Studio.app"
app="$root/build/Jade Studio.app"
codesign --verify "$app"
echo "Built $app"
if [[ "${1:-}" == "--test" ]]; then
    swiftc "${flags[@]}" "${common[@]}" WorldEditor/Tests/JadeChecks.swift -o build/JadeChecks
    build/JadeChecks "$app"
fi
