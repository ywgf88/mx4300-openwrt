#!/bin/bash
#
# Linksys HomeWRK (qualcommax/ipq807x) · NSS 分支 diy-part2.sh
# 作用：feeds 安装完成后修改源码默认值（主题、时区、默认 LAN、IPv4 单栈），并做 PassWall2 / NSS 符号校验
# 执行目录：OpenWrt 源码根目录（openwrt-ppe-nss @ ppe-nss）
#
set -e

# 1. 默认主题改为 Vantage（LuCI 集合包默认依赖 bootstrap，替换成 vantage）
find feeds/luci/collections -name Makefile -exec sed -i 's/luci-theme-bootstrap/luci-theme-vantage/g' {} \;

# 2. 时区改为中国标准时间（默认 GMT0，不装 zonename 会显示 UTC）
sed -i "s/timezone='GMT0'/timezone='CST-8'/" package/base-files/files/bin/config_generate

# 3. 默认局域网地址改 192.168.9.1（config_generate 里 lan 的默认 ip 是 192.168.1.1）
sed -i 's/192.168.1.1/192.168.9.1/g' package/base-files/files/bin/config_generate

# 4. IPv4 单栈：让首次生成配置时完全不创建 IPv6 地址段与 wan6
#    （config_generate 里所有 IPv6 初始化都用 /proc/sys/net/ipv6 做判断，屏蔽掉即可）
sed -i 's|\[ -e /proc/sys/net/ipv6 \]|[ -e /proc/sys/net/ipv6-disabled ]|g' package/base-files/files/bin/config_generate

# 4.5 首启 uci-defaults 脚本赋予可执行位（files/ 已由工作流移入 openwrt/files）
chmod +x files/etc/uci-defaults/99-custom

# 5. PassWall2：关键符号校验（全量：sing-box + xray-core 双内核，nftables 透明代理与插件编入）
#    确认面板与 sing-box 内核真的进了 .config —— 包名写错时 make defconfig 会静默丢弃符号。
for opt in CONFIG_PACKAGE_luci-app-passwall2 CONFIG_PACKAGE_sing-box; do
  grep -q "^${opt}=y" .config || { echo "ERROR: ${opt} 未进入 .config，检查 passwall2 / passwall_packages feed" >&2; exit 1; }
done
echo "passwall2: 选包校验通过（luci-app-passwall2 + sing-box，xray-core 由 Basic_Core_All 编入）"

# 6. NSS 硬件卸载：核心包 + 固件线硬校验
#    nss-firmware / kmod-nss-wifi-drv 是 ppe-nss 线 NSS 数据路径必需；缺失说明 fork/feed 未生效或包名漂移。
#    NSS_FIRMWARE_VERSION_11_4 决定无版本号软链指向 11.4（mesh 线）；被 defconfig 丢弃会回落 12.5。
for opt in CONFIG_PACKAGE_nss-firmware CONFIG_PACKAGE_kmod-nss-wifi-drv CONFIG_NSS_FIRMWARE_VERSION_11_4; do
  grep -q "^${opt}=y" .config || { echo "ERROR: ${opt} 未进入 .config，检查 fork 树 nss-wifi-drv 与 nss feed（nss-packages @ ppe-nss）" >&2; exit 1; }
done
echo "nss: 核心卸载包校验通过（nss-firmware + kmod-nss-wifi-drv + 固件线 11.4）"

# 7. 基准跑分工具：coremark + openssl-util（files/usr/bin/bench.sh 依赖）
for opt in CONFIG_PACKAGE_coremark CONFIG_PACKAGE_openssl-util; do
  grep -q "^${opt}=y" .config || { echo "ERROR: ${opt} 未进入 .config，检查 packages feed 中 coremark / openssl 包" >&2; exit 1; }
done
chmod +x files/usr/bin/bench.sh
echo "bench: 跑分工具校验通过（coremark + openssl-util，bench.sh 可执行）"

# 8. PPE/NSS 硬件加速监控页：纯 files 覆盖（无独立 opkg 包、无新增 .config 符号）
#    telemetry 采集器被 rpcd ucode 后端 popen 直接调用，需可执行位；其余为后端/菜单/ACL/前端。
chmod +x files/usr/libexec/ppe-nss-telemetry
for f in files/usr/libexec/ppe-nss-telemetry \
         files/usr/share/rpcd/ucode/luci.ppe-nss-monitor \
         files/usr/share/luci/menu.d/luci-app-ppe-nss-monitor.json \
         files/usr/share/rpcd/acl.d/luci-app-ppe-nss-monitor.json \
         files/www/luci-static/resources/view/status/ppe-nss-monitor-native.js; do
  [ -e "$f" ] || { echo "ERROR: PPE/NSS 监控页文件缺失 $f" >&2; exit 1; }
done
echo "monitor: PPE/NSS 监控页 5 文件就位（telemetry 可执行）"

# 9. 分流监控页（Passwall2 / sing-box Clash API）：纯 files 覆盖。
#    后端 ucode 取数、ACL、菜单、前端页面，以及 passwall2 sing-box 模板补丁
#    （模板在 experimental 段注入 clash_api，本地 127.0.0.1:9090，供本页面只读轮询）。
chmod +x files/usr/share/rpcd/ucode/luci.traffic-monitor 2>/dev/null || true
for f in files/usr/share/rpcd/ucode/luci.traffic-monitor \
         files/usr/share/rpcd/acl.d/luci-app-traffic-monitor.json \
         files/usr/share/luci/menu.d/luci-app-traffic-monitor.json \
         files/www/luci-static/resources/view/status/traffic-monitor-native.js \
         files/usr/lib/lua/luci/passwall2/util_sing-box.lua; do
  [ -e "$f" ] || { echo "ERROR: 分流监控页文件缺失 $f" >&2; exit 1; }
done
grep -q 'clash_api' files/usr/lib/lua/luci/passwall2/util_sing-box.lua \
  || { echo "ERROR: sing-box 模板缺少 clash_api 注入" >&2; exit 1; }
echo "traffic-monitor: 分流监控页 5 文件就位（含 clash_api 模板补丁）"

echo "diy-part2 done."
