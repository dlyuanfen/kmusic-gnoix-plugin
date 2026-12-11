#!/bin/sh
# 校验一个 .gnoixplugin：manifest 与 Info.plist 一致、framework 是 arm64 真机库、
# 入口符号存在。macOS 上用 plutil / lipo / nm；Linux 上只做 zip + JSON 结构检查。
#
# 注意（A0 核对结果，见 work/A0-skeleton/VERIFICATION.md §5）：
# Antunes 1.1.0 的 staging 版 validate-plugin.sh 里没有任何 Qishui 资源
# 计数要求（既不数 PNG 也不数 JS，只验 manifest / Info.plist / 二进制）。
# KMUSIC_PREP §2d 与 110_BUILD.md 里“零 PNG 会 hard-fail”的说法，
# 在 1.1.0 staging 的脚本里没有对应代码——可能是更早版本的脚本行为。
# 本脚本与 1.1.0 staging 保持一致：不做资源计数。Qishui 资源是否进包，
# 由 CI 打包后人工核对（48 PNG + 2 JS），见 README §构建后核对。
set -eu
PLUGIN="${1:-build/Kmusic.gnoixplugin}"
[ -f "$PLUGIN" ] || { echo "not found: $PLUGIN" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT INT TERM
unzip -q "$PLUGIN" -d "$TMP"

# 1. manifest.json
python3 - "$TMP/manifest.json" <<'PY'
import json, sys
m = json.load(open(sys.argv[1]))
need = {"id": "kmusic", "name": "Kmusic", "apiVersion": 1,
        "entryClass": "KmusicPluginEntry",
        "binaryPath": "KmusicPlugin.framework/KmusicPlugin"}
for k, v in need.items():
    assert m.get(k) == v, f"manifest {k}: expected {v!r}, got {m.get(k)!r}"
assert m.get("version"), "manifest version missing"
assert m.get("updateURL", "").startswith("https://"), "manifest updateURL missing or not https"
print("manifest.json OK:", m["id"], m["version"])
PY

# 2. Info.plist 与 manifest 一致（macOS 才有 plutil；Linux 跳过此步）
if command -v plutil >/dev/null 2>&1; then
  PLIST="$TMP/KmusicPlugin.framework/Info.plist"
  [ -f "$PLIST" ] || { echo "Info.plist missing" >&2; exit 1; }
  for key in GnoixPluginID GnoixPluginName GnoixPluginEntryClass; do
    echo "  $key = $(plutil -extract "$key" raw "$PLIST")"
  done
  [ "$(plutil -extract GnoixPluginAPIVersion raw "$PLIST")" = "1" ] || { echo "apiVersion mismatch" >&2; exit 1; }
  [ "$(plutil -extract GnoixPluginID raw "$PLIST")" = "kmusic" ] || { echo "plugin id mismatch" >&2; exit 1; }
  echo "Info.plist OK"
else
  echo "plutil not found (not macOS) — skipped Info.plist check"
fi

# 3. 二进制是 arm64 Mach-O 且含入口符号（macOS 才有 lipo/nm；Linux 跳过）
BIN="$TMP/KmusicPlugin.framework/KmusicPlugin"
[ -f "$BIN" ] || { echo "binary missing: $BIN" >&2; exit 1; }
if command -v lipo >/dev/null 2>&1; then
  lipo -info "$BIN" | grep -q "arm64" || { echo "binary is not arm64" >&2; exit 1; }
  echo "binary arch OK: $(lipo -info "$BIN")"
fi
if command -v nm >/dev/null 2>&1; then
  nm -gU "$BIN" 2>/dev/null | grep -q "KmusicPluginEntry" || \
    strings "$BIN" | grep -q "KmusicPluginEntry" || \
    { echo "entry symbol KmusicPluginEntry not found" >&2; exit 1; }
  echo "entry symbol OK"
fi

echo "OK: $PLUGIN"
