#!/usr/bin/env bash
# Local debug builds. Stage iOS overrides in a copy and keep SDK settings private.
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
target=${1:-}
case "$target" in
    android|ios|pck) ;;
    *) echo "Usage: $0 {android|ios|pck}" >&2; exit 2 ;;
esac
die() { echo "$*" >&2; exit 1; }
engine=$(command -v "${GODOT:-godot}") || die "Godot 4.8 required. Set GODOT to the editor executable."
case "$("$engine" --version)" in
    4.8.stable.*) ;;
    *) die "Expected Godot 4.8 stable." ;;
esac
mkdir -p builds
touch builds/.gdignore
temp=$(mktemp -d "${TMPDIR:-/tmp}/julius-export.XXXXXXXX")
trap 'rm -rf "$temp"' EXIT
project="$root"
if [[ "$target" == ios ]]; then
    [[ $(uname -s) == Darwin ]] || die "iOS export requires macOS + Xcode."
    team=${IOS_TEAM_ID:-0000000000}
    [[ "$team" =~ ^[A-Z0-9]{10}$ ]] || die "Invalid IOS_TEAM_ID"
    project="$temp/project"
    mkdir -p "$project"
    cp -R CREDITS.txt LICENSE project.godot main.tscn icon.svg game fonts audio "$project/"
    if [[ -d emoji ]]; then cp -R emoji "$project/"; fi
    sed "s/^application\/app_store_team_id=.*/application\/app_store_team_id=\"$team\"/" \
        export_presets.cfg > "$project/export_presets.cfg"
fi

if [[ "$target" == android ]]; then
    if [[ $(uname -s) == Darwin ]]; then
        templates="$HOME/Library/Application Support/Godot/export_templates"
        android_default="$HOME/Library/Android/sdk"
        if [[ -z ${JAVA_HOME:-} ]]; then
            JAVA_HOME=$(/usr/libexec/java_home -v 17 2>/dev/null || true)
            if [[ -z $JAVA_HOME && -d /opt/homebrew/opt/openjdk@17 ]]; then
                JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home
            fi
        fi
    else
        templates="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates"
        android_default="$HOME/Android/Sdk"
    fi
    export ANDROID_HOME="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$android_default}}"
    export ANDROID_SDK_ROOT="$ANDROID_HOME"
    [[ -x "$ANDROID_HOME/platform-tools/adb" ]] || die "Set ANDROID_HOME to the SDK containing platform-tools/adb."
    [[ -x "${JAVA_HOME:-}/bin/keytool" ]] || die "Set JAVA_HOME to the JDK 17 home."
    export JAVA_HOME
    export PATH="$JAVA_HOME/bin:$PATH"
    signer=""
    for f in "$ANDROID_HOME"/build-tools/*/apksigner; do
        if [[ -x "$f" ]]; then signer=$f; fi
    done
    [[ -n $signer ]] || die "Missing Android SDK build-tools/apksigner."
    # Keep the macOS editor inside its signed bundle. Linux CI uses a fresh editor.
    templates=${GODOT_EXPORT_TEMPLATES:-$templates}
    [[ -f "$templates/4.8.stable/android_debug.apk" ]] || die "Missing Android debug template in $templates/4.8.stable"
    if [[ $(uname -s) != Darwin ]]; then
        cp -L "$engine" "$temp/Godot"
        engine="$temp/Godot"
        touch "$temp/_sc_"
        mkdir -p "$temp/editor_data/export_templates"
        ln -s "$templates/4.8.stable" "$temp/editor_data/export_templates/4.8.stable"
        ln -s "$JAVA_HOME" "$temp/editor_data/java-sdk-17"
        ln -s "$ANDROID_HOME" "$temp/editor_data/android-sdk"
    fi
    if [[ -z ${GODOT_ANDROID_KEYSTORE_DEBUG_PATH:-} ]]; then
        export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$HOME/.android/julius-debug.keystore"
        export GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey
        export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android
        if [[ ! -f "$GODOT_ANDROID_KEYSTORE_DEBUG_PATH" ]]; then
            mkdir -p "$HOME/.android"
            (umask 077; keytool -genkeypair -noprompt -keyalg RSA -keysize 2048 \
                -keystore "$GODOT_ANDROID_KEYSTORE_DEBUG_PATH" -alias androiddebugkey \
                -storepass android -keypass android -dname "CN=Julius Debug" -validity 10000)
        fi
    fi
fi

"$engine" --headless --path "$project" --import
case "$target" in
    pck)
        "$engine" --headless --path "$project" --export-pack Desktop "$temp/Julius.pck"
        test -s "$temp/Julius.pck"
        mv "$temp/Julius.pck" builds/
        echo "godot --main-pack $root/builds/Julius.pck"
        ;;
    android)
        "$engine" --headless --path "$project" --export-debug Android "$temp/Julius.apk"
        "$signer" verify --verbose "$temp/Julius.apk"
        mv "$temp/Julius.apk" builds/
        echo "$root/builds/Julius.apk"
        ;;
    ios)
        mkdir -p "$temp/ios"
        "$engine" --headless --path "$project" --export-debug iOS "$temp/ios/Julius.xcodeproj"
        test -s "$temp/ios/Julius.xcodeproj/project.pbxproj"
        # Same app and signing settings, with a second Run action for playing
        # on a phone without waiting for LLDB. Leave the debug scheme intact.
        schemes="$temp/ios/Julius.xcodeproj/xcshareddata/xcschemes"
        sed '/<LaunchAction/,/<\/LaunchAction>/ {
            s/selectedDebuggerIdentifier[[:space:]]*=[[:space:]]*"[^"]*"/selectedDebuggerIdentifier=""/
            s/selectedLauncherIdentifier[[:space:]]*=[[:space:]]*"[^"]*"/selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.PosixSpawn"/
        }' "$schemes/Julius.xcscheme" > "$schemes/Julius Play.xcscheme"
        grep -q 'Launcher.PosixSpawn' "$schemes/Julius Play.xcscheme" || die "Failed to prepare Julius Play"
        # Never silently export an engine logo if the artwork goes missing.
        for scale in 2 3; do
            cmp "$project/game/launch/splash${scale}x.png" \
                "$temp/ios/Julius/Images.xcassets/"SplashImage*.imageset/"splash@${scale}x.png"
        done
        # The game uses none of these services. Omit empty engine placeholders.
        plist="$temp/ios/Julius/Julius-Info.plist"
        for key in NSCameraUsageDescription NSPhotoLibraryUsageDescription NSMicrophoneUsageDescription; do
            if [[ -z $(plutil -extract "$key" raw "$plist" 2>/dev/null || true) ]]; then
                plutil -remove "$key" "$plist" 2>/dev/null || true
            fi
        done
        if [[ -e builds/ios ]]; then
            backup=$(mktemp -d "$root/builds/ios-previous.XXXXXXXX")
            mv builds/ios "$backup/"
            echo "Previous iOS export saved to $backup/ios"
        fi
        mv "$temp/ios" builds/
        echo "$root/builds/ios/Julius.xcodeproj"
        if [[ ${IOS_BUILD:-0} == 1 ]]; then
            xcodebuild -project builds/ios/Julius.xcodeproj -scheme Julius \
                -configuration Debug -destination 'generic/platform=iOS' \
                -derivedDataPath "$root/builds/DerivedData" \
                CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
        fi
        ;;
esac
