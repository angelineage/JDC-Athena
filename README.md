# Athena 定制固件 · GitHub Actions 云编译

> 基于 `qualcommax/ipq60xx`、Linux 6.18 LTS，启用 Qualcomm PPE 硬件卸载与 NSS Wi-Fi 加速，集成 SONiC FullCone NAT1。本仓库只负责**构建配置与自动化**，源码来自上游 ImmortalWrt 分支。

[![Stars](https://img.shields.io/github/stars/angelineage/JDC-AX6600?style=flat&logo=github&label=Stars)](https://github.com/angelineage/JDC-AX6600/stargazers)
[![Build](https://img.shields.io/github/actions/workflow/status/angelineage/JDC-AX6600/QCA-ALL.yml?branch=main&label=Build)](https://github.com/angelineage/JDC-AX6600/actions/workflows/QCA-ALL.yml)
[![Release](https://img.shields.io/github/v/release/angelineage/JDC-AX6600?label=Latest)](https://github.com/angelineage/JDC-AX6600/releases)
[![License](https://img.shields.io/badge/build_config-MIT-blue.svg)](#免责声明)

---

## 项目现状速览

| 项 | 当前值 |
|---|---|
| 目标设备 | Athena，`qualcommax/ipq60xx` / `jdcloud_re-cs-02` |
| 内核 | Linux 6.18 LTS（随上游 `owrt` 分支更新，非固定小版本） |
| 构建源码 | [ones20250/immortalwrt_ipq](https://github.com/ones20250/immortalwrt_ipq) 的 `owrt` 分支 |
| 触发方式 | **仅手动**：Actions → `QCA-ALL` → Run workflow；无定时、无 push/workflow_run 自动触发 |
| 产物命名 | `angelineage-athena-<编译日期>-<编译时间>` 统一前缀 |
| 默认管理地址 | `192.168.10.1`，主机名 `OWRT`，SSID `OWRT` |
| 加速架构 | PPE（Linux Flowtable 硬件卸载）+ NSS Wi-Fi 驱动 + firewall4 SONiC FullCone NAT1 |


## 快速开始

### 下载

**[👉 前往 Releases 下载最新 PLUS 固件](https://github.com/angelineage/JDC-AX6600/releases)**

每个 Release 只含一个版本的产物；列表最上方即最新构建。刷机救砖所需的 U-Boot、分区表与图文流程见 [刷机救砖教程](Docs/刷机救砖教程.md)。

---

## 固件命名与附件说明

自 2026-11-09 起，所有产物统一由一个精简的 `WRT_TAG` 生成：

```
WRT_TAG = angelineage-athena-<编译日期>-<编译时间>
```

- `angelineage-athena`：仓库标识 + 板型标识
- `编译日期-编译时间`：`WRT_DATE`，格式 `YY.MM.DD-HH.MM.SS`（`TZ=UTC-8`，即北京时间），取**编译开始**时间，用于对应上游源码提交
- 本仓库只发布 `PLUS` 单版本、只用一份 `IPQ60XX-WIFI-YES` 平台配置，这两个固定值不再重复写进文件名；Release 正文中仍会标明版本与配置

示例（假设 2026-11-08 10:30:00 开始编译）：

```
angelineage-athena-26.11.08-10.30.00
```

| 文件 | 命名形式 | 说明 |
|---|---|---|
| Release tag / 标题 | `angelineage-athena-26.11.08-10.30.00` | 与产物前缀完全一致，便于按时间排序回溯 |
| 固件本体 | `<WRT_TAG>-ipq60xx-jdcloud_re-cs-02-squashfs-<factory\|sysupgrade>.bin` | `factory` 从原厂固件首次刷入；`sysupgrade` 在 OpenWrt/ImmortalWrt 内升级 |
| 配置快照 | `Config-<WRT_TAG>.txt` | 本次编译完整 `.config`，便于复现或二次定制 |
| 插件来源 | `Packages-<WRT_TAG>.txt` | 构建时克隆的插件源码仓库、分支与 commit（仅源码记录，不代表集成清单） |
| manifest | `<WRT_TAG>-...manifest` | 编译产出的包清单 |
| 校验文件 | `sha256sums.txt` | 刷机前请务必校验，方法见[刷机前必读](#刷机前必读) |

> 固件本体在统一前缀后仍保留平台/设备/镜像类型后缀——`factory` 与 `sysupgrade` 必须可区分，否则容易刷错。

---

## 构建机制

### 工作流

| 工作流 | 触发 | 作用 |
|---|---|---|
| `QCA-ALL.yml` | 仅 `workflow_dispatch` | **唯一发布入口**。matrix 固定单组合，调用 `WRT-CORE.yml` |
| `WRT-CORE.yml` | `workflow_call` | 编译核心：拉源码、打补丁、注入自定义文件、生成配置、编译、打包、发 Release |
| `WRT-TEST.yml` | 仅 `workflow_dispatch` | 配置验证，可选 `TEST=true` 只生成最终 `.config` 不出固件 |
| `Auto-Clean.yml` | 仅 `workflow_dispatch` | 手动清理旧 Release / workflow run（定时已关闭） |
| `Cache-Clean.yml` | 仅 `workflow_dispatch` | 手动清理 Actions 缓存 |

### PLUS 增强插件（流量统计 / 应用商店 / 上网管控）

PLUS 版在通用插件之外固定集成以下三项，均由 CI 自动拉取源码并编译，无需手工装包：

| 插件 | 来源 | 说明 |
|---|---|---|
| Bandix 流量监控 | `timsaya/openwrt-bandix` + `timsaya/luci-app-bandix` | 取代 nlbwmon：按设备实时/天/周/月流量、TCP/UDP 连接数、DNS 查询统计与按设备配额。后端为上游预编译 Rust eBPF 二进制（aarch64），首次启动自动启用 `br-lan` 统计 |
| iStore 应用商店 | `linkease/istore`（feed） | `luci-app-store 0.2.1` 起原生支持 apk。运行时从 `istore.istoreos.com` 拉包，纯用户态 / LuCI 插件可用；带内核模块的插件可能与本机 6.18 自编译内核 ABI 不匹配 |
| OpenAppFilter（OAF）7.x | `destan19/OpenAppFilter`（master） | DPI 应用识别 / 上网管控，`luci-app-oaf` + `appfilter` + 内核模块 `oaf` 随 6.18 内核源码编译。默认待命（`appfilter.global.enable=0`），在「服务 → 应用过滤」手动开启 |

> **与硬件卸载的关系**：本固件以 PPE 硬件流量卸载与 SONiC FullCone NAT1 优先，`flow_offloading*` 默认保持开启。Bandix 与 OAF 均依赖软件转发路径计数/识别，开启硬件卸载时统计可能少算、OAF 拦截可能遗漏已卸载连接；需要精确统计或拦截时，请手动关闭 `firewall.@defaults[0].flow_offloading` 与 `flow_offloading_hw`（OAF 亦可在其高级设置中打开 `disable_hnat`，由上游 `hnat.sh` 处理）。

### 自定义编译

修改 `Config/*.txt` 后，到 Actions 手动 Run `QCA-ALL`；`PACKAGE` 输入可临时追加插件（多个用 `\n` 分隔），`TEST=true` 时只输出配置不编译。

---

## 项目结构

| 路径 | 用途 |
|---|---|
| `.github/workflows/` | 5 个工作流，发布入口 `QCA-ALL.yml`、核心 `WRT-CORE.yml` |
| `.github/scripts/` | 构建辅助：QCA8081 补丁、宿主工具穿透、Rust 预编译、构建报告 |
| `Config/` | `.config` 片段：`GENERAL_AX6600*.txt`（通用 / PLUS 增量）、`IPQ60XX-WIFI-YES.txt`（平台设备） |
| `Files/` | 编译期注入 rootfs 的默认文件：`etc/config/fstab`、`etc/uci-defaults/`（日志降噪、usteer、Bandix 默认启用）、`devrate` 等 |
| `Patches/` | QCA8081 时钟修复补丁与说明 |
| `Scripts/` | 插件拉取、自定义设置、Docker 备份恢复助手 |
| `Docs/` | 保留配置升级与 Docker 备份指南、刷机救砖教程 |
| `tests/` | 配置断言、补丁白名单、升级一致性等回归测试 |

---

## 已知启动日志与处理

刷机后 `logread` 可能看到以下两类启动信息，均为无害，无需处理固件功能：

### 1. `block: unable to load configuration (fstab: Entry not found)` — 已在构建期消除

preinit 阶段 overlay 尚未挂载，`fstools/block` 会在 ROM 中查找 `/etc/config/fstab`；若 ROM 里没有这个文件，就报 `Entry not found` 与 `no usable configuration`，随后 `extroot: not configured`（正常）。它不影响 extroot、挂载或系统启动。

本仓库已通过 `Files/etc/config/fstab` 在编译期注入一份只含 `config global` 的默认配置来消除该告警。**不写死任何分区 UUID**（每台设备不同）；需要挂载数据分区时用 `block detect > /etc/config/fstab` 生成，或保留配置升级沿用已有配置。

### 2. `procd: Could not find firmware .../firmware-2.bin` — 保留，属预期

`ath11k` 驱动会先探测可选的合并固件镜像 `firmware-2.bin`（上游 Linux 为 MHI 设备引入的机制），不存在时自动回退到 `amss.bin` / `m3.bin` / `board-2.bin`。procd 记录的是"可选文件未找到"，**不是固件加载失败**。

判断依据：

- `dmesg` 中 ath11k 正常打印 `fw_version / fw_build_id`，`phy0-ap0`、`phy1-ap0` 均 UP，客户端可正常关联并跑满协商速率；
- 上游 linux-firmware 的 `IPQ6018/hw1.0`、`QCN9074/hw1.0` 目录本就不提供 `firmware-2.bin`，缺失是设计预期而非打包遗漏。

> ⚠️ **不要手工创建空的或随便下载的 `firmware-2.bin`**：驱动会真的加载它，格式/版本不匹配可能导致无线完全起不来。这条日志只能接受或在日志侧过滤，不能靠"补文件"解决。

若希望主日志干净，可在设备侧部署一个只做展示层过滤的采集脚本（全量原始日志仍保留）。参考做法：

```sh
# 仅过滤展示，不修改系统日志、不丢原始记录
logread -f | while IFS= read -r line; do
  case "$line" in
    *BEACON-*) continue ;;
    *'Could not find firmware'*'firmware-2.bin'*) continue ;;
  esac
  printf '%s\n' "$line" >> /overlay/ax6600-diag/logs/system.log
done
```

---

## 刷机指南

> [!IMPORTANT]
> - **分区红线**：PLUS 包约 100MB，升级前必须确认目标 `rootfs` 分区已扩容（>200MB）。原厂 60MB 分区**绝对不能**刷入 PLUS；不要用整机 eMMC 容量误判。
> - **Docker 数据保护**：`sysupgrade` 默认重置内部 overlay，**保留配置 ≠ 保留整个 overlay**。若 Docker 数据在内部 overlay，升级前必须完整导出；在独立分区的，升级后先核验挂载再启动 Docker。
> - **平滑升级**：可保留网络/Wi-Fi/DHCP/防火墙配置，升级后只精准清理旧版 NSS / ECM 遗留节（如 `firewall.qcanssecm`），不要误删当前 `nss-wifi` 配置。
> - 配置杂乱或重度魔改过，建议备份后 `sysupgrade -n` 不保留配置升级，再按需导入。

### 刷机前必读

1. **备份**：SSH 登录设备，备份 U-Boot 与分区表
   ```bash
   dd if=/dev/mtd0 of=/tmp/uboot.bin
   dd if=/dev/mtd1 of=/tmp/partition_table.bin
   ```
2. **校验完整性**：把 `sha256sums.txt` 与固件放同一目录
   ```bash
   sha256sum -c sha256sums.txt --ignore-missing   # Linux / macOS
   ```
   ```powershell
   certutil -hashfile 固件文件名.bin SHA256      # Windows，与 .txt 中对应行比对
   ```
3. **准备恢复手段**：TTL 串口、原厂固件备份、不死 U-Boot。

### 刷机步骤

1. 旧固件后台启用 SSH；2. 备份分区（SSH 或 TTL）；3. 刷入不死 U-Boot 与双分区 GPT 表；4. 创建 storage 分区；5. 从 Releases 下载固件（首刷 `factory`、升级 `sysupgrade`），经 U-Boot Web 界面刷入。

完整图文流程见 [刷机救砖教程](Docs/刷机救砖教程.md)；升级与 Docker 数据细节见 [保留配置升级与 Docker 备份恢复指南](Docs/AX6600保留配置升级与Docker备份恢复指南.md)。

### U-Boot 仓库

| 平台 | 仓库 | 说明 |
|---|---|---|
| eMMC | [chenxin527/uboot-ipq60xx-emmc-build](https://github.com/chenxin527/uboot-ipq60xx-emmc-build) | eMMC 设备专用 |
| NOR Flash | [chenxin527/uboot-ipq60xx-nor-build](https://github.com/chenxin527/uboot-ipq60xx-nor-build) | NOR 设备专用 |

> U-Boot 必须与硬件存储类型匹配，选错会导致无法启动。

| 风险 | 症状 | 预防 |
|---|---|---|
| U-Boot 错误 | 无法启动 | 使用不死 U-Boot，备份原件 |
| 分区错误 | 系统无法识别 | 使用正确 GPT 分区表 |
| 刷机中断电 | 变砖 | 稳定电源 / UPS |
| 固件损坏 | 开机无响应 | 先校验 SHA256 |

---

## PPE + NSS Wi-Fi 加速架构

PPE 与 NSS 同时启用、各管一段，启用 PPE 不等于移除全部 NSS 组件。

| 路径 | 组件 | 作用 |
|---|---|---|
| PPE 硬件卸载 | `qca_ppe`、Linux Flowtable | 加速受支持的有线转发、路由 / NAT |
| NSS Wi-Fi 加速 | `nss-wifi-drv`、ath11k、NSS 固件 | 加速受支持的 Wi-Fi 数据路径 |

不再使用旧版 `kmod-qca-nss-*` / ECM 组件，但**仍依赖闭源 NSS Wi-Fi 固件**，不能描述为"完全移除闭源微码"。实际卸载范围取决于上游版本、无线设备、协议与网络配置，不能由开关已启用推断所有流量均已卸载。

### 检查运行状态

```sh
uci show firewall | grep flow_offloading
cat /sys/kernel/debug/3a000000.ppe/active_flows
cat /sys/kernel/debug/3a000000.ppe/offload

uci show nss-wifi
cat /sys/module/ath11k/parameters/nss_offload
cat /sys/kernel/debug/39000000.nss/boot
cat /sys/kernel/debug/39000000.nss/flows
```

`nss_offload=Y` 且 NSS `boot=1` 表示加速已启用且核心已启动；还需结合已安装流与持续增长的收发计数判断实际转发。PPE 的 `ingress_not_switch_port` 等拒绝计数只说明该次请求不满足卸载条件，**不等同于丢包**，也不能单独用来判断 NSS 加速失败。

---

## 免责声明

刷机有风险，操作需谨慎。本项目固件仅供学习与研究使用，请确认设备型号匹配并提前备份数据。因刷机造成的设备损坏或数据丢失，作者不承担任何责任。
