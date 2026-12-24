# mx4300-openwrt — OpenWrt GitHub Actions 编译（Linksys HomeWRK）· NSS 分支

本分支在 `main` 现有组件基础上，加入 **高通 NSS 硬件卸载**。源码基线不再是官方 OpenWrt v25.12.7，而是上游维护的 fork：<https://github.com/JuliusBairaktaris/openwrt-ppe-nss>（分支 `ppe-nss`）。NSS 卸载包来自 <https://github.com/JuliusBairaktaris/nss-packages>（分支 `ppe-nss`）。

> **两条分支的区别**
> - `main`：官方 OpenWrt v25.12.7 源码，无 NSS 卸载。
> - `nss`：openwrt-ppe-nss @ ppe-nss 源码，叠加 NSS 卸载 / PPE offload；其余组件（PassWall2、mesh、USB3、Vantage、中文、家庭插件）与 main 保持一致。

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
| `*-qualcommax-ipq807x-linksys_homewrk-squashfs-sysupgrade.bin` | 系统内升级（LuCI「刷写固件」/ `sysupgrade`），保留配置 |
| `*-qualcommax-ipq807x-linksys_homewrk-squashfs-factory.ubi` | 首次刷入或救砖用的原厂布局 factory 镜像 |
| `*-qualcommax-ipq807x-linksys_homewrk-initramfs-uImage.itb` | 内存启动镜像，调试 / 临时运行，不落地写 NAND |

## 内置功能

- **NSS 硬件卸载**：`kmod-nss-wifi-drv`（NSS 固件主机驱动，fork 树内）+ `nss-firmware`（两套 12.5 / 11.4 固件均打包，本分支 uci 固化 boot 11.4）；Wi-Fi 数据面跑在 NSS 核心，有线流量走 PPE 卸载
- **PPE offload**：fw4 flowtable / switchdev / tc 配套，编入 `tc-tiny`、`kmod-sched-flower/prio/act-*`、`ethtool-full`、`devlink` 及 PPE QoS 面板
- **PassWall2（全量）**：sing-box + xray-core 双内核，nftables 透明代理；Haproxy / SSR Libev / Simple-Obfs / V2ray-Plugin 等插件编入（Shadowsocks Rust 已排除）
- **802.11s mesh**：`wpad-mesh-mbedtls` 替换默认 `wpad-basic`，含 hostapd + wpa_supplicant + SAE/WPA3 支持，可做纯无线回传
- **IPv4 单栈**：不生成 IPv6 地址段与 wan6，剔除 odhcp6c / IPv6 helper 等组件
- **主题**：Vantage（替换默认 bootstrap），简体中文语言包
- **USB3.0**：Qualcomm dwc3-qcom 控制器驱动 + USB 大容量存储、UAS（UASP）支持，插 U 盘 / 移动硬盘可用
- **家庭场景插件**：SQM 限速排队、DDNS、WOL 网络唤醒、nlbwmon 流量统计、UPnP、WireGuard、ttyd 网页终端、dawn 无线漫游、wifischedule 定时开关、ZeroTier
- **网络加速**：BBR 拥塞控制（安装后自动写 `/etc/sysctl.d/12-tcp-bbr.conf` 并默认启用）
- **基准跑分**：内置 `coremark` + `openssl-util`，刷完执行 `bench.sh` 一条命令输出 CoreMark 单核 / 四核聚合分数与 AES-128/256-GCM、ChaCha20-Poly1305 吞吐（1024 字节列）；跑分期间临时切 performance 满频，结束自动恢复 schedutil
- **分流监控面板**：状态菜单「分流监控」，每 8 秒轮询本机 sing-box Clash API（`127.0.0.1:9090`，由 `util_sing-box.lua` 模板注入、默认启用），区分每条连接直连 / 代理、出口节点、按设备流量与节点延迟；只读不改配置
- **PPE/NSS 监控面板**：状态菜单「PPE/NSS 监控」，展示 NSS/PPE 硬件卸载实时状态与计数，采集器为 `usr/libexec/ppe-nss-telemetry`
- **默认网络**：LAN `192.168.9.1/24`，时区 `CST-8`（可在 `.config` / `diy-part2.sh` / `files/etc/uci-defaults/99-custom` 改）

## NSS 固件与 mesh 的已知限制

- NSS 固件 **12.5 线不再支持 802.11s mesh 接口**；**11.4 是最后一条支持 mesh 的线**。上游镜像两套固件都打包，但**默认 boot 12.5**，必须切到 11.4 才能做 mesh 回传。
- 选线分两层，本分支两层都对齐到 11.4：
  1. **打包符号**（`.config` `CONFIG_NSS_FIRMWARE_VERSION_11_4=y`）：决定无版本号软链 `qca-nss*-retail.bin` 指向哪套 bin；
  2. **运行期 uci**（`nss-wifi.general.firmware`）：nss-wifi-drv 在 probe 时读取，真正决定 boot 哪条线。包默认值是 `12.5`，已由 `files/etc/uci-defaults/99-custom` 首启覆盖为 `11.4`。
- 若不需要 mesh、想跑 12.5：把 `.config` 切到 `CONFIG_NSS_FIRMWARE_VERSION_12_5=y`，并把 `99-custom` 第 5 段的 `nss-wifi.general.firmware` 改回 `12.5`（无需再卸其他 NSS 包）。
- NSS Wi-Fi offload 可在运行期关闭：`uci set nss-wifi.general.offload=0; uci commit nss-wifi; reboot`。固件线 / offload 都是模块参数，改动需重启生效。

## 目录结构

```
mx4300-openwrt
├── .github/workflows/openwrt-builder.yml   # 编译 / 发布工作流（NSS fork 基线）
├── .config                                 # 设备与插件选型（defconfig 前的种子配置）
├── diy-part1.sh                            # feeds 引入：NSS 包 + PassWall2 源 + Vantage 主题（feeds 更新前）
├── diy-part2.sh                            # 默认值修改 + PassWall2 / NSS 符号校验（feeds 安装后）
├── files/etc/uci-defaults/99-custom        # 首启默认配置（时区 / LAN IP / IPv6 单栈 / 主题 / NSS 固件线 11.4）
├── files/usr/bin/bench.sh                   # 一键跑分（CoreMark 单核/多核聚合 + openssl speed 1K 列，依赖 coremark / openssl-util）
├── files/usr/libexec/ppe-nss-telemetry      # PPE/NSS 监控采集器（rpcd ucode 后端 popen 调用，可执行位）
├── files/usr/share/rpcd/ucode/luci.traffic-monitor        # 分流监控后端（Clash API 取数聚合，只读）
├── files/usr/share/rpcd/acl.d/luci-app-traffic-monitor.json  # 分流监控 ACL（ubus 只读授权）
├── files/usr/share/luci/menu.d/luci-app-traffic-monitor.json  # 分流监控菜单（admin/status/traffic-monitor）
├── files/www/luci-static/resources/view/status/traffic-monitor-native.js  # 分流监控前端页面
├── files/usr/lib/lua/luci/passwall2/util_sing-box.lua  # Passwall2 sing-box 模板（注入 experimental.clash_api，供分流监控轮询）
├── files/usr/share/rpcd/ucode/luci.ppe-nss-monitor        # PPE/NSS 监控后端
├── files/usr/share/rpcd/acl.d/luci-app-ppe-nss-monitor.json  # PPE/NSS 监控 ACL
├── files/usr/share/luci/menu.d/luci-app-ppe-nss-monitor.json  # PPE/NSS 监控菜单
├── files/www/luci-static/resources/view/status/ppe-nss-monitor-native.js  # PPE/NSS 监控前端
└── README.md
```

## 如何触发编译

1. 仓库首页 → **Actions** 标签 → 选择 **OpenWrt Builder**；
2. 点 **Run workflow** → 选 `nss` 分支 → **Run workflow**；
3. 构建约数十分钟，成功后固件上传到该工作流的 Artifact，并按版本号生成 Release（默认保留最近 3 个）。

## 源码基线

- NSS 源码 fork：<https://github.com/JuliusBairaktaris/openwrt-ppe-nss>，分支 `ppe-nss`
- NSS 卸载包 feed：<https://github.com/JuliusBairaktaris/nss-packages>，分支 `ppe-nss`
- 上游 Builder 参考：<https://github.com/JuliusBairaktaris/Qualcommax_NSS_Builder>

## 定制说明

- 增删插件：改 `.config` 中对应 `CONFIG_PACKAGE_*`；包名写错时 `make defconfig` 会静默丢弃符号，工作流在校验阶段硬拦截 NSS 核心包。
- 默认 IP / 时区 / NSS 固件线：`diy-part2.sh` 改源码生成默认值，`files/etc/uci-defaults/99-custom` 在首启时再兜底一次；两处保持一致即可。NSS 固件线还需 `.config` 符号与 uci 取值同时对齐（见「NSS 固件与 mesh 的已知限制」）。
- 本仓库不内置任何高通 QSDK 源码、二进制、密钥或设备校准数据；编译产物遵循 OpenWrt 及各 feed 的相应许可。
- 分流监控页与 `util_sing-box.lua` 模板补丁由 `files/` 内置进固件；若运行期用 `apk upgrade` 单独升级 Passwall2，包内模板会覆盖本仓库的 `clash_api` 注入补丁，需重新覆盖该 lua 文件（或重刷固件）后监控页才能取数。
