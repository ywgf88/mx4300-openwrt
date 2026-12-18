# MX4300 QSDK

**Status: bring-up scaffold — not yet a working MX4300 QSDK port.**

This repository is the integration workspace for bringing Qualcomm QSDK to the Linksys MX4300 (LN1301). It does not contain QSDK source, Qualcomm binaries, firmware blobs, keys, device calibration data, or a buildable firmware image.

The target is MX4300 hardware based on Qualcomm IPQ8174, with 1 GB NAND and 2 GB RAM. Upstream OpenWrt has board support for this device; that does not establish that the same board files or image layout work in a QSDK release.

> Do not flash anything built from this repository yet. No MX4300 QSDK image has been built or tested.

## What “support” means here

The goal is a reproducible, documented QSDK build for MX4300, including:

- A compatible QSDK release and IPQ8174 target configuration.
- MX4300 board definition, device tree, NAND layout assumptions, boot environment, and upgrade/recovery integration.
- Correct Wi-Fi radio, firmware, calibration, Ethernet, and NSS integration for the actual QSDK release.
- Validated factory and sysupgrade images, with safe upgrade and fallback behavior.
- Build and device test records for each supported release.

None of those items should be marked complete until verified against the chosen QSDK source and a physical MX4300.

## Source access and redistribution

Qualcomm distributes product resources under different access levels. Some are public; registered resources require a Qualcomm ID and license acceptance; authorized resources may require company verification. Obtain QSDK only through an account and license that permit your use.

This public repository intentionally does not mirror Qualcomm source or binaries. Do not commit confidential, watermarked, account-restricted, or otherwise non-redistributable material. Do not publish signing keys, private credentials, or MX4300-specific calibration data (including ART/EEPROM contents and device-unique MAC addresses).

A community QSDK mirror is useful for research, but it is not a substitute for the official release package, its license terms, or a verified MX4300 port.

## Current findings

- The MX4300 is an IPQ8174 device with 1 GB NAND and 2 GB RAM.
- Mainline OpenWrt support includes MX4300-specific device tree, NAND/boot-environment handling, calibration loading, and image/upgrade integration.
- Public QSDK 12.2 examples describe a CodeLinaro manifest and QSDK feeds, including NSS-related feeds. They do not prove that a particular MX4300 build is complete, licensed for redistribution, or safe to flash.
- No ready-made MX4300 device profile for the public `kimocoder/QSDK-IPQ` mirror was found during initial research. This needs to be rechecked against the licensed QSDK release selected for development.

## Bring-up plan

1. **Select the source baseline.** Record the exact Qualcomm QSDK release, manifest, target, and access/license requirements. Do not assume a community mirror is equivalent to that release.
2. **Build an untouched reference target.** Confirm the source tree builds for its existing IPQ807x/IPQ817x reference device before adding MX4300 changes.
3. **Port the board.** Adapt the upstream MX4300 board support to the selected QSDK kernel and platform conventions. Verify NAND geometry/ECC, partitions, bootargs, U-Boot environment, MAC addresses, and calibration lookup against the actual hardware and bootloader.
4. **Integrate networking and Wi-Fi.** Confirm the QSDK release's NSS drivers, firmware, userspace, Wi-Fi drivers/firmware, and licensing are mutually compatible. Verify all radios and Ethernet paths on-device.
5. **Produce images only after layout review.** Define and validate the OEM factory-install path, sysupgrade path, recovery behavior, and dual-partition fallback. Never assume an OpenWrt image format is interchangeable with a QSDK image.
6. **Test and publish a release record.** Record source revision, config, toolchain, image hashes, hardware revision, tests, known issues, and the exact upgrade procedure. Publish only artifacts that the applicable licenses allow.

## Build inputs

QSDK is not vendored here. Before adding a build workflow, the maintainer must have:

- Access to the exact QSDK release and all required licensed source packages.
- A build host meeting that release's toolchain and dependency requirements.
- Permission to use any downloaded firmware, driver, toolchain, or binary artifact in the intended way.
- A deliberate decision about where builds run. Do not upload restricted source or artifacts to public GitHub Actions logs, caches, or releases.

Community porting notes have used the CodeLinaro QSDK manifest repository:

```text
https://git.codelinaro.org/clo/qsdk/releases/manifest/qstak
```

The exact branch, manifest file, OEM package, and sync procedure are release-specific. Use the instructions supplied with the authorized Qualcomm release. No generic build command is provided here yet because the correct environment entry point and target configuration have not been validated for MX4300.

## Repository scope

At this stage the repository contains project documentation only. The next useful contribution is a source-independent board-port patch series and a build/test checklist; licensed QSDK inputs should remain outside this public repository unless their terms explicitly allow publication.

## References

- [Qualcomm: Working with Qualcomm and resource access levels](https://www.qualcomm.com/support/working-with-qualcomm)
- [OpenWrt MX4300 support change](https://lists.infradead.org/pipermail/lede-commits/2024-December/023826.html)
- [Community QSDK 12.2 porting notes](https://openwrt-doc.readthedocs.io/en/latest/Doc/01.IPQ6018/20.%E9%AB%98%E9%80%9AQSDK%2012.2%E7%A7%BB%E6%A4%8D.html)
- [Public QSDK-IPQ mirror (research reference)](https://github.com/kimocoder/QSDK-IPQ)

## 中文说明

本仓库是 **MX4300 移植 QSDK 的工程入口，目前只有说明文档，尚未完成板级移植，也没有可刷写固件**。目标设备使用 IPQ8174、1 GB NAND、2 GB RAM。

QSDK 不放进这个公开仓库。请从你有权访问且许可允许的 Qualcomm 发布渠道获取源码和二进制组件；不要公开受限源码、授权固件、密钥、账号凭据或设备校准数据。上游 OpenWrt 已有 MX4300 支持，但这不代表其设备树、分区和升级镜像能直接用于某个 QSDK 版本。

实现完整支持前，还需选定并验证 QSDK 版本、移植板级设备树和 NAND/启动环境、接通 Wi-Fi 与 NSS 组件，并在实体设备上验证 factory 安装、sysupgrade 和恢复流程。当前没有经过验证的 QSDK 固件，请勿刷写。
