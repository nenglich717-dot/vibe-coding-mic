#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
dist="$root/成品"
app="$dist/手机输入到 Mac.app"
mode="${1:-run}"
case "$mode" in run|--build|--verify) ;; *) echo 'usage: build_and_run.sh [--build|--verify]' >&2; exit 2 ;; esac
mkdir -p "$dist"
stage=$(mktemp -d "$dist/.build.XXXXXX")
trap 'if [[ ! -e "$stage/keep-backups" ]]; then rm -rf "$stage"; fi' EXIT
bundle="$stage/手机输入到 Mac.app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"

sha256() {
    /usr/bin/shasum -a 256 < "$1" | awk '{print $1}'
}

build_public_shortcut() (
    local name='输入到 Mac.shortcut'
    local unsigned="$stage/$name" signed="$bundle/Contents/Resources/$name"
    local cache="$dist/.public-shortcuts" template_hash cached signed_hash
    /usr/bin/python3 Phone/make_shortcut.py "$unsigned"
    template_hash=$(sha256 "$unsigned")
    # Reuse a locally signed copy only while the template and artifact hashes match.
    for cached in "$cache/$template_hash-"*.shortcut; do
        [[ -f "$cached" && ! -L "$cached" ]] || continue
        cp "$cached" "$signed"
        signed_hash=$(sha256 "$signed")
        if [[ "${cached##*/}" == "$template_hash-$signed_hash.shortcut" && -s "$signed" ]]; then
            return 0
        fi
    done

    # Shortcuts can fail to save on external volumes. Give its signing service
    # a local input and output, then publish the result on the build volume.
    local signing_dir pending="$stage/signed-template.shortcut"
    signing_dir=$(mktemp -d /private/tmp/remote-input-sign.XXXXXXXX)
    trap 'rm -rf "$signing_dir"' EXIT
    mkdir "$signing_dir/out"
    cp "$unsigned" "$signing_dir/$name"
    /usr/bin/shortcuts sign --mode anyone --input "$signing_dir/$name" --output "$signing_dir/out/$name"
    if [[ ! -s "$signing_dir/out/$name" ]]; then
        echo '快捷指令签名没有生成文件。' >&2
        return 1
    fi
    cp "$signing_dir/out/$name" "$pending"
    signed_hash=$(sha256 "$pending")
    cp "$pending" "$signed"
    mkdir -p "$cache"
    mv -f "$pending" "$cache/$template_hash-$signed_hash.shortcut"
)

swift_flags=(-O)
identity="${MAC_CODESIGN_IDENTITY:--}"
if [[ -f "$root/.public-release" ]]; then
    swift_flags+=(-D PUBLIC_BUILD)
    build_public_shortcut
else
    cp 'Phone/输入到 Mac.shortcut' "$bundle/Contents/Resources/"
    # Reuse a single local development identity for stable Accessibility approval.
    if [[ -z "${MAC_CODESIGN_IDENTITY:-}" ]]; then
        identity=$(/usr/bin/security find-identity -v -p codesigning | awk '/"Apple Development:/ {key=$2; n++} END {print (n==1 ? key : "-")}')
    fi
fi
xcrun swiftc "${swift_flags[@]}" MacApp/main.swift MacApp/ClipboardReceiver.swift MacPaste/Paste.swift -o "$bundle/Contents/MacOS/RemoteDoubaoInput"
cp MacApp/Info.plist "$bundle/Contents/"
sign_bundle() {
    /usr/bin/codesign --force --sign "$identity" --timestamp=none "$1"
    /usr/bin/codesign --verify --strict "$1"
}
sign_bundle "$bundle"
xcrun swiftc "${swift_flags[@]}" script/ReceiverLauncher.swift -o "$stage/ReceiverLauncher"
build_launcher() {
    local name="$1" action="$2" contents="$stage/$1.app/Contents"
    mkdir -p "$contents/MacOS" "$contents/Resources"
    cp "$stage/ReceiverLauncher" "$contents/MacOS/"
    if [[ "$action" == Start ]]; then
        touch "$contents/Resources/start-receiving"
    fi
    cat > "$contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleIdentifier</key><string>org.vibecodingmic.receiver.$action</string>
  <key>CFBundleExecutable</key><string>ReceiverLauncher</string>
  <key>CFBundleName</key><string>$name</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSUIElement</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
PLIST
    sign_bundle "$stage/$name.app"
}
build_launcher '启动接收器' Start
build_launcher '关闭接收器' Stop
/usr/bin/python3 script/publish_bundles.py "$root" "$stage"
case "$mode" in
    --build) ;;
    --verify) "$app/Contents/MacOS/RemoteDoubaoInput" status ;;
    run) /usr/bin/open "$app" ;;
esac
