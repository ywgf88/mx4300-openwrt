# mx4300-openwrt — OpenWrt GitHub Actions 编译（Linksys HomeWRK）

基于**官方 OpenWrt v25.12.7 源码**，在 GitHub Actions 上自动编译 Linksys HomeWRK 固件。
仓库早期曾用名 `mx4300-qsdk`（QSDK 移植脚手架遗留），现更名为 `mx4300-openwrt`，路线为官方 OpenWrt 源码编译。

## 目标设备

| 项目 | 内容 |
| --- | --- |
| 设备 | Linksys HomeWRK（`linksys_homewrk`） |
| SoC | Qualcomm IPQ8174 |
| 目标平台 | `qualcommax/ipq807x` |
| NAND | 1024 MB，镜像分区 475 MB |
| 无线 | 上游 `ipq-wifi-linksys_homewrk`（设备定义内置，无需手动选） |

> **混刷警示**：HomeWRK 与同芯片的 `linksys_mx4300` 分区表 / 镜像布局不同，二者固件**不可互刷**。本仓库产物只对应 HomeWRK。

## 产物说明

编译完成后在 `bin/targets/qualcommax/ipq807x/` 下得到三类文件：

| 文件 | 用途 |
| --- | --- |
| `openwrt-25.12.7-qualcommax-ipq807x-linksys_homewrk-squashfs-sysupgrade.bin` | 系统内升级（LuCI「刷写固件」/ `sysupgrade`），保留配置 |
| `openwrt-25.12.7-qualcommax-ipq807x-linksys_homewrk-squashfs-factory.ubi` | 首次刷入或救砖用的原厂布局 factory 镜像 |
| `openwrt-25.12.7-qualcommax-ipq807x-linksys_homewrk-initramfs-uImage.itb` | 内存启动镜像，调试 / 临时运行，不落地写 NAND |

## 内置功能

- **IPv4 单栈**：不生成 IPv6 地址段与 wan6，剔除 odhcp6c / IPv6 helper 等组件
- **主题**：Vantage（替换默认 bootstrap），简体中文语言包
- **PassWall2**：sing-box 单内核 + nftables 透明代理；不编 xray-core，不引入 Haproxy / SSR / V2ray-Plugin 等冗余组件
- **802.11s mesh**：`wpad-mesh-mbedtls` 替换默认 `wpad-basic`，含 hostapd + wpa_supplicant + SAE/WPA3 支持，可做纯无线回传
- **USB3.0**：Qualcomm dwc3-qcom 控制器驱动 + USB 大容量存储、UAS（UASP）支持，插 U 盘 / 移动硬盘可用
- **家庭场景插件**：SQM 限速排队、DDNS、WOL 网络唤醒、nlbwmon 流量统计、UPnP、WireGuard、ttyd 网页终端、dawn 无线漫游、wifischedule 定时开关、ZeroTier
- **网络加速**：BBR 拥塞控制（安装后自动写 `/etc/sysctl.d/12-tcp-bbr.conf` 并默认启用）
- **默认网络**：LAN `192.168.9.1`，时区 `CST-8`（可在 `.config` / `diy-part2.sh` 改）

## 目录结构

```
mx4300-openwrt
├── .github/workflows/openwrt-builder.yml   # 编译 / 发布工作流
├── .config                                 # 设备与插件选型（defconfig 前的种子配置）
├── diy-part1.sh                            # feeds 引入：PassWall2 源 + Vantage 主题（feeds 更新前）
├── diy-part2.sh                            # 默认值修改 + PassWall2 符号校验（feeds 安装后）
├── files/etc/uci-defaults/99-custom        # 首启默认配置（时区 / LAN IP / IPv6 单栈 / 主题）
└── README.md
```

## 如何触发编译

1. 仓库首页 → **Actions** 标签 → 选择 **OpenWrt Builder**；
2. 点 **Run workflow** → 选 `main` 分支 → **Run workflow**；
3. 构建约数十分钟，成功后固件上传到该工作流的 Artifact，并按版本号生成 Release（默认保留最近 3 个）。

## 源码基线

- 源码：<https://github.com/openwrt/openwrt>
- 分支 / Tag：`v25.12.7`
- 官方产物对照：<https://downloads.openwrt.org/releases/25.12.7/targets/qualcommax/ipq807x/>

## 定制说明

- 增删插件：改 `.config` 中对应 `CONFIG_PACKAGE_*`；包名写错时 `make defconfig` 会静默丢弃符号，工作流在校验阶段硬拦截。
- 默认 IP / 时区：`diy-part2.sh` 改源码生成默认值，`files/etc/uci-defaults/99-custom` 在首启时再兜底一次；两处保持一致即可。
- 本仓库不内置任何高通 QSDK 源码、二进制、密钥或设备校准数据；编译产物遵循 OpenWrt 及各 feed 的相应许可。
