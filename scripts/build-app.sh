#!/bin/bash
# PokeTokenBar.app 번들 조립 + /Applications 설치
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="3.3.12"
APP_NAME="PokeTokenBar"
BUILD_DIR="build"
APP="$BUILD_DIR/$APP_NAME.app"

# README 가 Apple Silicon + Intel 지원을 약속하므로 배포 바이너리는 universal(arm64 + x86_64)이어야 한다.
# `swift build --arch arm64 --arch x86_64` 는 Xcode(xcbuild)가 필요해 Command Line Tools 만으로는 실패하므로
# 아키텍처별로 따로 빌드한 뒤 lipo 로 합친다. 로컬 개발에서 빌드 시간을 줄이려면 PTB_NATIVE_ARCH_ONLY=1.
ARCHS=(arm64 x86_64)
if [[ "${PTB_NATIVE_ARCH_ONLY:-0}" == "1" ]]; then
    [[ "${PTB_REQUIRE_STABLE_SIGN:-0}" == "1" ]] && { echo "   ✗ 릴리스 빌드는 PTB_NATIVE_ARCH_ONLY 를 쓸 수 없다 (universal 필수)." >&2; exit 1; }
    ARCHS=("$(uname -m)")
fi
echo "==> prepare offline battle engine"
./scripts/prepare-battle-engine.sh
SLICES=()
for arch in "${ARCHS[@]}"; do
    echo "==> swift build -c release --arch $arch"
    swift build -c release --arch "$arch"
    SLICES+=("$(swift build -c release --arch "$arch" --show-bin-path)/$APP_NAME")
done

echo "==> $APP 조립"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create "${SLICES[@]}" -output "$APP/Contents/MacOS/$APP_NAME"
lipo "$APP/Contents/MacOS/$APP_NAME" -verify_arch "${ARCHS[@]}"
echo "   archs: $(lipo -archs "$APP/Contents/MacOS/$APP_NAME")"
# 심볼 strip — 릴리스 바이너리 1.84MB → 0.80MB(-57%). codesign 전에 수행(서명 무효화 방지).
strip -rSTx "$APP/Contents/MacOS/$APP_NAME" 2>/dev/null || strip -rSx "$APP/Contents/MacOS/$APP_NAME"
cp assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp -R Sources/PokeTokenBar/Resources/BattleText "$APP/Contents/Resources/BattleText"
cp -R Sources/PokeTokenBar/Resources/BattleEffects "$APP/Contents/Resources/BattleEffects"
cp -R Sources/PokeTokenBar/Resources/Showmotion "$APP/Contents/Resources/Showmotion"
cp -R Sources/PokeTokenBar/Resources/PokeRogue "$APP/Contents/Resources/PokeRogue"
cp -R Sources/PokeTokenBar/Resources/PokeRoguePlayer "$APP/Contents/Resources/PokeRoguePlayer"
cp -R Sources/PokeTokenBar/Resources/ReleaseNotes "$APP/Contents/Resources/ReleaseNotes"
# Keep one physical resource copy in the standard signed resource-bundle location.
MODULE="$APP/Contents/Resources/PokeTokenBar_PokeTokenBar.bundle"
mkdir -p "$MODULE"
cp -R Sources/PokeTokenBar/Resources/ShopItems "$MODULE/ShopItems"
for resource in BattleText BattleEffects Showmotion PokeRogue PokeRoguePlayer ReleaseNotes; do
    mv "$APP/Contents/Resources/$resource" "$MODULE/$resource"
    ln -s "PokeTokenBar_PokeTokenBar.bundle/$resource" "$APP/Contents/Resources/$resource"
done
ENGINE="$APP/Contents/Resources/BattleEngine"
mkdir -p "$ENGINE/node_modules/pokemon-showdown/dist"
cp BattleEngine/challenge-buffs.cjs BattleEngine/challenge-state.cjs BattleEngine/challenge-policy.cjs BattleEngine/challenge-policy.json BattleEngine/challenge-policy-v1.cjs BattleEngine/challenge-policy-v1.json BattleEngine/challenge-policy-v2.json BattleEngine/challenge-cpu-rules.cjs BattleEngine/challenge-opponents.json BattleEngine/challenge-doubles-opponents.json BattleEngine/challenge-doubles-policy.cjs BattleEngine/challenge-doubles-lineup.cjs BattleEngine/challenge-doubles-lineup-model.json BattleEngine/engine.cjs BattleEngine/held-items.cjs BattleEngine/held-items.json BattleEngine/GoldSilverWildBattleIntro.wav BattleEngine/GoldSilverWildBattleLoop.wav BattleEngine/GoldSilverTrainerVictoryIntro.wav BattleEngine/GoldSilverTrainerVictoryLoop.wav BattleEngine/BattleRevolutionPlayerLost.wav BattleEngine/RubySapphireChampionVictory.wav BattleEngine/RubySapphireChampionBattle.wav "$ENGINE/"
cp BattleEngine/music/wild-battle-source.json BattleEngine/music/trainer-victory-source.json BattleEngine/music/player-lost-source.json BattleEngine/music/champion-victory-source.json BattleEngine/music/champion-battle-source.json "$ENGINE/"
if [[ ${#ARCHS[@]} -eq 1 ]]; then
    # Development builds only ship the requested CPU slice, including the helper runtime.
    lipo BattleEngine/runtime/node -thin "${ARCHS[0]}" -output "$ENGINE/node"
    chmod +x "$ENGINE/node"
else
    cp BattleEngine/runtime/node "$ENGINE/node"
fi
cp BattleEngine/runtime/node-v22.18.0-darwin-arm64/LICENSE "$ENGINE/NODE-LICENSE"
cp BattleEngine/node_modules/pokemon-showdown/LICENSE "$ENGINE/SHOWDOWN-LICENSE"
cp BattleEngine/node_modules/pokemon-showdown/package.json "$ENGINE/node_modules/pokemon-showdown/"
for directory in sim lib data config; do
    cp -R "BattleEngine/node_modules/pokemon-showdown/dist/$directory" "$ENGINE/node_modules/pokemon-showdown/dist/"
done
cp -R BattleEngine/node_modules/ts-chacha20 "$ENGINE/node_modules/"
find "$ENGINE/node_modules" -type f \( -name '*.map' -o -name '*.d.ts' \) -delete
cp BattleEngine/music/README.md "$ENGINE/MUSIC-SOURCE.md"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>io.github.chattymin.poketokenbar</string>
    <key>CFBundleName</key><string>$APP_NAME</string>
    <key>CFBundleExecutable</key><string>$APP_NAME</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSLocalNetworkUsageDescription</key>
    <string>Local network access is required to trade Pokémon and battle with nearby devices.</string>
    <key>NSBonjourServices</key>
    <array>
        <string>_ptb-trade._tcp</string>
        <string>_ptb-trade._udp</string>
        <string>_ptb-battle._tcp</string>
        <string>_ptb-battle._udp</string>
    </array>
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLName</key><string>io.github.chattymin.poketokenbar.agent</string>
            <key>CFBundleURLSchemes</key><array><string>poketokenbar</string></array>
        </dict>
    </array>
</dict>
</plist>
PLIST

# Keep the old LaunchAgent definition so SMAppService can query and unregister it
# when upgrading. New login items register the main app.
mkdir -p "$APP/Contents/Library/LaunchAgents"
cat > "$APP/Contents/Library/LaunchAgents/io.github.chattymin.poketokenbar.login.bundle.plist" <<AGENT
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key><string>io.github.chattymin.poketokenbar.login.bundle</string>
    <key>BundleProgram</key><string>Contents/MacOS/$APP_NAME</string>
    <key>RunAtLoad</key><true/>
    <key>KeepAlive</key>
    <dict>
        <key>SuccessfulExit</key><false/>
    </dict>
    <key>ThrottleInterval</key><integer>10</integer>
    <key>LimitLoadToSessionType</key><string>Aqua</string>
    <key>ProcessType</key><string>Interactive</string>
</dict>
</plist>
AGENT
# Retain the old plist name so ServiceManagement can resolve and unregister that job.
# If macOS reads this plist from an in-place upgrade before migration, it also starts this bundle.
sed 's/poketokenbar\.login\.bundle</poketokenbar.login</' \
    "$APP/Contents/Library/LaunchAgents/io.github.chattymin.poketokenbar.login.bundle.plist" \
    > "$APP/Contents/Library/LaunchAgents/io.github.chattymin.poketokenbar.login.plist"

echo "==> codesign"
SIGN_IDENTITY="${CODESIGN_IDENTITY:-PokeTokenBar Local}"
# 안정적 Keychain ACL 을 위해서는 인증서 존재가 아니라 유효한 codesigning identity 가 필요하다.
if security find-identity -v -p codesigning | grep -F "\"$SIGN_IDENTITY\"" >/dev/null; then
    # 안정적 자체 서명 신원 → 재빌드해도 Keychain "항상 허용" 유지
    codesign --force -s "$SIGN_IDENTITY" "$ENGINE/node"
    codesign --force -s "$SIGN_IDENTITY" "$APP"
else
    # 인증서 없음 → ad-hoc (빌드마다 cdhash 변경 = Keychain 재프롬프트 가능)
    if [[ "${PTB_REQUIRE_STABLE_SIGN:-0}" == "1" ]]; then
        # 릴리스 경로(release.sh 가 세팅). ad-hoc 릴리스는 사용자 Keychain 승인을 깨므로 절대 금지.
        echo "   ✗ PTB_REQUIRE_STABLE_SIGN=1 인데 '$SIGN_IDENTITY' 유효 identity 없음 → ad-hoc 금지, 중단." >&2
        echo "     ./scripts/create-signing-cert.sh 실행 후 다시 시도하세요." >&2
        exit 1
    fi
    echo "   ('$SIGN_IDENTITY' 유효 codesigning identity 없음 → ad-hoc 서명 — 로컬 개발용)"
    echo "   반복 Keychain 허용 프롬프트를 줄이려면 ./scripts/create-signing-cert.sh 실행 후 다시 빌드하세요."
    codesign --force -s - "$ENGINE/node"
    codesign --force -s - "$APP"
fi

if [[ "${PTB_SKIP_INSTALL:-0}" == "1" ]]; then
    echo "완료: $APP (installation skipped)"
    exit 0
fi

echo "==> 기존 인스턴스 종료 + /Applications 설치"
pkill -x "$APP_NAME" 2>/dev/null || true
rm -rf "/Applications/$APP_NAME.app"
cp -R "$APP" /Applications/

echo "완료: open /Applications/$APP_NAME.app"
