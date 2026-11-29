# 构建全流程详解（kernel / image / recovery）

数据来源：`kdevbuild/ophub_6.18.y_kernel.sh`、`kdevbuild/ophub_6.18.y_image.sh`、`recovery_uboot{2017,2026}/kdev-build.sh` 等脚本的实际解析。所有 `*_kernel.sh` / `*_image.sh` 结构同构，仅内核源、版本号、产物文件名不同。板级供应链坐标全部在 `kdevbuild/board.env`（脚本头部 source）。

## 一、总体链路（三层架构 + 内核构建双模式 + SPI 单路）

```
[阶段0a] U-Boot BSP v2017.09（rockchip-uboot-2017，secret 本地克隆 = kdev 分支）
         → release tag: bdy-g98-uboot（uboot-g98.img + rk3588_spl_loader_v1.21.114.bin）
[阶段0b] U-Boot 主线 v2026.10（rockchip-uboot-mainline，分支 bdy-g98）
         → release tag: bdy-g98-uboot（uboot-g98.img + rk3588_spl_loader_v1.21.114.bin，同名不同仓）
[阶段0c] Recovery 内核（rockchip-ophub-linux-6.18.y，分支 bdy-g98-recovery）
         → release tag: bdy-g98-recovery（recovery-g98.img）

[阶段1] kernel job（根仓 <name>.yml，build_type=kernel）
        → release tag: <name>_kernel
        产物：Image-<ver>-kdev / rk3588-bdy-g98.dtb / config / System.map /
              kos-<ver>.tar.gz / kernel-debuginfo / kernel-headers / kernel-devel / uboot.img

[阶段2] image job（build_type=image，matrix 118 组合，每个 rootfs 一个 runner）
        下载 [kdev rootfs] + [阶段1 内核产物] + [阶段0 U-Boot]
        → release tag: <name>_image
        产物：BDY_G98_<内核版本>_${set_rootfs}.rar（RKDevTool 整机刷机包）

[recovery] recovery_uboot{2017,2026}/（根仓目录内构建，SPI 单路）
        → release tag: spi_recovery / spi_recovery_uboot2026
        产物：G98-Recovery.zip（RKDevTool 包）+ spi_full_disk.img（全盘镜像）

[kdev 项目] https://github.com/yifengyou/kdev
        预构建各发行版 rootfs.img，按 vendor 上传 release tag：${set_vendor}-rootfs
```

**SPI 单路（2026-11 重构）**：出厂标配 SPI Nor Flash（32MB），SPI 与 eMMC 引脚互斥物理二选一 → 全线单路 SPI。曾经的 `only-spi`/`only-emmc` 双介质产品线已移除：uboot 双份（曾字节级相同的假双）、recovery 双份（真实差异：sfc/sdhci 节点、model、eth0/eth1 MAC bd00↔bd01 互换）、EMMC recovery 产品线（曾标注"测试中无法引导"）、emmc_recovery tag、emmc_recovery.md 文档均已下线。

**内核构建双模式**（差异在阶段 1 的内核从哪来）：

- **模式A（本仓自克隆型，`kdevbuild/*_kernel.sh`）**：适合上游通用内核（ophub 系列、rockchip BSP、厂商内核、torvalds、官方 5.10.66）。根仓 workflow 触发时 `git clone` 上游 + `git am` 根仓补丁目录 → ubuntu:22.04 特权容器（LVM 扩盘 /builder）内编译。`official_5.10.66_kernel.sh` 的 clone 源由 `OFFICIAL_KERNEL_REPO` 环境变量守卫（官方源仓已删除，未设置则报错退出）。
- **模式B（子仓源码预置型，子仓 `kdev-build.sh`）**：适合发行版/深度定制内核（linux-stable、openeuler OLK6.6、opencloudos/anolis 6.6、android、recovery）。每个内核一个专属仓库，适配分支本身即打好补丁的源码（含 defconfig/dts），checkout 直接 make。无 clone/git am/LVM/docker（runner 原生磁盘够用）。产物上传各自仓库 release tag，根仓 image 阶段跨仓 wget。

**U-Boot 供应链（双源同名产物，坐标在 board.env）**：
- `BOARD_UBOOT2017_*`：`rockchip-uboot-2017`（旧名 BDY_G98_RK3588-uboot）tag `bdy-g98-uboot`，产物 `uboot-g98.img`（2MB uboot 分区整镜像，`dd bs=2M count=1` 切出）+ `rk3588_spl_loader_v1.21.114.bin`。消费者：模式A 13 个 kernel 脚本、recovery_uboot2017。⚠️ 该 release 曾故意移除 `BDY_G98_UBOOT.zip`（commit "移除不必要的RKDevTool"）——2026-11 重构将 kernel 脚本从"下载 zip 解压"改为"直接 wget `uboot-g98.img`"，不再复活 zip
- `BOARD_UBOOT_MAINLINE_*`：`rockchip-uboot-mainline`（旧名 BDY_G98_RK3588-uboot-mainline）tag `bdy-g98-uboot`，同名产物（`u-boot-rockchip-spi.bin` `dd skip=64` 切出）。消费者：4 个发行版 image 脚本、recovery_uboot2026
- `rockchip-uboot`（BSP 仓，本地 `github_rockchip-uboot_bdy-g98.git/`）：**弃用归档**，tag 404 无消费方

**子仓 U-Boot 构建**（uboot-mainline 为例，`kdev-build.sh` 顶部变量区 `BOARD_ID/BOARD_SOC/BOARD_DTS/DEFCONFIG/UBOOT_IMG/UBOOT_LOADER`）：rkbin 闭源组件（BL31 `rk3588_bl31_v1.54.elf` + DDR TPL `rk3588_ddr_lp4_1800MHz_lp5_2400MHz_v1.21.bin`）→ overlay `bdy-g98/` 拷入 spl.c/dts/defconfig（dts model 行 sed 打时间戳，"BDY G98 Compiled By yifengyou v..."，BYD 笔误已修）→ `make` → `dd skip=64` 切 `uboot-g98.img`（+时间戳副本）+ boot_merger 合成 spl_loader（+时间戳副本）。uboot-2017（secret 克隆）同构但用 `./make.sh rk3588`/`./make.sh loader`、`dd bs=2M count=1`。

**子仓 recovery 构建**（`github_rockchip-ophub-linux-6.18.y_bdy-g98-recovery.git/`，分支 bdy-g98-recovery，变量区 `BOARD_DTB=rk3588-bdy-g98`）：编译 ophub 6.18 内核（`bdy_g98_rk3588_recovery_defconfig`，Image → kernel.lzma → mkimage uImage）→ `dd` 27MB `recovery.img` → mkfs.ext4 → 挂载注入 **单一 SPI dtb**（`rockchip/${BOARD_DTB}.dtb` → `/mnt/rk3588-bdy-g98.dtb`）+ kernel-uImage.lzma + `recovery.conf`（fdt 指向该 dtb，`console=ttyS2,1500000n8`）→ `recovery-g98.img`（+时间戳）。⚠️ 历史缺陷已修：旧版"spi"产物实际二次挂载换入的是 base（eMMC 风味）dtb；现在唯一 dtb 即 SPI 内容（sfc `okay`+sdhci `disabled`、Restart 键、MAC bd00/bd01、无风扇），dts 唯一 `rk3588-bdy-g98.dts`（model "BDY G98"；`-oc` 超频变体 include 之）。

## 二、kernel 脚本 7 步流程（模式A `kdevbuild/*_kernel.sh`；模式B 子仓版省去 clone/补丁，其余同构）

脚本头部：`set -euxo pipefail`；`source "$(dirname "$0")/board.env"`；`exec > >(tee -a build-<ver>.log) 2>&1` 全程留日志。

1. **初始化**：apt 安装全套交叉编译/打包工具链（约 100 包）；`localedef zh_CN.UTF-8`；建 `rockdev/`、`release/`。
2. **获取 U-Boot**：`wget ${BOARD_GH}/${BOARD_UBOOT2017_REPO}/releases/download/${BOARD_UBOOT2017_TAG}/${BOARD_UBOOT2017_IMG}` → `release/uboot.img`（直下 img，无需解压 zip；kernel release 附带 uboot，image 阶段再从 kernel tag 下载）。official_5.10.66 例外：无 uboot 附带。
3. **克隆内核 + 打补丁**：`git clone <内核源> <src_dir>`；补丁目录存在 `*.patch` 则 `git am`；defconfig/dts 整体 `cp -a` 覆盖进源码树。
4. **配置**：`make ... ${BOARD_DEFCONFIG}` → `olddefconfig` → 校验 `make kernelrelease` 以 `kdev` 结尾，否则报错退出。
5. **编译**：`dtbs`、`Image`（`KCFLAGS="-Wno-unused-function"`）、`modules`、`modules_install`（→ `kos/`）、`headers_install`（→ `kernel-headers/<KVER>/`），全部 `-j$(nproc)`。
6. **收集产物**（`release/`）：`Image-<ver>-kdev`、`rk3588-bdy-g98.dtb`（`${BOARD_DTB}`）、`config-<ver>-kdev`、`System.map-<ver>-kdev`、`kos-<ver>.tar.gz`（strip 版）、`kernel-debuginfo-<ver>.tar.gz`、`kernel-headers-<ver>.tar.gz`、`uboot.img`、日志。
7. **kernel-devel 包**（DKMS 用）：`fixdep`/`modpost` 用 `aarch64-linux-gnu-gcc` 重编为 arm64；组装 `kernel-devel/<KVER>/`（Makefile/Kbuild、Module.symvers、System.map、.config、scripts、include、arch/arm64 头文件与 lds、arm/include/asm 兼容层、boot/dts 源文件、objtool 条件复制）；清理 `.*.cmd`/`*.o`/`*.dtb(o)`/临时文件；时间戳对齐避免重编；兜底 `auto.conf`；打包 `kernel-devel-<ver>.tar.gz`。

## 三、image 脚本流程（`kdevbuild/*_image.sh`）

1. **初始化**：依赖安装；`export BUILD_TAG="${BOARD_ID_U}_<内核版本>_${set_rootfs}"`（如 `BDY_G98_6.18.y_...`）。
2. **下载 rootfs**（kdev 项目）：`${BOARD_GH}/kdev/releases/download/${set_vendor}-rootfs/${set_rootfs}`，aria2c 下载 → rar 解出 rootfs.img → `rockdev/`。
3. **下载 uboot**：kernel release tag 的 `uboot.img`（模式A 系列）；发行版系列从 `${BOARD_UBOOT_MAINLINE_REPO}` tag 下载 `${BOARD_UBOOT_MAINLINE_IMG}`。
4. **下载内核产物**：kernel release tag 的 Image/config/System.map/`${BOARD_DTB}`/kos/kernel-devel/kernel-headers 并解包；发行版系列内核来自 `${KERNEL_REPO_*}` 的 `${KERNEL_TAG_*}`（openeuler=`OpenEuler_OLK6.6` 6.6.0、opencloudos=`OpenCloudOS_linux-6.6` 6.6.119、openanolis=`bdy-g98_devel-6.6` 6.6.102、linux-stable=`linux_stable_kernel`）。
5. **定制 rootfs**（loop 挂载，逐项容量检查不足跳过）：模块→`/lib/modules`、根仓 `firmware/`→`/lib/firmware`、kernel-devel→`/usr/src/kernels`、headers→`/usr/include`；`umount -l`。
6. **boot.img**（256MB ext2，UUID `${BOARD_UUID_BOOT}`，label `kdevboot`）：`/dtb/${BOARD_DTB}`、`vmlinuz`、`config`、`System.map`、空 initrd；`extlinux.conf`（`root=PARTUUID=${BOARD_PARTUUID}`、`console=${BOARD_CONSOLE}`，normal+single 两项）；`armbian_first_run.txt`（root/admin、admin/admin）。
7. **打包 RKDevTool 刷机包**：clone `yifengyou/rockchip-tools` 取 `${BOARD_RKDEVTOOL_DIR}` 模板；`uboot.img`/`boot.img`/`rootfs.img` → `RKDevTool/Image/`；`rar a ${BUILD_TAG}.rar` → `release/`。用户 RKDevTool「下载镜像」→「执行」。

## 四、recovery 构建流程（`recovery_uboot{2017,2026}/kdev-build.sh`，SPI 单路）

根仓 recovery workflow 直接执行目录内 `kdev-build.sh`（source `../kdevbuild/board.env`），产物两件（各带时间戳副本）：

- **`G98-Recovery.zip`**（=`${BOARD_RECOVERY_ZIP}`）：`recovery/` 目录整体打包——`RKDevTool_Release_v3.37` 工具 + `config.cfg` + 三个下载产物（`${BOARD_UBOOT2017_LOADER}`/`${BOARD_UBOOT2017_IMG}`/`${BOARD_RECOVERY_IMG}`，2026 版用 MAINLINE 系变量）。maskrom 模式「下载镜像」直接执行。
  - ⚠️ `config.cfg` 为 RKDevTool 二进制（`CFG\0` 魔数，UTF-16LE 定长 `\0` 填充字符串字段，无长度前缀；loader 偏移 0x6f、parameter 0x2d1、uboot 0x533、recovery 0x795），**内嵌三个 img 文件名**——改名需字节级就地补丁（UTF-16LE 重写+补零，文件长度不变）
- **`spi_full_disk.img`**：底盘 `recovery_uboot20xx/spi_full_disk.img` 上 `dd conv=notrunc` 写入 uboot（2017 版 `seek=2048`（经 jiashu.1win.eu.org 加速下载），2026 版 `seek=64`（直连））与 recovery.img（`seek=8192`）。全盘从 `0x00000000` 写入。

下载源：U-Boot/Recovery 全部走 board.env 变量（`BOARD_UBOOT2017_*`/`BOARD_UBOOT_MAINLINE_*`/`BOARD_RECOVERY_*`）。旧源 `BDY_G98_RK3588-kernel` tag `bdy-g98-recovery`（仓库已删除 404）已废弃；recovery 子仓 tag 由 `bdy-g98-recovery-spi` 改为 `bdy-g98-recovery`。

`removeArtifacts: true`：每次构建自动清除该 tag 下旧资产（旧名 `G98-Recovery_ONLY-*`/`*_full_disk` 时间戳累积与更名过渡均靠此机制收敛）。

## 五、rootfs 矩阵（118 组合/每个 image workflow）

| vendor | 数量 | 示例 rootfs 文件名 |
|---|---|---|
| openeuler | 24 | openEuler-22.03-LTS-SP4-aarch64.rar、openEuler-25.09-aarch64.rar |
| openanolis | 19 | AnolisOS-8.8-aarch64-ANCK/RHCK.rar、AnolisOS-23.x |
| armbian | 19 | armbian_{bookworm,noble,trixie,jammy,plucky,forky,bullseye}_{gnome,mini,xfce}_aarch64.rar |
| opencloudos | 17 | OpenCloudOS-GenericCloud-9.2/9.4-*.aarch64.rar |
| fedora | 13 | Fedora-Cloud-Base-33~43、UEFI-UKI、Server-Guest-Generic |
| openwrt | 5 | openwrt_24.10.{1..5}_aarch64.rar |
| istoreos | 5 | istoreos_24.10.{1..5}_arm64.rar |
| ubuntu | 4 | ubuntu_{bionic,focal,jammy,noble}_*.rar |
| rockylinux | 3 | rockylinux_{8,9,10}_aarch64.rar |
| debian | 3 | debian_{bullseye,bookworm,trixie}*.rar |
| centos | 3 | centos_{8,9,10}_aarch64.rar |
| kali | 2 | kali-linux-2025.{3,4}-cloud-genericcloud-arm64.rar |
| fnos | 1 | fnos_1.1.19_arm64.rar（飞牛 NAS） |

新增发行版步骤：① kdev 项目构建 rootfs 上传 `${vendor}-rootfs`；② 18 个 image workflow 的 matrix 逐文件同步添加。

## 六、关键约定与校验点

- 板级单点配置：`kdevbuild/board.env`（~30 变量：仓库坐标/板标识三套命名/defconfig/dtb/分区 UUID/串口/双 U-Boot 源/Recovery 源/内核子仓/RKDevTool）；换板清单见其头注释
- defconfig 统一 `${BOARD_DEFCONFIG}`（`bdy_g98_rk3588_defconfig`）；设备树 `${BOARD_DTB}`（`rk3588-bdy-g98.dtb`）
- 内核版本后缀强制 `-kdev`（kernelrelease 校验，失败即退出）
- 交叉工具链 `aarch64-linux-gnu-`；runner `ubuntu-22.04` + 容器内 `ubuntu:22.04` docker（模式A/image 用 LVM /builder）
- boot root PARTUUID `${BOARD_PARTUUID}`；串口 `${BOARD_CONSOLE}`
- Release tag：`<脚本名>_kernel` / `<脚本名>_image` / 特殊（`OpenCloudOS-6.6`、`OpenAnolis-6.6`、`spi_recovery*`、`bdy-g98-*`、`bdy_g98_*`）
- 产物命名：内核 `Image-<kver>-kdev`；镜像 `${BOARD_ID_U}_<内核目录名>_<rootfs名>.rar`；recovery `${BOARD_RECOVERY_ZIP}`/`spi_full_disk.img`
- **上线顺序铁律**：产物改名/供应链变更必须**先推子仓**（重建成、发布新名资产）**再推根仓**（消费新名），否则根仓构建 wget 404

## 七、已知疑点与排查入口

1. **official_5.10.66 kernel 断源（守卫已内置）**：官方源仓 `BDY_G98_RK3588-kernel` 已删除（404）。脚本内 `OFFICIAL_KERNEL_REPO` 为空则报错退出；workflow env 已接 `${{ vars.OFFICIAL_KERNEL_REPO }}`。恢复 = Settings → Variables 配新源再手动触发。image job 不受影响（内核取本仓 release 历史资产）。
2. `ophub_6.1.y_kernel.sh` 引用 `ophub_6.1.y/*.patch` 但根目录无该目录（6.12.y 内嵌、6.1.y 缺失）→ 触发 6.1.y kernel 构建会失败，先补目录（本轮未处理）。
3. **线上遗留待清理**：root 仓 `emmc_recovery`/`emmc_recovery_uboot2026` release（已不上传，建议手动删）；各 release 旧名资产（`uboot-g98_only-*`、`recovery-g98_only-*`、`BDY_G98_UBOOT.zip`、`G98-Recovery_ONLY-*`、`BDY-G98-Anadoid*`）由 `removeArtifacts: true` 在对应 workflow 下次构建时自动清除。
4. **android 系列实验性**：kernel 标注"测试中，无法引导"；android update.img 语义面向 eMMC 焊接配置（SPI 单路出厂硬件不适用）。本轮仅修产物命名（Anadoid→Android、去 only-emmc），未改目标介质。
5. `github_rockchip-uboot_bdy-g98.git/`（BSP v2017.09）为弃用归档仓（`bdy-g98-only-spi` 分支、tag 404、无消费方），勿动；目录名 `_bdy-g98` 后缀与分支名不一致是历史遗留。
6. `secret/github_BDY_G98_RK3588-uboot_kdev.git/`：uboot-2017 本地克隆。重构时已 `git stash push -u`（"pre-refactor WIP backup (SPI 单路化前)"）→ ff 到远端 `2d2762387b` → 单路化改造（overlay `bdy-g98/`、`uboot-g98.img` 单产物、BYD→BDY、workflow 去 EMMC+removeArtifacts）。**commit/push 未做，由用户审后执行**；stash 可 `git stash list/pop` 找回。
7. GitHub runner LVM 扩盘依赖 `/mnt` 与 `/` 空闲空间，`df` 异常时 "Create simulated physical disk" 步骤可能失败——查 workflow 日志该步。
8. recovery_uboot2017 下载经 `jiashu.1win.eu.org/` 加速前缀（GitHub 直连受限的历史行为）；uboot2026 直连。加速点失效时 2017 构建会断，可临时改直连或换加速前缀。
9. 各子仓 `kdev-build.sh` 顶部「板级变量区」与根仓 board.env **同名变量需人工保持一致**（如 `UBOOT_IMG`/`BOARD_UBOOT2017_IMG` 都是 `uboot-g98.img`）——换板时逐仓核对，无自动校验。
