#!/bin/sh
# Build a local development bundle without installing or launching it.
set -eu
cd "$(dirname "$0")/.."
build_product() {
    swift build --disable-automatic-resolution --product "$1"
}
build_product Latte
build_product EspressoRotationHelper
bin=$(swift build --disable-automatic-resolution --show-bin-path)
app="build/Latte.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
cp "Resources/Info.plist" "$contents/Info.plist"
cp "$bin/Latte" "$contents/MacOS/Latte"
mkdir -p "$contents/Helpers"
cp "$bin/EspressoRotationHelper" "$contents/Helpers/EspressoRotationHelper"
printf 'Built %s\n' "$app"
