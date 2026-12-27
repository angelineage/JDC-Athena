#!/usr/bin/env bash
# Regression Test: Verify PLUS integration of Bandix (replaces nlbwmon), iStore, and OAF 7.x
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "=== Running PLUS enhancements (Bandix / iStore / OAF) configuration regression test ==="

# 1. nlbwmon 已从通用配置移除，且默认脚本已删除（避免与 Bandix 双份统计）
echo "--- Test 1: Verify nlbwmon removed from GENERAL config and uci-defaults ---"
if grep -qE '^CONFIG_PACKAGE_(luci-app-nlbwmon|nlbwmon|luci-i18n-nlbwmon-zh-cn)=y' "$REPO_ROOT/Config/GENERAL_AX6600.txt"; then
    echo "FAIL: nlbwmon still enabled in Config/GENERAL_AX6600.txt!" >&2
    exit 1
fi
if [ -e "$REPO_ROOT/Files/etc/uci-defaults/99-nlbwmon" ]; then
    echo "FAIL: Files/etc/uci-defaults/99-nlbwmon still exists!" >&2
    exit 1
fi
if grep -qE '^CONFIG_PACKAGE_(luci-app-nlbwmon|nlbwmon)=y' "$REPO_ROOT/Config/GENERAL_AX6600_PLUS.txt"; then
    echo "FAIL: nlbwmon still enabled in Config/GENERAL_AX6600_PLUS.txt!" >&2
    exit 1
fi
echo "PASS: nlbwmon fully removed."

# 2. PLUS 配置启用了三项新增模块及其依赖
echo "--- Test 2: Verify PLUS config enables Bandix, iStore and OAF ---"
for sym in \
    CONFIG_PACKAGE_bandix \
    CONFIG_PACKAGE_luci-app-bandix \
    CONFIG_PACKAGE_luci-i18n-bandix-zh-cn \
    CONFIG_PACKAGE_zoneinfo-all \
    CONFIG_PACKAGE_conntrack \
    CONFIG_PACKAGE_iw \
    CONFIG_PACKAGE_xz-utils \
    CONFIG_PACKAGE_luci-app-store \
    CONFIG_PACKAGE_taskd \
    CONFIG_PACKAGE_luci-lib-taskd \
    CONFIG_PACKAGE_luci-lib-xterm \
    CONFIG_PACKAGE_luci-app-oaf; do
    if ! grep -q "^${sym}=y" "$REPO_ROOT/Config/GENERAL_AX6600_PLUS.txt"; then
        echo "FAIL: ${sym}=y not found in Config/GENERAL_AX6600_PLUS.txt!" >&2
        exit 1
    fi
done
# 纯净版（GENERAL）不得混入这些 PLUS 专属包
for sym in luci-app-bandix luci-app-store luci-app-oaf; do
    if grep -qE "^CONFIG_PACKAGE_${sym}=y" "$REPO_ROOT/Config/GENERAL_AX6600.txt"; then
        echo "FAIL: ${sym} leaked into Config/GENERAL_AX6600.txt (PURE must stay clean)!" >&2
        exit 1
    fi
done
echo "PASS: PLUS config enables Bandix, iStore and OAF; PURE stays clean."

# 3. Packages.sh 中三项源码拉取行均为生效（非注释）状态
echo "--- Test 3: Verify Packages.sh active clone lines ---"
for pattern in \
    '^[[:space:]]*UPDATE_PACKAGE "open-app-filter" "destan19/OpenAppFilter" "master" "" "[^"]*luci-app-oaf[^"]*"' \
    '^[[:space:]]*UPDATE_PACKAGE "openwrt-bandix" "timsaya/openwrt-bandix" "main"' \
    '^[[:space:]]*UPDATE_PACKAGE "luci-app-bandix" "timsaya/luci-app-bandix" "main"'; do
    if ! grep -Eq "$pattern" "$REPO_ROOT/Scripts/Packages.sh"; then
        echo "FAIL: Active Packages.sh line not found: $pattern" >&2
        exit 1
    fi
done
echo "PASS: Packages.sh contains active OAF and Bandix clone lines."

# 4. Bandix 默认脚本存在且内容正确
echo "--- Test 4: Verify Files/etc/uci-defaults/96-bandix ---"
BANDIX_DEF="$REPO_ROOT/Files/etc/uci-defaults/96-bandix"
if [ ! -f "$BANDIX_DEF" ]; then
    echo "FAIL: $BANDIX_DEF not found!" >&2
    exit 1
fi
grep -q "bandix.general.iface'='br-lan'" "$BANDIX_DEF" || { echo "FAIL: 96-bandix missing iface br-lan" >&2; exit 1; }
grep -q "bandix.traffic.enabled'='1'" "$BANDIX_DEF" || { echo "FAIL: 96-bandix missing traffic.enabled=1" >&2; exit 1; }
echo "PASS: 96-bandix default script present and correct."

# 5. 工作流包含 istore feed、描述文案与 PLUS 断言
echo "--- Test 5: Verify WRT-CORE.yml feed, description and assertions ---"
WORKFLOW_FILE="$REPO_ROOT/.github/workflows/WRT-CORE.yml"
if ! grep -q 'src-git istore https://github.com/linkease/istore;main' "$WORKFLOW_FILE"; then
    echo "FAIL: istore feed not found in WRT-CORE.yml!" >&2
    exit 1
fi
for kw in 'Bandix' 'iStore' 'OpenAppFilter'; do
    if ! grep -q "WRT_PROFILE_DESC=.*${kw}" "$WORKFLOW_FILE"; then
        echo "FAIL: WRT_PROFILE_DESC missing keyword: ${kw}" >&2
        exit 1
    fi
done
if ! grep -q "for PKG in .*luci-app-store.*luci-app-bandix.*luci-app-oaf" "$WORKFLOW_FILE"; then
    echo "FAIL: PLUS assertion plugin list missing one of luci-app-store/luci-app-bandix/luci-app-oaf!" >&2
    exit 1
fi
if grep -q 'OpenAppFilter（OAF）已于 2026-12-11 移除' "$WORKFLOW_FILE"; then
    echo "FAIL: stale OAF-removed description still present in WRT-CORE.yml!" >&2
    exit 1
fi
echo "PASS: WRT-CORE.yml correctly wired for iStore feed, description and assertions."

# 6. 硬件卸载保持开启：配置中不得出现强制关闭防火墙 offload 的默认值
echo "--- Test 6: Verify hardware offload not disabled in default rootfs ---"
if [ -e "$REPO_ROOT/Files/etc/config/firewall" ] && grep -qE "flow_offloading[a-z_]*[[:space:]]*'?0'?" "$REPO_ROOT/Files/etc/config/firewall"; then
    echo "FAIL: Files/etc/config/firewall disables flow offloading by default!" >&2
    exit 1
fi

echo "=== ALL PLUS enhancements regression tests PASSED ==="
