#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-}" in
  "") flavor=local ;;
  --system-only) flavor=system ;;
  *) echo "Usage: bash build.sh [--system-only]" >&2; exit 2 ;;
esac
if [[ "$(uname -s)" != Darwin ]] || [[ "$(sw_vers -productVersion | cut -d. -f1)" -lt 26 ]]; then
  echo "TypeBye requires macOS 26 or later." >&2
  exit 1
fi
xcrun --find swift >/dev/null
if [[ "$flavor" == local && "$(uname -m)" != arm64 ]]; then
  echo "Qwen requires Apple Silicon. Use bash build.sh --system-only for macOS dictation." >&2
  exit 1
fi
export CLANG_MODULE_CACHE_PATH="$PWD/.build/ModuleCacheLocal"
export SWIFTPM_MODULECACHE_OVERRIDE="$CLANG_MODULE_CACHE_PATH"
swift test --cache-path "$PWD/.build/cache" --config-path "$PWD/.build/config" --security-path "$PWD/.build/security" -c release
dst="$PWD/dist/$flavor"
mkdir -p "$dst"
stage="$(mktemp -d "$PWD/.build/typebye.XXXXXXXX")"
app="$stage/TypeBye.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp .build/release/TypeBye "$app/Contents/MacOS/"
swift Diagnostics/Icon.swift "$stage/TypeBye.iconset"
iconutil -c icns "$stage/TypeBye.iconset" -o "$app/Contents/Resources/TypeBye.icns"
cp Info.plist "$app/Contents/"
cp NOTICE LICENSE "$app/Contents/Resources/"
mkdir -p "$app/Contents/Resources/Fonts"
cp Resources/Fonts/YoungSerif-Regular.ttf Resources/Fonts/OFL.txt "$app/Contents/Resources/Fonts/"
for locale in Resources/*.lproj; do
  plutil -lint "$locale/InfoPlist.strings"
  cp -R "$locale" "$app/Contents/Resources/"
done
if [[ "$flavor" == local ]]; then
  runtime="$app/Contents/Resources/QwenRuntime"
  if [[ -n "${TYPEBYE_RUNTIME:-}" ]]; then
    ditto "$TYPEBYE_RUNTIME" "$runtime"
  else
    /usr/bin/python3 -I -B Worker/setup.py "$runtime"
  fi
  cp Worker/qwen.py Worker/speakers.py "$runtime/"
  test -x "$runtime/bin/python3.12"
  for model in model/model.safetensors diarization/model.onnx diarization/embedding.onnx; do
    test -f "$runtime/$model"
  done
  mkdir -p "$app/Contents/Helpers"
  d=.build/release
  objects=()
  for src in Sources/OpenBeanKit/*.swift; do
    objects+=("$d/OpenBeanKit.build/$(basename "$src").o")
  done
  cli="$app/Contents/Helpers/TypeByeTranscribe"
  swiftc -O -parse-as-library -swift-version 5 -module-cache-path .build/ModuleCacheLocal -I "$d/Modules" \
    Diagnostics/Transcribe.swift Sources/TypeBye/{ArchivedMeeting,MacArchive,Meeting,QwenRunner,SpeakerTurns}.swift \
    "${objects[@]}" -o "$cli"
  codesign --force --sign - --identifier io.github.clarefan.TypeBye.Transcribe "$cli"
fi
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - --identifier io.github.clarefan.TypeBye "$app"
codesign --verify --deep --strict "$app"
if [[ -e "$dst/TypeBye.app" ]]; then
  mv "$dst/TypeBye.app" "$stage/previous.app"
fi
mv "$app" "$dst/TypeBye.app"
echo "Built $dst/TypeBye.app"
