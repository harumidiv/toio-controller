#!/bin/sh
# アプリの画面をシミュレータで撮り、assets/ に保存する
# 使い方: ./capture.sh <ToioController.appのパス> [iphone|duo|ipad]
#   端末を省略すると全部撮る。iPadの画像の後処理にPillowを使う(Pillowの入ったPythonは PYTHON= で渡せる)
#   DEBUGビルドのアプリを渡す(-screenshotScreen はDEBUGビルドだけで使える起動引数)
# 撮影専用のシミュレータ「Screenshot iPhone 17 Pro Max」「Screenshot iPhone Duo」「Screenshot iPad Pro 13」が無ければ作る
set -eu
cd "$(dirname "$0")"

APP="$1"
TARGET="${2:-all}"
BUNDLE_ID=harumidiv.toio.controller
PYTHON="${PYTHON:-python3}"
SETTING_ARGS="-screenshotScreen setting -appReview YES -up 90 -left 35 -right 50 -down 75"
CONTROL_ARGS="-screenshotScreen control -appReview YES"
PROGRAMMING_ARGS="-screenshotScreen programming -appReview YES"

simulator() {
  name=$1; type=$2; runtime=$3
  udid=$(xcrun simctl list devices | grep "$name (" | head -1 | sed -E 's/.*\(([0-9A-F-]+)\).*/\1/')
  if [ -z "$udid" ]; then
    udid=$(xcrun simctl create "$name" "$type" "$runtime")
  fi
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl spawn "$udid" defaults write -g AppleLanguages -array ja-JP
  xcrun simctl spawn "$udid" defaults write -g AppleLocale ja_JP
  xcrun simctl ui "$udid" appearance light
  xcrun simctl install "$udid" "$APP"
  echo "$udid"
}

# --terminate-running-process では前のプロセスが残って起動引数が効かないことがあるので、明示的に終了してから起動する
shoot() {
  udid=$1; out=$2; display=$3; shift 3
  xcrun simctl terminate "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
  sleep 2
  xcrun simctl launch "$udid" "$BUNDLE_ID" "$@" >/dev/null
  sleep 10
  if [ -n "$display" ]; then
    xcrun simctl io "$udid" screenshot --display="$display" "$out" >/dev/null 2>&1
  else
    xcrun simctl io "$udid" screenshot "$out" >/dev/null 2>&1
  fi
  echo "$out"
}

want() { [ "$TARGET" = all ] || [ "$TARGET" = "$1" ]; }

if want iphone; then
  IPHONE=$(simulator "Screenshot iPhone 17 Pro Max" com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro-Max com.apple.CoreSimulator.SimRuntime.iOS-27-0 | tail -1)
  shoot "$IPHONE" assets/iphone_control.png "" $CONTROL_ARGS
  shoot "$IPHONE" assets/iphone_setting.png "" $SETTING_ARGS
  shoot "$IPHONE" assets/iphone_programming.png "" $PROGRAMMING_ARGS
fi

if want duo; then
  DUO=$(simulator "Screenshot iPhone Duo" com.apple.CoreSimulator.SimDeviceType.iPhone-Duo com.apple.CoreSimulator.SimRuntime.iOS-27-1 | tail -1)
  # iPhone Duoのシミュレータは折りたたんだ状態で起動し、内側の画面は真っ黒になる。外側の画面(1398x2034)を指定して撮る
  DUO_OUTER=$(xcrun simctl io "$DUO" enumerate 2>&1 | awk '/UUID:/{u=$2} /Default width: 1398/{print u; exit}')
  shoot "$DUO" assets/duo_control.png "$DUO_OUTER" $CONTROL_ARGS
  shoot "$DUO" assets/duo_setting.png "$DUO_OUTER" $SETTING_ARGS
  # プログラミングは内側の画面(横向き 2853x2007)で撮る。シミュレータを開いて横向きにしておく(閉じたままだと真っ黒になる)
  DUO_INNER=$(xcrun simctl io "$DUO" enumerate 2>&1 | awk '/UUID:/{u=$2} /Default width: 2007/{print u; exit}')
  shoot "$DUO" assets/duo_programming.png "$DUO_INNER" $PROGRAMMING_ARGS
fi

if want ipad; then
  IPAD=$(simulator "Screenshot iPad Pro 13" com.apple.CoreSimulator.SimDeviceType.iPad-Pro-13-inch-M5-12GB com.apple.CoreSimulator.SimRuntime.iOS-27-0 | tail -1)
  # iPadのアプリは横向きに固定しているが、simctlの画像は端末の向き(縦 2064x2752)のまま撮れるので、横向き(2752x2064)に回す
  # シミュレータは縦向き(作った時のまま)で撮る。横に回していると回す向きが逆になる
  shoot "$IPAD" assets/ipad_control.png "" $CONTROL_ARGS
  shoot "$IPAD" assets/ipad_setting.png "" $SETTING_ARGS
  shoot "$IPAD" assets/ipad_programming.png "" $PROGRAMMING_ARGS
  for f in assets/ipad_control.png assets/ipad_setting.png assets/ipad_programming.png; do
    if [ "$(sips -g pixelHeight "$f" | awk '/pixelHeight/{print $2}')" -gt "$(sips -g pixelWidth "$f" | awk '/pixelWidth/{print $2}')" ]; then
      sips -r 270 "$f" >/dev/null
    fi
    # 縦向きの端末として撮れるので、ホームインジケータと角のつまみが横向きの画面の右端・右上に写る。白で消す(ステータスバーはそのまま)
    "$PYTHON" -c "
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert('RGB')
px = im.load()
w, h = im.size
# 濃い灰色(r,g,bがほぼ同じで暗い)の画素だけを白にし、端にかかったボタンの色や薄い枠線は残す
for x0, y0, x1, y1 in [(w - 60, 0, w, 62), (w - 45, 600, w, 1450)]:
    for y in range(y0, y1):
        for x in range(x0, x1):
            r, g, b = px[x, y]
            if max(r, g, b) - min(r, g, b) < 24 and max(r, g, b) < 200:
                px[x, y] = (255, 255, 255)
im.save(sys.argv[1])
" "$f"
  done
fi

echo "撮影した画面を開いて、目的の画面(コントローラ/設定/プログラミング)になっているか確かめてください"
