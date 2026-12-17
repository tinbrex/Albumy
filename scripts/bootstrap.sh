#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
platform="${1:-both}"
case "$platform" in android|ios|both) ;; *) echo 'Usage: bootstrap.sh android|ios|both'; exit 1;; esac
# The exact native templates are generated from the stable Flutter version
# installed by GitHub Actions. No local Flutter SDK is required.
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
targets="$platform"
if [ "$platform" = both ]; then targets="android,ios"; fi
flutter create --no-pub --platforms="$targets" --org com.tinbrex --project-name albumy   --android-language kotlin --ios-language swift "$tmp/albumy"
cp "$tmp/albumy/.metadata" .
if [ "$platform" = android ] || [ "$platform" = both ]; then
  if [ -e android ]; then echo "android already exists; refusing to overwrite"; exit 1; fi
  cp -R "$tmp/albumy/android" .
fi
if [ "$platform" = ios ] || [ "$platform" = both ]; then
  if [ -e ios ]; then echo "ios already exists; refusing to overwrite"; exit 1; fi
  cp -R "$tmp/albumy/ios" .
fi
python3 scripts/configure_platforms.py --platform "$platform"
flutter pub get
if [ "$platform" = both ]; then
  dart run flutter_launcher_icons -f pubspec.yaml
else
  icon_config="flutter_launcher_icons_ci.yaml"
  printf 'flutter_launcher_icons:\n  android: %s\n  ios: %s\n  image_path: assets/icon.png\n  remove_alpha_ios: true\n  min_sdk_android: 24\n' "$([ "$platform" = android ] && echo true || echo false)" "$([ "$platform" = ios ] && echo true || echo false)" > "$icon_config"
  dart run flutter_launcher_icons -f "$icon_config"
  rm -f "$icon_config"
fi
# Reapply after icon generation so permission and display name are guaranteed.
python3 scripts/configure_platforms.py --platform "$platform"
