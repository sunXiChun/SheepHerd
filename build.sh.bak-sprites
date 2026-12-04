#!/bin/bash
# 放羊 SheepHerd 一键打包
#
#   bash build.sh            开发版：带 🧪 测试工具，不开沙盒，沿用现在的存档（和以前一样）
#   bash build.sh mastest    上架版的本地试玩：开沙盒、去掉测试工具，用本机临时签名，检查沙盒里一切正常
#   bash build.sh mas        上架版：开沙盒、用你的证书签名，生成上传 App Store 的 .pkg
#
# 打出来的是「通用版」：Apple 芯片和 Intel 的 Mac 都能用，最低支持 macOS 11（Big Sur）
# 开发版只要 Xcode 命令行工具；上架版需要完整的 Xcode 26 或更新版本（App Store 的要求）
set -e
cd "$(dirname "$0")"

MODE="${1:-dev}"
case "$MODE" in dev|mastest|mas) ;; *) echo "用法：bash build.sh [dev|mastest|mas]"; exit 1 ;; esac

[ -f appstore.conf ] && source appstore.conf
APP_VERSION="${APP_VERSION:-3.0}"
BUILD_NUMBER="${BUILD_NUMBER:-20}"
DEV_BUNDLE_ID="${DEV_BUNDLE_ID:-local.sheepherd}"
CATEGORY="${CATEGORY:-public.app-category.simulation-games}"

APP="SheepHerd.app"
MIN_OS="11.0"
fail() { echo "❌ $1"; exit 1; }

# ---------- 上架前检查 ----------
if [ "$MODE" = "mas" ]; then
    echo "🔍 检查上架配置（appstore.conf）..."
    [[ "$BUNDLE_ID" == *example* || -z "$BUNDLE_ID" ]] && fail "请在 appstore.conf 里填你自己的 BUNDLE_ID"
    [[ ${#TEAM_ID} -eq 10 ]] || fail "请在 appstore.conf 里填 10 位的 TEAM_ID"
    [[ "$PRIVACY_URL" == https://* ]] || fail "请在 appstore.conf 里填 https 开头的 PRIVACY_URL（隐私政策网址）"
    [[ "$SUPPORT_URL" == https://* ]] || fail "请在 appstore.conf 里填 https 开头的 SUPPORT_URL（技术支持网址）"
    [ -f "$PROVISION_PROFILE" ] || fail "找不到描述文件 $PROVISION_PROFILE（见 appstore.conf 里的说明）"
    xcodebuild -version >/dev/null 2>&1 || fail "上架版需要完整的 Xcode（不只是命令行工具）：从 App Store 安装 Xcode，再运行 sudo xcode-select -s /Applications/Xcode.app"
    XMAJOR=$(xcodebuild -version | awk 'NR==1{split($2,a,"."); print a[1]}')
    [ "$XMAJOR" -ge 26 ] || fail "App Store 现在要求用 Xcode 26 或更新版本打包，你的是 Xcode $XMAJOR"
    security find-identity -v -p codesigning | grep -q "$APP_SIGN_ID" || fail "钥匙串里找不到应用签名证书「$APP_SIGN_ID」"
    security find-identity -v | grep -q "$INSTALLER_SIGN_ID" || fail "钥匙串里找不到安装包签名证书「$INSTALLER_SIGN_ID」"
fi

if [ "$MODE" = "dev" ]; then
    BID="$DEV_BUNDLE_ID"
    FLAGS="-O -D DEBUG"
else
    BID="${BUNDLE_ID:-com.example.sheepherd}"
    FLAGS="-O -whole-module-optimization"
fi

rm -rf "$APP" build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build
SDK="$(xcrun --sdk macosx --show-sdk-path)"

# 与 Xcode 的活动目标一致，跳过早期版本留下的窗口和存档槽原型。
SOURCES=()
for source in *.swift; do
    case "$source" in
        Slots.swift) continue ;;
    esac
    SOURCES+=("$source")
done

echo "🔨 正在编译 Apple 芯片版（arm64）..."
swiftc $FLAGS -sdk "$SDK" -target "arm64-apple-macos$MIN_OS" -o build/SheepHerd-arm64 "${SOURCES[@]}" \
    -framework Cocoa -framework UserNotifications

echo "🔨 正在编译 Intel 版（x86_64）..."
swiftc $FLAGS -sdk "$SDK" -target "x86_64-apple-macos$MIN_OS" -o build/SheepHerd-x86_64 "${SOURCES[@]}" \
    -framework Cocoa -framework UserNotifications

echo "🧩 合并成通用版..."
lipo -create build/SheepHerd-arm64 build/SheepHerd-x86_64 -output "$APP/Contents/MacOS/SheepHerd"

# ---------- 资源 ----------
RES="$APP/Contents/Resources"
if [ -d assets ]; then cp assets/*.jpg "$RES/" 2>/dev/null || true; fi
if [ -d i18n ]; then
    cp i18n/*.json "$RES/" 2>/dev/null || true
    for d in i18n/*.lproj; do [ -d "$d" ] && cp -R "$d" "$RES/"; done
fi
[ -f PrivacyInfo.xcprivacy ] && cp PrivacyInfo.xcprivacy "$RES/"

# 优先使用包含小尺寸专用图标的 icns；缺失时才从 1024 原图生成。
if [ -f assets/AppIcon.icns ]; then
    cp assets/AppIcon.icns "$RES/AppIcon.icns"
elif [ -f assets/AppIcon-1024.png ] && command -v iconutil >/dev/null; then
    IS=build/AppIcon.iconset
    mkdir -p "$IS"
    for s in 16 32 128 256 512; do
        sips -z $s $s assets/AppIcon-1024.png --out "$IS/icon_${s}x${s}.png" >/dev/null
        sips -z $((s*2)) $((s*2)) assets/AppIcon-1024.png --out "$IS/icon_${s}x${s}@2x.png" >/dev/null
    done
    iconutil -c icns "$IS" -o "$RES/AppIcon.icns"
fi

# ---------- Info.plist ----------
DIST="dev"; [ "$MODE" != "dev" ] && DIST="mas"
DT=""
if xcodebuild -version >/dev/null 2>&1; then
    # 和 Xcode 打出来的应用一样写上 SDK、Xcode 版本，App Store 会检查
    XV=$(xcodebuild -version | awk 'NR==1{print $2}')
    XB=$(xcodebuild -version | awk 'NR==2{print $3}')
    IFS=. read -r X1 X2 X3 <<< "$XV"
    DTX=$(printf "%02d%d%d" "${X1:-0}" "${X2:-0}" "${X3:-0}")
    SV=$(xcrun --sdk macosx --show-sdk-version)
    SB=$(xcrun --sdk macosx --show-sdk-build-version)
    OSB=$(sw_vers -buildVersion)
    DT="    <key>DTCompiler</key><string>com.apple.compilers.llvm.clang.1_0</string>
    <key>DTPlatformBuild</key><string>$SB</string>
    <key>DTPlatformName</key><string>macosx</string>
    <key>DTPlatformVersion</key><string>$SV</string>
    <key>DTSDKBuild</key><string>$SB</string>
    <key>DTSDKName</key><string>macosx$SV</string>
    <key>DTXcode</key><string>$DTX</string>
    <key>DTXcodeBuild</key><string>$XB</string>
    <key>BuildMachineOSBuild</key><string>$OSB</string>"
fi

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>SheepHerd</string>
    <key>CFBundleIdentifier</key><string>$BID</string>
    <key>CFBundleName</key><string>SheepHerd</string>
    <key>CFBundleDisplayName</key><string>SheepHerd</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundleShortVersionString</key><string>$APP_VERSION</string>
    <key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleDevelopmentRegion</key><string>zh-Hans</string>
    <key>CFBundleLocalizations</key>
    <array><string>zh-Hans</string><string>en</string><string>fr</string></array>
    <key>CFBundleSupportedPlatforms</key>
    <array><string>MacOSX</string></array>
    <key>LSApplicationCategoryType</key><string>$CATEGORY</string>
    <key>LSMinimumSystemVersion</key><string>$MIN_OS</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSHumanReadableCopyright</key><string>$COPYRIGHT</string>
    <key>ITSAppUsesNonExemptEncryption</key><false/>
    <key>NSAppTransportSecurity</key>
    <dict><key>NSAllowsLocalNetworking</key><true/></dict>
    <key>SHDistribution</key><string>$DIST</string>
    <key>SHPrivacyPolicyURL</key><string>$PRIVACY_URL</string>
    <key>SHSupportURL</key><string>$SUPPORT_URL</string>
    <key>SHSupportEmail</key><string>$SUPPORT_EMAIL</string>
$DT
</dict>
</plist>
EOF
plutil -lint "$APP/Contents/Info.plist" >/dev/null || fail "Info.plist 格式不对"

# 旧版本还开着的话先关掉，否则 open 只会切回旧版本
pkill -x SheepHerd 2>/dev/null || true

# ---------- 签名 ----------
if [ "$MODE" = "dev" ]; then
    codesign --force -s - "$APP" >/dev/null 2>&1 || true
    rm -rf build
    rm -f SheepHerd.zip
    ditto -c -k --keepParent "$APP" SheepHerd.zip
    echo "✅ 开发版打包完成：$(pwd)/$APP"
    echo "   支持：$(lipo -archs "$APP/Contents/MacOS/SheepHerd") · macOS $MIN_OS 及以上"
    echo "📦 发给别的 Mac 用这个：$(pwd)/SheepHerd.zip"
    echo "▶️  运行：open \"$(pwd)/$APP\""
    exit 0
fi

if [ "$MODE" = "mastest" ]; then
    codesign --force -s - --entitlements SheepHerd.entitlements "$APP"
    rm -rf build
    echo "✅ 上架版（沙盒试玩）打包完成：$(pwd)/$APP"
    echo "   这一版开了沙盒、没有测试工具，存档和开发版分开（Bundle ID：$BID）"
    echo "   请重点试：分享（保存图片、各平台）、切换语言、通知、重新圈地"
    echo "▶️  运行：open \"$(pwd)/$APP\""
    exit 0
fi

# mas：正式签名 + 安装包
cp "$PROVISION_PROFILE" "$APP/Contents/embedded.provisionprofile"
ENT=build/mas.entitlements
cp SheepHerd.entitlements "$ENT"
/usr/libexec/PlistBuddy -c "Add :com.apple.application-identifier string $TEAM_ID.$BID" "$ENT"
/usr/libexec/PlistBuddy -c "Add :com.apple.developer.team-identifier string $TEAM_ID" "$ENT"

echo "🔏 正在签名..."
codesign --force --options runtime --sign "$APP_SIGN_ID" --entitlements "$ENT" "$APP"
codesign --verify --strict --verbose=2 "$APP"

PKG="SheepHerd-$APP_VERSION-$BUILD_NUMBER.pkg"
echo "📦 正在生成安装包..."
rm -f "$PKG"
productbuild --component "$APP" /Applications --sign "$INSTALLER_SIGN_ID" "$PKG"
pkgutil --check-signature "$PKG" | head -3
rm -rf build

echo ""
echo "✅ 上架安装包做好了：$(pwd)/$PKG"
echo "   版本 $APP_VERSION（$BUILD_NUMBER） · Bundle ID $BID · $(lipo -archs "$APP/Contents/MacOS/SheepHerd")"
echo "⬆️  上传：打开 Mac 上的 Transporter（App Store 免费下载），登录开发者账号，把 $PKG 拖进去点「交付」"
echo "   下次再提交，记得把 appstore.conf 里的 BUILD_NUMBER 加 1"
