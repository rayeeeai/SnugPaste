#!/bin/bash
set -euo pipefail

source_dir="$(cd "$(dirname "$0")" && pwd)"
output_dir="${1:-$source_dir/dist}"
mkdir -p "$output_dir"
output_dir="$(cd "$output_dir" && pwd)"
app="$output_dir/贴贴.app"
if [[ -e "$app" ]]; then
    printf '已有应用：%s\n请使用另一个输出目录。\n' "$app" >&2
    exit 1
fi

scratch="$(mktemp -d "${TMPDIR:-/tmp}/stackpaste-build.XXXXXX")"
trap 'rm -rf "$scratch"' EXIT
bundle="$scratch/贴贴.app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
cp "$source_dir/Packaging/Info.plist" "$bundle/Contents/Info.plist"
ditto "$source_dir/Packaging/Rive" "$bundle/Contents/Resources/Rive"
for lproj in "$source_dir"/Packaging/Localization/*.lproj; do
    ditto "$lproj" "$bundle/Contents/Resources/$(basename "$lproj")"
done
for architecture in arm64 x86_64; do
    xcrun --sdk macosx swiftc -target "$architecture-apple-macosx13.0" -swift-version 5 \
        -module-cache-path "$scratch/cache" -O -whole-module-optimization -module-name StackPaste \
        "$source_dir"/Sources/StackPaste/*.swift -o "$scratch/StackPaste-$architecture"
done
lipo -create "$scratch/StackPaste-arm64" "$scratch/StackPaste-x86_64" -output "$bundle/Contents/MacOS/StackPaste"
chmod 755 "$bundle/Contents/MacOS/StackPaste"
xcrun --sdk macosx swift -module-cache-path "$scratch/cache" "$source_dir/Packaging/DrawIcon.swift" "$bundle/Contents/Resources/AppIcon.png" "$source_dir/Packaging/AppArtwork.png"
xcrun --sdk macosx swift -module-cache-path "$scratch/cache" "$source_dir/Packaging/BuildMenuIcons.swift" "$bundle/Contents/Resources/MenuIcons" "$source_dir/Packaging/Icons/Stack.png" "$source_dir/Packaging/Icons/Classic.png"
codesign --force --sign - "$bundle"
ditto "$bundle" "$app"
printf '%s\n' "$app"
