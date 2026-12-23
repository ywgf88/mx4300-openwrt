#!/bin/bash
#
# Linksys HomeWRK (qualcommax/ipq807x) 定制版 diy-part2.sh
# 作用：feeds 安装完成后修改源码默认值（主题、时区、默认 LAN、IPv4 单栈），并做 PassWall2 符号校验
# 执行目录：OpenWrt 源码根目录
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

# 5. PassWall2：关键符号校验
#    PassWall2 走 nftables 透明代理（nft 规则由插件在运行期自己生成），核心只用 sing-box。
#    这里只确认面板与 sing-box 内核真的进了 .config —— 包名写错时 make defconfig 会静默丢弃符号。
for opt in CONFIG_PACKAGE_luci-app-passwall2 CONFIG_PACKAGE_sing-box; do
  grep -q "^${opt}=y" .config || { echo "ERROR: ${opt} 未进入 .config，检查 passwall2 / passwall_packages feed" >&2; exit 1; }
done
if grep -q '^CONFIG_PACKAGE_xray-core=y' .config; then
  echo "ERROR: 已声明只用 sing-box 内核，xray-core 不应被选中（+10 MB）" >&2
  exit 1
fi
echo "passwall2: 选包校验通过（luci-app-passwall2 + sing-box）"

echo "diy-part2 done."
