#!/usr/bin/env bash
# Usage: package.sh <version> <arch> <dest> [variant]
# Copies the built APKs to <dest>: chromium-<version>-<arch>.apk and
# webview-<version>-<arch>.apk for the standard variant,
# desktop-<version>-<arch>.apk for the desktop one.
set -euo pipefail

version=${1:?version}
arch=${2:?arch}
dest=${3:?dest}
variant=${4:-standard}
root=${CHROMIUM_ROOT:-$PWD/chromium}

mkdir -p "$dest"
if [[ $variant == desktop ]]; then
  cp "$root/src/out/$arch-desktop/apks/ChromePublic.apk" "$dest/desktop-$version-$arch.apk"
  ls -l "$dest"
  exit
fi
apks=$root/src/out/$arch/apks
cp "$apks/ChromePublic.apk" "$dest/chromium-$version-$arch.apk"
webview=$(find "$apks" -maxdepth 1 -name 'SystemWebView*.apk' ! -name '*Shell*' | head -1)
cp "$webview" "$dest/webview-$version-$arch.apk"
ls -l "$dest"
