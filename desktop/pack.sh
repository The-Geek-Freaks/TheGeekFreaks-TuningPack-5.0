#!/usr/bin/env bash
# Package the native executable. Run from desktop/ on the target OS.
set -euo pipefail
out="${1:?Specify an output directory}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
stage="$(mktemp -d)"
trap 'rm -rf -- "$stage"' EXIT
arch="$(go env GOARCH)"
os="$(go env GOOS)"
test "$(go env GOHOSTOS)" = "$os"
test "$(go env GOHOSTARCH)" = "$arch"
app='TGF Tuning Pack 5.0.1'
if [[ "$os" = darwin ]]; then
  name="TGF-Tuning-Pack-5.0.1-macOS-$arch"
  contents="$stage/$app.app/Contents"
  mkdir -p "$contents/MacOS" "$contents/Resources"
  binary="$contents/MacOS/tgf5"
  cat > "$contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>tgf5</string>
<key>CFBundleName</key><string>TGF Tuning Pack 5.0.1</string>
<key>CFBundleIdentifier</key><string>de.thegeekfreaks.tuningpack5</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>5.0.1</string>
<key>CFBundleVersion</key><string>5.0.1</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
  plutil -lint "$contents/Info.plist"
elif [[ "$os" = linux ]]; then
  name="TGF-Tuning-Pack-5.0.1-Linux-$arch"
  mkdir -p "$stage/$name"
  binary="$stage/$name/tgf5"
else
  exit 1
fi

view="$(dirname "$binary")/tgf5-view"
if [[ "$os" = darwin ]]; then
  clang -fobjc-arc -O2 -mmacosx-version-min=12.0 -framework Cocoa -framework WebKit native/window_darwin.m -o "$view"
  codesign --force --sign - "$view"
  digest="$(shasum -a 256 "$view" | cut -d' ' -f1)"
else
  pkg-config --atleast-version=2.40 webkit2gtk-4.1
  cc -O2 -Werror=implicit-function-declaration native/window_linux.c $(pkg-config --cflags --libs webkit2gtk-4.1) -o "$view"
  digest="$(sha256sum "$view" | cut -d' ' -f1)"
fi
CGO_ENABLED=0 go build -trimpath -buildvcs=false -ldflags="-s -w -X main.viewDigest=$digest" -o "$binary" .
"$binary" -version
{
  cat README.md
  printf '\n\nSource commit · %s\n' "$(git rev-parse HEAD)"
} > "$stage/README.md"
cp ../LICENSE "$stage/LICENSE"
cp ../NOTICE "$stage/NOTICE"
mkdir "$stage/vm"
cp vm/README.md vm/versions-5.0.csv "$stage/vm/"
if [[ "$os" = darwin ]]; then
  codesign --force --sign - "$stage/$app.app"
  codesign --verify --strict "$stage/$app.app"
  /usr/bin/ditto -c -k --norsrc "$stage" "$out/$name.zip"
  unzip -tq "$out/$name.zip"
else
  mv "$stage/README.md" "$stage/LICENSE" "$stage/NOTICE" "$stage/vm" "$stage/$name/"
  tar -C "$stage" -czf "$out/$name.tar.gz" "$name"
  tar -tzf "$out/$name.tar.gz"
fi
