#!/usr/bin/env bash
# 把 iOS 编译产物挪出 iCloud Drive —— 这条路是 iOS 构建能在本机跑通的前提。
#
# 为什么需要它：
#   项目放在 ~/Documents 下（iCloud 同步目录）。iCloud 会给**目录**挂一个
#   com.apple.FinderInfo 标记（存文件夹的颜色/展开状态）。苹果的 codesign
#   看到 bundle 目录带这个标记就拒绝签名，报：
#       Failed to codesign .../Flutter.framework/Flutter with identity -
#       resource fork, Finder information, or similar detritus not allowed
#   而且这个标记删不掉：xattr -d 返回 0，几秒后 iCloud 又给它加回去。
#   Flutter 自己只会清二进制上的 xattr，不会清外层 .framework 目录，所以清不干净。
#
#   解法：让 build 目录指向 iCloud 之外的路径。iCloud 不同步软链接指向的内容，
#   所以那个标记不会落下来，签名就过了。
#
# 用法：
#   bash scripts/ios-build-dir.sh          # 确保软链接存在
#   bash scripts/ios-build-dir.sh --check  # 只检查不修改
#
# 注意：flutter clean 会把 build 目录整个删掉（含软链接本身，链接目标不受影响），
#   所以 clean 之后要再跑一次本脚本。
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_DIR="$ROOT/apps/demo"

# 编译产物放这里。默认在 ~/develop 下（Flutter SDK 也在那儿），不在 iCloud 里。
BUILD_TARGET="${IOS_BUILD_DIR:-$HOME/develop/flutter-build/demo}"
LINK="$APP_DIR/build"

check_only=0
if [ "${1:-}" = "--check" ]; then
  check_only=1
fi

if [ -L "$LINK" ]; then
  current="$(readlink "$LINK")"
  if [ "$current" = "$BUILD_TARGET" ]; then
    echo "OK  $LINK -> $current"
    exit 0
  fi
  echo "软链接指向别处：$LINK -> $current"
  echo "期望：$BUILD_TARGET"
  if [ "$check_only" = "1" ]; then
    exit 1
  fi
  ln -sfn "$BUILD_TARGET" "$LINK"
  echo "已改为 -> $BUILD_TARGET"
  exit 0
fi

if [ -d "$LINK" ]; then
  echo "build 是普通目录（说明 flutter clean 之后又建了新目录）。"
  echo "先把这个目录挪走，避免 1.7GB 编译产物继续被 iCloud 同步。"
  if [ "$check_only" = "1" ]; then
    exit 1
  fi
  mkdir -p "$BUILD_TARGET"
  rsync -a "$LINK"/ "$BUILD_TARGET"/ 2>/dev/null || true
  rm -rf "$LINK"
fi

mkdir -p "$BUILD_TARGET"
ln -sfn "$BUILD_TARGET" "$LINK"
echo "OK  $LINK -> $BUILD_TARGET"
