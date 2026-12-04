#!/bin/bash
# 放羊 SheepHerd · 本地生成 App Store 截图（开发者自用，不进游戏界面）
#
#   bash store_shots.sh              中文、英文、法文各生成 5 张（2880×1800）
#   bash store_shots.sh en fr        只生成指定的语言（zh / en / fr）
#   OUT=~/Desktop/shots bash store_shots.sh     换输出目录（默认：图片/SheepHerd/AppStore/<语言>/）
#   SKIP_BUILD=1 bash store_shots.sh            已经打过开发版，跳过编译
#
# 会先用 build.sh 打一个开发版，再用它的存档画面截图；截完自动退出，不改存档、不改游戏里的语言设置
set -e
cd "$(dirname "$0")"

LANGS=("$@")
[ ${#LANGS[@]} -eq 0 ] && LANGS=(zh en fr)
OUT="${OUT:-$HOME/Pictures/SheepHerd/AppStore}"
BIN="SheepHerd.app/Contents/MacOS/SheepHerd"

if [ "${SKIP_BUILD:-0}" != "1" ] || [ ! -x "$BIN" ]; then
    bash build.sh dev
fi
pkill -x SheepHerd 2>/dev/null || true
mkdir -p "$OUT"

for L in "${LANGS[@]}"; do
    case "$L" in
        zh) AL="zh-Hans" ;;
        en|fr) AL="$L" ;;
        *) echo "❌ 不认识的语言：$L（可以用 zh en fr）"; exit 1 ;;
    esac
    echo "📸 正在生成 $L 截图..."
    "$BIN" --store-shots --out "$OUT" -SheepHerdLang "$L" -AppleLanguages "($AL)" &
    PID=$!
    ( sleep 120; kill "$PID" 2>/dev/null ) &
    WATCH=$!
    if ! wait "$PID"; then
        kill "$WATCH" 2>/dev/null || true
        echo "❌ $L 截图失败（超时或牧场没画出来）"
        exit 1
    fi
    kill "$WATCH" 2>/dev/null || true
done

echo "✅ 截图做好了：$OUT"
open "$OUT"
