#!/bin/bash
#
# Linksys HomeWRK (qualcommax/ipq807x) · NSS 分支 diy-part1.sh
# 作用：在更新 feeds 之前，引入 NSS 卸载包、PassWall2 依赖与 Vantage 主题
# 执行目录：OpenWrt 源码根目录（openwrt-ppe-nss @ ppe-nss）
#
set -e

# 1. NSS 硬件卸载包（nss-packages @ ppe-nss 只提供 nss-firmware；内核驱动 kmod-nss-wifi-drv 在 fork 树内）
echo 'src-git nss https://github.com/JuliusBairaktaris/nss-packages.git;ppe-nss' >>feeds.conf.default

# 2. PassWall2：sing-box + xray-core 双内核，两透明代理与各插件
#    官方 OpenWrt 的 packages feed 里没有 sing-box / chinadns-ng 等依赖，也不带 passwall2 面板，
#    因此追加两个第三方源（PassWall 项目已迁移到 Openwrt-Passwall 组织，xiaorouji/* 旧地址已 404）
echo 'src-git passwall_packages https://github.com/Openwrt-Passwall/openwrt-passwall-packages.git;main' >>feeds.conf.default
echo 'src-git passwall2 https://github.com/Openwrt-Passwall/openwrt-passwall2.git;main' >>feeds.conf.default

# 3. 引入 Vantage 主题（LuCI 官方源没有这个主题，单独拉源码）
rm -rf /tmp/vantage-src
git clone --depth 1 https://github.com/anothaDev/luci-theme-vantage.git /tmp/vantage-src
rm -rf package/luci-theme-vantage package/luci-app-vantage
cp -rf /tmp/vantage-src/luci-theme-vantage package/
cp -rf /tmp/vantage-src/luci-app-vantage package/

# 4. 分流监控面板（独立 luci-app 仓库，随固件源码树引入；后续升级直接改该仓库，不再平铺 files）
rm -rf package/luci-app-monitor_passwall2
git clone --depth 1 https://github.com/ywgf88/luci-app-monitor_passwall2.git package/luci-app-monitor_passwall2

# 5. 打印 feeds 列表，方便日志核对
cat feeds.conf.default
