---
name: kdev-build
description: 彼度云 BDY-G98（RK3588）主板镜像构建技能。在 /2T/rockchip/bdy-g98.git（GitHub: yifengyou/BDY_G98_RK3588）仓库中开发、修改、调试 GitHub Actions workflow、kdevbuild 构建脚本、board.env 板级单点配置、新增内核版本适配、rootfs 发行版矩阵，或答疑构建链路时使用。涵盖三层架构（子仓分散构建内核 → GitHub Release 产物总线 → 本仓汇总发布）：20 个根 workflows、12 个子仓 workflows（rockchip-* 命名）、kernel/image 两阶段构建、内核构建双模式（本仓 clone+补丁 / 子仓源码预置）、SPI 单路固件体系（SPI 与 eMMC 引脚互斥，双介质拆分已移除）、kdev 项目 rootfs（118 个发行版组合）、RKDevTool 固件打包与 Release tag 体系、换板适配（board.env 单点改）。
---

# kdev-build（BDY-G98 镜像构建）开发技能

彼度云 BDY-G98（RK3588，8核A76+A55，16GB DDR4，2×2.5G+8×1G 网口）主板的多内核 Linux 镜像构建总仓。
仓库路径：`/2T/rockchip/bdy-g98.git`（GitHub: `yifengyou/BDY_G98_RK3588`）。

详细参考文档（本目录下）：
- `references/workflows.md` — 全部 32 个 workflow 的分类明细（触发条件、分支、脚本、Release tag）
- `references/build-flow.md` — kernel/image/recovery 构建全流程、产物清单、打包细节、已知疑点

## 核心架构（三层：分散构建 → Release 产物总线 → 汇总发布）

```
┌─ 第一层：分散构建（子仓库群，各为独立 GitHub 仓库，源码即已适配内核）────────┐
│ github_rockchip-{uboot-mainline,linux-stable,openeuler,opencloudos,        │
│   openanolis,edk2,khadas-android12/13/14,ophub-linux-6.18.y(recovery)}     │
│ _bdy-g98.git + secret/github_BDY_G98_RK3588-uboot_kdev.git（uboot-2017）    │
│ push 适配分支触发 → ./kdev-build.sh → 产物上传各自 Release tag              │
│ （rockchip-uboot_bdy-g98.git 为弃用归档仓，勿动）                           │
└────────────────────────────────────────────────────────────────────────────┘
                    ↓ GitHub Release = 制品总线（固定 tag 坐标，wget 解耦）
┌─ 第二/三层：本仓汇总发布 yifengyou/BDY_G98_RK3588 ────────────────────────┐
│ .github/workflows/*.yml × 20 + kdevbuild/*.sh × 32 + kdevbuild/board.env   │
│ build-kernel job（模式A：clone上游+打补丁）→ <name>_kernel tag            │
│ build-image job（118 rootfs 矩阵组装）      → <name>_image tag            │
│ recovery_uboot{2017,2026}/（SPI 单路 recovery 整盘 + RKDevTool 包）         │
│ <内核版本补丁目录>/0001-*.patch + defconfig + dts（模式A用）               │
└────────────────────────────────────────────────────────────────────────────┘
```

上游依赖（Release 下载，供应链坐标全部集中在 `kdevbuild/board.env`，直连 `rockchip-*` 新名，不再依赖 301/302 重定向）：
- U-Boot ← **双源同名产物 `uboot-g98.img` + `rk3588_spl_loader_v1.21.114.bin`**：①模式A 13 个 kernel 脚本与 recovery_uboot2017 用 `rockchip-uboot-2017`（旧名 BDY_G98_RK3588-uboot）tag `bdy-g98-uboot`；②4 个发行版 image 脚本与 recovery_uboot2026 用 `rockchip-uboot-mainline` tag `bdy-g98-uboot`。BSP 仓 `rockchip-uboot` 的 `bdy-g98-only-spi` 分支 tag `bdy-g98-only-spi-uboot` 为**弃用归档孤儿**（404 未发布，无消费方）
- Recovery ← `rockchip-ophub-linux-6.18.y` tag `bdy-g98-recovery` 的 `recovery-g98.img`（旧 tag `bdy-g98-recovery-spi` 已废弃）
- 子仓内核 ← `rockchip-{linux-stable,openeuler,opencloudos,openanolis}` 各自 tag
- rootfs ← yifengyou/kdev (release tag: `${set_vendor}-rootfs)  ★发行版 rootfs 由 kdev 项目构建
- RKDevTool ← yifengyou/rockchip-tools (`RKDevTool-v3.37-G98-RK3588` 模板)

**SPI 单路（2026-11 重构）**：出厂标配 SPI Nor Flash（32MB）启动，SPI 与 eMMC 引脚互斥物理二选一 → 全线仅提供 SPI 固件；`only-spi`/`only-emmc` 双介质拆分、EMMC recovery 产品线、EMMC 下载链接均已移除。答疑时不要引导用户找 EMMC 固件。

## board.env 板级单点配置（换板适配核心）

`kdevbuild/board.env`（约 30 个变量）是整套系统的**板级单点配置**：

| 变量组 | 变量 | 用途 |
|---|---|---|
| 仓库坐标 | `BOARD_ORG` / `BOARD_REPO_MAIN` / `BOARD_GH` / `BOARD_RELEASE_BASE` | GitHub 组织、主仓名、URL 前缀 |
| 板标识 | `BOARD_CODE`(G98) / `BOARD_ID`(bdy-g98) / `BOARD_ID_U`(BDY_G98) / `BOARD_SOC`(rk3588) | 短码/小写连字符/大写下划线三套命名 |
| 内核构建 | `BOARD_DEFCONFIG` / `BOARD_DTB` | defconfig、dtb 文件名 |
| 分区/引导 | `BOARD_PARTUUID` / `BOARD_UUID_BOOT` / `BOARD_CONSOLE` | rootfs PARTUUID、boot UUID、串口 |
| U-Boot 2017 | `BOARD_UBOOT2017_{REPO,TAG,IMG,LOADER}` | 模式A + recovery_uboot2017 供应链 |
| U-Boot 主线 | `BOARD_UBOOT_MAINLINE_{REPO,TAG,IMG,LOADER}` | 发行版镜像 + recovery_uboot2026 供应链 |
| Recovery | `BOARD_RECOVERY_{REPO,TAG,IMG}` / `BOARD_RECOVERY_ZIP` | recovery 子仓坐标 + 打包名（G98-Recovery.zip） |
| 内核子仓 | `KERNEL_{REPO,TAG}_{OPENEULER,OPENCLOUDOS,OPENANOLIS,LINUX_STABLE}` | 模式B 镜像脚本内核来源 |
| RKDevTool | `BOARD_RKDEVTOOL_DIR` | rockchip-tools 仓内模板目录 |

- 根仓 32 个 `kdevbuild/*.sh` 头部 `source "$(dirname "$0")/board.env"`；`recovery_uboot{2017,2026}/kdev-build.sh` source `../kdevbuild/board.env`
- 6 个带 push 触发的 workflow 的 paths 均含 `kdevbuild/board.env` → **改 board.env push 后自动触发相关全量重建**
- 各子仓 `kdev-build.sh` 顶部另有独立「板级变量区」（fork/换板时逐仓修改）
- 换板完整清单：见 board.env 头注释与 `README.md`「换板适配（board.env 单点配置）」节

## 根 workflows 按内核版本分类（.github/workflows/，20 个）

| 分类 | workflow | 内核源（clone） | 补丁目录/方式 | kernel tag | image tag |
|---|---|---|---|---|---|
| **ophub 系列** | `ophub_6.1.y.yml` | ophub/linux-6.1.y | `ophub_6.1.y/*.patch`（⚠️目录缺失，见疑点） | `ophub_6.1.y_kernel` | `ophub_6.1.y_image` |
| | `ophub_6.6.y.yml` | ophub/linux-6.6.y | `ophub_6.6.y/*.patch` | `ophub_6.6.y_kernel` | `ophub_6.6.y_image` |
| | `ophub_6.12.y.yml` | ophub/linux-6.12.y | 脚本内嵌 | `ophub_6.12.y_kernel` | `ophub_6.12.y_image` |
| | `ophub_6.18.y.yml` | ophub/linux-6.18.y | `ophub_6.18.y/`（4个补丁） | `ophub_6.18.y_kernel` | `ophub_6.18.y_image` |
| | `ophub_linux-6.1.y-rockchip.yml` | ophub/linux-6.1.y-rockchip (-b main) | `ophub_linux-6.1.y-rockchip/` | 同名 `_kernel` | 同名 `_image` |
| **rockchip BSP** | `rockchip-linux_develop-6.1.yml` | rockchip-linux/kernel -b develop-6.1 | `rockchip-linux_develop-6.1/` | 同名 `_kernel` | 同名 `_image` |
| | `rockchip-linux_develop-6.6.yml` | rockchip-linux/kernel -b develop-6.6 | `rockchip-linux_develop-6.6/` | 同名 `_kernel` | 同名 `_image` |
| | `official_5.10.66.yml` | ⚠️ 官方源仓已删除（404），kernel 靠 `vars.OFFICIAL_KERNEL_REPO` 守卫（未设置则脚本退出） | 已内置 | `official_5.10.66_kernel` | `official_5.10.66_image` |
| **发行版内核** | `openeuler_OLK6.6.yml`（仅 image） | 子仓 `rockchip-openeuler` tag `OpenEuler_OLK6.6` | — | — | `openeuler_OLK-6.6_image` |
| | `opencloudos_6.6.yml`（仅 image） | 子仓 `rockchip-opencloudos` tag `OpenCloudOS_linux-6.6` | — | — | `OpenCloudOS-6.6` |
| | `openanolis_6.6.yml`（仅 image） | 子仓 `rockchip-openanolis` tag `bdy-g98_devel-6.6`（6.6.102-kdev；已从借用 opencloudos 改为 anolis 自有内核） | — | — | `OpenAnolis-6.6` |
| **主线 stable** | `linux-stable.yml`（仅 image，push 触发） | 子仓 `rockchip-linux-stable` tag `linux_stable_kernel` | — | — | `linux_stable_image` |
| | `torvalds_linux.yml` | torvalds/linux master | 脚本内嵌 | `torvalds_linux_kernel` | `torvalds_linux_image` |
| **厂商内核** | `armbian_rk-6.1-rkr5.1.yml` | armbian/linux-rockchip -b rk-6.1-rkr5.1 | `armbian_rk-6.1-rkr5.1/` | 同名 `_kernel` | 同名 `_image` |
| | `radxa_linux-6.1-stan-rkr5.1.yml` | radxa/kernel -b linux-6.1-stan-rkr5.1 | 脚本内嵌 | 同名 `_kernel` | 同名 `_image` |
| | `friendlyarm_nanopi6-v6.1.y.yml` | friendlyarm/kernel-rockchip -b nanopi6-v6.1.y | 脚本内嵌 | 同名 `_kernel` | 同名 `_image` |
| | `lubancat_lbc-develop-6.1.yml` | LubanCat/kernel -b lbc-develop-6.1 | 脚本内嵌 | 同名 `_kernel` | 同名 `_image` |
| | `orangepi-xunlong_orange-pi-6.1-rk35xx.yml` | orangepi-xunlong/linux-orangepi -b orange-pi-6.1-rk35xx | 脚本内嵌 | 同名 `_kernel` | 同名 `_image` |
| **recovery** | `recovery_uboot2017.yml` | `recovery_uboot2017/kdev-build.sh`（U-Boot bsp v2017.09） | — | — | `spi_recovery` |
| | `recovery_uboot2026.yml` | `recovery_uboot2026/kdev-build.sh`（U-Boot v2026.10） | — | — | `spi_recovery_uboot2026` |

recovery 产物：`G98-Recovery.zip`（RKDevTool 刷机包）+ `spi_full_disk.img`（全盘，从 0x00000000 写入），均带时间戳副本；`removeArtifacts: true`（旧名资产下次构建自动清除）。旧 `emmc_recovery` / `emmc_recovery_uboot2026` tag 已不上传（建议手动删除）。

## 子仓库 workflows（12 个，模式B：源码预置型）

目录命名规则：`github_` + GitHub 仓库名 + `_` + 分支名 + `.git`。GitHub 仓库已统一 `rockchip-*` 命名。
**模式B**：仓库适配分支本身就是打好补丁的内核源码（含 `bdy_g98_rk3588_defconfig`、`rk3588-bdy-g98.dts`），checkout 即源码直接 `make`，无 clone/git am/LVM/docker。

| 本地目录 | GitHub 仓库 | workflow | 分支 | 产物 Release tag |
|---|---|---|---|---|
| `github_rockchip-uboot_bdy-g98.git/` | rockchip-uboot | `bdy-g98-only-spi.yml` | `bdy-g98-only-spi` | `bdy-g98-only-spi-uboot`（**弃用归档**：tag 404，无消费方） |
| `github_rockchip-uboot-mainline_bdy-g98.git/` | rockchip-uboot-mainline | `bdy-g98-uboot-build.yml` | `bdy-g98` | `bdy-g98-uboot`（`uboot-g98.img` + `rk3588_spl_loader_v1.21.114.bin` 单路 + 时间戳版；overlay 目录 `bdy-g98/`） |
| `github_rockchip-ophub-linux-6.18.y_bdy-g98-recovery.git/` | rockchip-ophub-linux-6.18.y | `bdy-g98-recovery.yml` | `bdy-g98-recovery` | `bdy-g98-recovery`（`recovery-g98.img` 单路；dts 唯一 `rk3588-bdy-g98.dts`=SPI 内容，`-oc` 超频变体 include 之） |
| `github_rockchip-linux-stable_bdy-g98.git/` | rockchip-linux-stable | `bdy_g98.yml` | `bdy-g98` | `linux_stable_kernel` |
| `github_rockchip-openanolis_bdy-g98.git/` | rockchip-openanolis | `oa_devel-6.6.yml` | `bdy-g98` | `bdy-g98_devel-6.6`（6.6.102-kdev） |
| `github_rockchip-openeuler_bdy-g98.git/` | rockchip-openeuler | `openeuler_olk6.6.yml` | `bdy-g98` | `OpenEuler_OLK6.6` |
| `github_rockchip-opencloudos_bdy-g98.git/` | rockchip-opencloudos | `oc_linux-6.6_devel.yml` | `bdy-g98` | `OpenCloudOS_linux-6.6` |
| `github_rockchip-edk2_bdy-g98.git/` | rockchip-edk2 | `bdy-g98.yml` | `bdy-g98` | `bdy-g98-edk2-uefi` |
| `github_rockchip-khadas-android{12,13,14}_bdy-g98.git/` | rockchip-khadas-android12/13/14 | `bdy-g98-android1{2,3,4}.yml` | `bdy-g98` | `bdy_g98_uboot` / `bdy_g98_kernel` / `bdy_g98_android1{2,3,4}`（android 产物 `BDY-G98-Android1{2,3,4}.img`） |
| `secret/github_BDY_G98_RK3588-uboot_kdev.git/` | rockchip-uboot-2017（旧名 BDY_G98_RK3588-uboot） | `g98-uboot.yml` | `kdev` | `bdy-g98-uboot`（模式A/recovery_uboot2017 的实际 uboot 源；产物已改名单路 `uboot-g98.img`+loader，`removeArtifacts: true`） |

子仓 `kdev-build.sh` 顶部均有「板级变量区」（kernel 系：`BOARD_DEFCONFIG`/`BOARD_DTB`/`KERNEL_SRC_DIR`；edk2：`BOARD_DEV`/`BOARD_DTS_DIR`/`BOARD_DTB`/`UEFI_IMG`；uboot 系：`BOARD_ID`/产物名）。android 系列为 `kdev-build-uboot.sh`/`kdev-build-kernel.sh`/`build-update.sh`，dispatch `build_target: all/uboot/kernel/android`。

## 通用 workflow 模板（根仓 20 个高度同构）

1. `actions/checkout@v4`
2. Show environment（nproc/df/meminfo）
3. **Create simulated physical disk**：runner `/mnt`+`/` 剩余空间 truncate → loop6/loop7 → LVM vgcreate github → mkfs.xfs → 挂载 `/builder`
4. 容器内执行 `kdevbuild/<name>_kernel.sh` 或 `_image.sh`（image 传 `set_vendor`/`set_rootfs`）；脚本先 source `board.env`
5. `ncipollo/release-action@main` 上传 `/builder/release/*` 到固定 tag

触发：`workflow_dispatch`（build_type: kernel|image 两个 job 用 if 区分）+ `repository_dispatch`；**仅 6 个带 push 触发**（4 发行版镜像 + linux-stable + recovery×2），paths 均含 yml 自身 + 脚本 + `kdevbuild/board.env`。`runs-on: ubuntu-22.04`，`TZ: Asia/Shanghai`。

## kernel 构建（`kdevbuild/*_kernel.sh`，7 步）

安装依赖 → source board.env → 下载 U-Boot（`rockchip-uboot-2017` release 的 `uboot-g98.img`，直下无需解压）→ clone 内核源码 + `git am <补丁目录>/*.patch`（补丁目录含 defconfig/dts 整体 `cp -a` 进源码树）→ `make ${BOARD_DEFCONFIG}` + olddefconfig（校验 kernelrelease `-kdev` 结尾）→ 编译 dtbs/Image/modules → 收集产物 → kernel-devel 包（fixdep/modpost 交叉编译为 arm64，供 DKMS）。

产物（release/）：`Image-<ver>-kdev`、`rk3588-bdy-g98.dtb`、`config-<ver>-kdev`、`System.map-<ver>-kdev`、`kos-<ver>.tar.gz`、`kernel-debuginfo-<ver>.tar.gz`、`kernel-headers-<ver>.tar.gz`、`kernel-devel-<ver>.tar.gz`、`uboot.img`、构建日志。

## image 构建（`kdevbuild/*_image.sh`）

1. 下载 rootfs：`${BOARD_GH}/kdev/releases/download/${set_vendor}-rootfs/${set_rootfs}`（rar，解出 rootfs.img）
2. 下载 uboot + 内核产物（kernel release tag；发行版系列的 uboot 取 `rockchip-uboot-mainline` 的 `uboot-g98.img`）
3. 挂载 rootfs.img 注入：模块→`/lib/modules`、`firmware/`→`/lib/firmware`、kernel-devel→`/usr/src/kernels`、headers→`/usr/include`（容量不足跳过）
4. boot.img：256MB ext2（label `kdevboot`），`extlinux.conf`（`root=PARTUUID=${BOARD_PARTUUID}`，`console=${BOARD_CONSOLE}`，normal+single）+ `armbian_first_run.txt`
5. clone `rockchip-tools`，用 `${BOARD_RKDEVTOOL_DIR}` 模板打包：`${BOARD_ID_U}_<内核版本>_${set_rootfs}.rar`（如 `BDY_G98_6.18.y_ubuntu_noble_24.04_arm64.rar`）

## rootfs 矩阵（每个 image workflow 118 组合）

`openeuler×24、openanolis×19、armbian×19、opencloudos×17、fedora×13、openwrt×5、istoreos×5、ubuntu×4、rockylinux×3、debian×3、centos×3、kali×2、fnos×1`（文件名如 `openEuler-24.03-LTS-SP1-aarch64.rar`）。

## 常见任务

- **触发构建**：GitHub Actions 页面 workflow_dispatch（选 build_type），或 github-actions MCP `trigger_workflow`（owner=yifengyou，repo=BDY_G98_RK3588，workflow_id 为 yml 文件名）
- **换板适配**：改 `kdevbuild/board.env`（核心单点）→ 各子仓 `kdev-build.sh` 顶部变量区 → README 标题/参数表 → `recovery_uboot{2017,2026}/`（spi_full_disk.img 底盘 + `recovery/` RKDevTool 模板）→ docs 下载链接 → workflow release tag。完整清单见 board.env 头注释与 README「换板适配」节
- **产物重命名/供应链变更上线顺序**：**先推子仓**（触发子仓 workflow 重建成、发布新名资产）**再推根仓**，否则根仓构建按新名 wget 会 404
- **新增内核版本**：新建 `.github/workflows/<name>.yml`（复制 ophub_6.18.y.yml 模板）+ `kdevbuild/<name>_kernel.sh`/`_image.sh`（复制改名，改 clone 源/补丁目录/版本号，头部 source board.env）+ 根目录补丁目录（0001-*.patch + defconfig + dts）
- **修改 rootfs 列表**：改 image workflow 的 matrix.include（118 处同列表需逐文件同步）；rootfs 本体在 yifengyou/kdev 仓库
- **内核适配**：defconfig 统一 `${BOARD_DEFCONFIG}`，dts 为 `${BOARD_DTB}`，内核版本后缀必须 `-kdev`（脚本强校验）

## 已知疑点（答疑/排查时注意）

- ⚠️ **official_5.10.66 kernel 断源**：官方源仓 `BDY_G98_RK3588-kernel` 已删除（404，非改名）。`official_5.10.66_kernel.sh` 内置守卫：`OFFICIAL_KERNEL_REPO` 为空则报错退出；恢复方式 = 仓库 Settings → Variables 添加 `OFFICIAL_KERNEL_REPO=<新内核源>` 再手动触发。image job 不受影响（内核产物取本仓 release tag 历史资产）
- `ophub_6.1.y_kernel.sh` 引用 `ophub_6.1.y/*.patch`，但根目录无该补丁目录（6.12.y 补丁内嵌、6.1.y 缺失）→ 触发 6.1.y kernel 构建会失败，先补目录（未在本轮重构范围）
- **线上遗留待手动清理**：root 仓 `emmc_recovery` / `emmc_recovery_uboot2026` 两个 release（workflow 已不再上传，建议手动删 tag/release）；各子仓与 root 仓 release 里的旧名资产（`*_only-*`、`BDY_G98_UBOOT.zip`、`G98-Recovery_ONLY-*`、`BDY-G98-Anadoid*`）在对应 workflow 下次构建时由 `removeArtifacts: true` 自动清除，也可手动删
- **android 系列实验性**：kernel 部分标注"测试中，无法引导"；android update.img 语义上面向 eMMC 焊接配置（SPI 单路出厂硬件不适用）。重构仅修正产物命名（Anadoid→Android 笔误、去 only-emmc 后缀），未改变其目标介质
- `github_rockchip-uboot_bdy-g98.git/`（BSP v2017.09）为**弃用归档仓**：`bdy-g98-only-spi` 分支 tag 404、无消费方，不要往该仓提改动（目录名后缀 `_bdy-g98` 与分支名不一致是历史命名遗留）
- `secret/github_BDY_G98_RK3588-uboot_kdev.git/` 本地克隆已 stash 备份改动（`pre-refactor WIP backup (SPI 单路化前)`）并 ff 到远端最新 + 单路化改造完成；commit/push 由用户执行
- recovery_uboot2017 的 U-Boot/Recovery 下载经 `https://jiashu.1win.eu.org/` 加速前缀（历史行为保留）；uboot2026 直连 GitHub
- 设备 SPI Nor Flash 与 eMMC 引脚互斥（出厂标配 SPI）；全部固件单路 SPI

## 相关文档

- 仓库 `README.md`（含「换板适配（board.env 单点配置）」节）/ `SUMMARY.md` / `.github/kdev.md`（各子仓 GitHub 地址清单，含弃用归档标注）
- `docs/适配记录/`（uboot2017/uboot2026/recovery/kernel/android12-14/edk2 等适配过程；only-* 表述为历史记录）
- `docs/刷机指引/recovery.md`（Recovery 刷写指引，已合并自 spi/emmc 两文档；`docs/固件列表.md` 为各发行版固件下载清单）
