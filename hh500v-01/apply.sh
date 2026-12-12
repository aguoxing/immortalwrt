#!/bin/sh
# 把 hh500v-01 的 qmodem 改动应用到 feeds/qmodem（幂等）
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
FEED="$ROOT/feeds/qmodem"
PATCH="$ROOT/hh500v-01/0001-qmodem-gm801-ppp.patch"
[ -d "$FEED" ] || { echo "feeds/qmodem missing"; exit 1; }
if grep -q '"gm801"' "$FEED/application/qmodem/files/usr/share/qmodem/modem_support.json" 2>/dev/null; then
	echo "already applied"
	exit 0
fi
git -C "$FEED" apply --whitespace=nowarn "$PATCH"
echo "applied: $PATCH"
