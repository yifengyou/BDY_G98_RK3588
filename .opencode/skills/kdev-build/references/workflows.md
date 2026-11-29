# Workflows 全量明细

检索范围：`/2T/rockchip/bdy-g98.git` 当前目录及全部子目录的 `.github/workflows/`。
共 32 个工程自有 workflow（根仓 20 个 + 子仓库 12 个）；edk2/openssl/brotli/libspdm 等第三方子模块内的 workflows（约 110 个）为上游 CI，与本工程无关，不在此列。

板级供应链坐标（仓库/tag/产物名）全部集中在 `kdevbuild/board.env`；本文中的坐标为 board.env 当前值。

## 一、根仓 workflows（`.github/workflows/`，20 个）

**触发总览**：14 个纯 dispatch（`workflow_dispatch` input `build_type`: kernel|image + `repository_dispatch`）；**仅 6 个带 push 触发**（4 发行版镜像 + linux-stable + recovery×2），push paths 均为 yml 自身 + 对应脚本 + `kdevbuild/board.env`（改 board.env 即触发重建）。

### 1. ophub 内核系列（5 个，纯 dispatch，kernel+image 双 job）

| 文件 | workflow name | kernel 脚本 | image 脚本 | 内核 clone 源 | 补丁 | kernel release tag | image release tag |
|---|---|---|---|---|---|---|---|
| `ophub_6.1.y.yml` | ophub kernel 6.1.y | `kdevbuild/ophub_6.1.y_kernel.sh` | `kdevbuild/ophub_6.1.y_image.sh` | `https://github.com/ophub/linux-6.1.y.git` | `ophub_6.1.y/*.patch`（⚠️目录缺失，见文末） | `ophub_6.1.y_kernel` | `ophub_6.1.y_image` |
| `ophub_6.6.y.yml` | ophub kernel 6.6.y | 同上模式 | 同上模式 | `ophub/linux-6.6.y.git` | `ophub_6.6.y/0001-adapt-for-bdy-g98.patch` | `ophub_6.6.y_kernel` | `ophub_6.6.y_image` |
| `ophub_6.12.y.yml` | ophub kernel 6.12.y | 同上模式 | 同上模式 | `ophub/linux-6.12.y.git` | 脚本内嵌 | `ophub_6.12.y_kernel` | `ophub_6.12.y_image` |
| `ophub_6.18.y.yml` | ophub kernel 6.18.y | 同上模式 | 同上模式 | `ophub/linux-6.18.y.git` | `ophub_6.18.y/`（0001 yt921x RJ45 LED、0002 RTL8125 LED、0003 主体适配、0004 禁 eMMC 启用 SPI Nor） | `ophub_6.18.y_kernel` | `ophub_6.18.y_image` |
| `ophub_linux-6.1.y-rockchip.yml` | ophub kernel linux-6.1.y-rockchip | 同上模式 | 同上模式 | `ophub/linux-6.1.y-rockchip.git -b main` | `ophub_linux-6.1.y-rockchip/0001-adapt-for-bdy-g98-rk3588.patch` | `ophub_linux-6.1.y-rockchip_kernel` | `ophub_linux-6.1.y-rockchip_image` |

### 2. rockchip BSP 内核系列（3 个，纯 dispatch）

| 文件 | workflow name | 内核 clone 源 | 补丁目录 | tags |
|---|---|---|---|---|
| `rockchip-linux_develop-6.1.yml` | rockchip-linux kernel develop-6.1 | `rockchip-linux/kernel.git -b develop-6.1` | `rockchip-linux_develop-6.1/0001-adapt-for-bdy-g98-rk3588.patch` | `rockchip-linux_develop-6.1_kernel` / `_image` |
| `rockchip-linux_develop-6.6.yml` | rockchip-linux kernel develop-6.6 | `rockchip-linux/kernel.git -b develop-6.6` | `rockchip-linux_develop-6.6/0001-adapt-for-bdy-g98-with-rockchip-develop-6.6.patch` | `rockchip-linux_develop-6.6_kernel` / `_image` |
| `official_5.10.66.yml` | official kernel 5.10.66 | ⚠️ `BDY_G98_RK3588-kernel` 已删除（404）；workflow env 接线 `OFFICIAL_KERNEL_REPO: ${{ vars.OFFICIAL_KERNEL_REPO }}`，脚本内守卫（未设置则退出）；yml 头部有恢复说明注释 | —（适配内置） | `official_5.10.66_kernel` / `_image` |

### 3. 商业发行版内核系列（3 个，仅 image job，push 触发）

内核由对应子仓构建后上传 release，本仓 workflow 只做镜像组装。

| 文件 | workflow name | 内核产物来源（wget，board.env 变量） | 内核版本示例 | image tag | push paths |
|---|---|---|---|---|---|
| `openeuler_OLK6.6.yml` | openeuler kernel linux-6.6 | `rockchip-openeuler` release `OpenEuler_OLK6.6` | 6.6.0-kdev | `openeuler_OLK-6.6_image` | yml + `kdevbuild/openeuler_olk6.6_image.sh` + `kdevbuild/board.env` |
| `opencloudos_6.6.yml` | opencloudos kernel linux-6.6 | `rockchip-opencloudos` release `OpenCloudOS_linux-6.6` | 6.6.119-kdev | `OpenCloudOS-6.6` | yml + `kdevbuild/opencloudos_6.6_image.sh` + `kdevbuild/board.env` |
| `openanolis_6.6.yml` | openanolis kernel linux-6.6 | `rockchip-openanolis` release `bdy-g98_devel-6.6`（✅ 2026-11 起用 anolis 自有内核，此前借用 opencloudos） | 6.6.102-kdev | `OpenAnolis-6.6` | yml + `kdevbuild/openanolis_6.6_image.sh` + `kdevbuild/board.env` |

uboot 均取自 `rockchip-uboot-mainline` release `bdy-g98-uboot` 的 `uboot-g98.img` + `rk3588_spl_loader_v1.21.114.bin`（此前为 `uboot-g98_only-emmc.img`，已改名）。
（3 个 workflow 的 push paths 此前缺 `kdevbuild/` 前缀导致 push 从不触发，已修复并补 board.env 路径。）

### 4. 主线 stable 内核系列（2 个）

| 文件 | 说明 | tags |
|---|---|---|
| `linux-stable.yml` | 仅 image job；push（paths: yml + `kdevbuild/linux_stable_image.sh` + `kdevbuild/board.env`）+ dispatch；内核来自 `rockchip-linux-stable` release `linux_stable_kernel`（如 `Image-7.3.0-rc*-kdev`） | `linux_stable_image` |
| `torvalds_linux.yml` | kernel+image 双 job（纯 dispatch）；clone `torvalds/linux -b master`；补丁内嵌脚本 | `torvalds_linux_kernel` / `torvalds_linux_image` |

### 5. 厂商内核系列（5 个，纯 dispatch，kernel+image 双 job）

| 文件 | 内核 clone 源（分支） | tags（同名 `_kernel`/`_image`） |
|---|---|---|
| `armbian_rk-6.1-rkr5.1.yml` | `armbian/linux-rockchip`（rk-6.1-rkr5.1）；补丁目录 `armbian_rk-6.1-rkr5.1/` | `armbian_rk-6.1-rkr5.1_kernel` / `_image` |
| `radxa_linux-6.1-stan-rkr5.1.yml` | `radxa/kernel`（linux-6.1-stan-rkr5.1）；补丁内嵌 | `radxa_linux-6.1-stan-rkr5.1_kernel` / `_image` |
| `friendlyarm_nanopi6-v6.1.y.yml` | `friendlyarm/kernel-rockchip`（nanopi6-v6.1.y）；补丁内嵌 | `friendlyarm_nanopi6-v6.1.y_kernel` / `_image` |
| `lubancat_lbc-develop-6.1.yml` | `LubanCat/kernel`（lbc-develop-6.1）；补丁内嵌 | `lubancat_lbc-develop-6.1_kernel` / `_image` |
| `orangepi-xunlong_orange-pi-6.1-rk35xx.yml` | `orangepi-xunlong/linux-orangepi`（orange-pi-6.1-rk35xx）；补丁内嵌 | `orangepi-xunlong_orange-pi-6.1-rk35xx_kernel` / `_image` |

### 6. recovery 系列（2 个，push 触发，SPI 单路）

| 文件 | 构建脚本 | 产物 | release tag |
|---|---|---|---|
| `recovery_uboot2017.yml` | `recovery_uboot2017/kdev-build.sh`（U-Boot bsp v2017.09） | `G98-Recovery.zip`、`spi_full_disk.img`（+时间戳副本） | `spi_recovery` |
| `recovery_uboot2026.yml` | `recovery_uboot2026/kdev-build.sh`（U-Boot v2026.10） | 同上 | `spi_recovery_uboot2026` |

- 触发：push（master，paths: yml + `recovery_uboot20xx/**` + `kdevbuild/board.env`）+ 双 dispatch；`ACTIONS_STEP_DEBUG: true`；额外 apt 安装 `device-tree-compiler zip u-boot-tools`
- `removeArtifacts: true`：旧名资产（`G98-Recovery_ONLY-*` 等）下次构建自动清除
- 旧 `emmc_recovery` / `emmc_recovery_uboot2026` tag 已不上传（建议手动删除对应 release）
- `G98-Recovery.zip` 内含 `RKDevTool_Release_v3.37` + `config.cfg`（UTF-16LE 二进制，内嵌 loader/uboot/recovery 三个 img 文件名，改名时需字节级补丁）；`spi_full_disk.img` 为全盘镜像从 `0x00000000` 写入
- 脚本 source `../kdevbuild/board.env`；2017 版下载经 `jiashu.1win.eu.org` 加速前缀，2026 版直连

## 二、子仓库 workflows（12 个，模式B：源码预置型）

本地目录命名规则：`github_<仓库名>_<分支名>.git`（GitHub 仓库统一 `rockchip-*` 命名）。workflow 位于各自 `.github/workflows/`。
**模式B**：适配分支本身即打好补丁的内核源码（含 defconfig/dts），checkout → 装依赖 → `sudo ./kdev-build.sh` → 上传 Release，**无 clone/git am/LVM/docker**。push 分支触发 + 双 dispatch。
各子仓 `kdev-build.sh` 顶部有「板级变量区」（换板逐仓修改）。

| 本地目录 | GitHub 仓库 | workflow 文件 | 分支 | release tag(s) | 备注 |
|---|---|---|---|---|---|
| `github_rockchip-uboot_bdy-g98.git/` | rockchip-uboot | `bdy-g98-only-spi.yml` | `bdy-g98-only-spi` | `bdy-g98-only-spi-uboot` | **弃用归档**：BSP v2017.09 孤儿仓，tag 404 无消费方，勿动 |
| `github_rockchip-uboot-mainline_bdy-g98.git/` | rockchip-uboot-mainline | `bdy-g98-uboot-build.yml` | `bdy-g98` | `bdy-g98-uboot` | 主线 U-Boot：rkbin BL31 v1.54 + DDR TPL v1.21 → `bdy-g98-rk3588_defconfig` → `u-boot-rockchip-spi.bin` `dd skip=64` 切出 **`uboot-g98.img` 单路**（+时间戳）+ `rk3588_spl_loader_v1.21.114.bin`（+时间戳）；overlay `bdy-g98/`（原 only-spi/）；dts model "BDY G98"（BYD 笔误已修）；4 发行版镜像脚本与 recovery_uboot2026 依赖此 tag；`removeArtifacts: true` |
| `github_rockchip-ophub-linux-6.18.y_bdy-g98-recovery.git/` | rockchip-ophub-linux-6.18.y | `bdy-g98-recovery.yml` | `bdy-g98-recovery` | `bdy-g98-recovery` | 编译 ophub 6.18 内核 → 27MB ext4 `recovery.img`（dtb + kernel-uImage.lzma + rkdev_arm64）→ **`recovery-g98.img` 单路**（+时间戳）；dts 唯一 `rk3588-bdy-g98.dts`（SPI 内容，model "BDY G98"；`-oc` 超频变体 include 之）；`removeArtifacts: true`；旧 tag `bdy-g98-recovery-spi` 废弃 |
| `github_rockchip-linux-stable_bdy-g98.git/` | rockchip-linux-stable | `bdy_g98.yml` | `bdy-g98` | `linux_stable_kernel` | 主仓 linux-stable 镜像数据源（如 Image-7.3.0-rc*-kdev） |
| `github_rockchip-openanolis_bdy-g98.git/` | rockchip-openanolis | `oa_devel-6.6.yml` | `bdy-g98` | `bdy-g98_devel-6.6` | 6.6.102-kdev；主仓 openanolis 镜像脚本已改用此 tag（此前借用 opencloudos） |
| `github_rockchip-openeuler_bdy-g98.git/` | rockchip-openeuler | `openeuler_olk6.6.yml` | `bdy-g98` | `OpenEuler_OLK6.6` | 产物 Image-6.6.0-kdev 等 |
| `github_rockchip-opencloudos_bdy-g98.git/` | rockchip-opencloudos | `oc_linux-6.6_devel.yml` | `bdy-g98` | `OpenCloudOS_linux-6.6` | 产物 Image-6.6.119-kdev 等 |
| `github_rockchip-edk2_bdy-g98.git/` | rockchip-edk2 | `bdy-g98.yml` | `bdy-g98` | `bdy-g98-edk2-uefi` | UEFI 固件；产物 `BDY_G98_UEFI.img`（变量区 `UEFI_IMG`） |
| `github_rockchip-khadas-android12_bdy-g98.git/` | rockchip-khadas-android12 | `bdy-g98-android12.yml` | `bdy-g98` | `bdy_g98_uboot`、`bdy_g98_kernel`、`bdy_g98_android12` | dispatch `build_target`: all/uboot/kernel/android；android 产物 **`BDY-G98-Android12.img`**（+时间戳；Anadoid 笔误与 only-emmc 后缀已修）；⚠️ 实验性（kernel 标注无法引导），update.img 语义面向 eMMC 焊接配置 |
| `github_rockchip-khadas-android13_bdy-g98.git/` | rockchip-khadas-android13 | `bdy-g98-android13.yml` | `bdy-g98` | 同上（android13） | 同上（`BDY-G98-Android13.img`） |
| `github_rockchip-khadas-android14_bdy-g98.git/` | rockchip-khadas-android14 | `bdy-g98-android14.yml` | `bdy-g98` | 同上（android14） | 同上（`BDY-G98-Android14.img`） |
| `secret/github_BDY_G98_RK3588-uboot_kdev.git/` | rockchip-uboot-2017（旧名 BDY_G98_RK3588-uboot） | `g98-uboot.yml` | `kdev` | `bdy-g98-uboot` | BSP v2017.09：`./make.sh rk3588` + `./make.sh loader` → `dd bs=2M count=1` 切出 **`uboot-g98.img` 单路** + `rk3588_spl_loader_v1.21.114.bin`；模式A 13 个 kernel 脚本与 recovery_uboot2017 的实际 uboot 源；overlay `bdy-g98/`（原 only-spi/）；`removeArtifacts: true`；⚠️ 本地克隆原 WIP 已 stash（`pre-refactor WIP backup (SPI 单路化前)`）、已 ff 到远端最新，改造完成待用户 commit/push |

子仓 kernel 系 workflow 通用步骤：Checkout Source → Show environment → Install build dependency（apt 全套交叉工具链）→ Run Kernel Build（`sudo ./kdev-build.sh`）→ List build output（md5/sha256）→ Upload Kernel to Release（`ncipollo/release-action`）。
子仓 `kdev-build.sh`（内核版，279 行）：变量区（`BOARD_DEFCONFIG`/`BOARD_DTB`/`KERNEL_SRC_DIR`）→ `make ${BOARD_DEFCONFIG}` → 校验 `-kdev` 后缀 → dtb/Image/modules/modules_install(kos)/headers_install → 收集 `release/`（Image-<KVER>、rk3588-bdy-g98.dtb、config/System.map、kos、kernel-debuginfo、kernel-headers）→ kernel-devel 包（fixdep/modpost 交叉编译为 arm64）→ 打包。

android 系列 workflow 结构：单 job 按 `build_target` 分步执行 `./kdev-build-uboot.sh`（uboot）、`./kdev-build-kernel.sh`（kernel）、`sudo ./build-update.sh`（android update.img 整包），三类产物分别上传各自 tag。

## 三、通用 workflow 结构模板（根仓 kernel/image 系列）

```yaml
name: <name>
on:
  repository_dispatch:
  workflow_dispatch:
    inputs:
      build_type: { description: 构建类型, default: kernel, type: choice, options: [image, kernel] }
env: { TZ: Asia/Shanghai }
jobs:
  build-kernel:
    if: ${{ github.event.inputs.build_type == 'kernel' }}
    runs-on: ubuntu-22.04
    steps:
      - uses: actions/checkout@v4
      - name: Show environment            # nproc/uname/df/meminfo
      - name: Create simulated physical disk   # 见下
      - name: Run Kernel Build in Ubuntu 22.04 container
        working-directory: /builder
        run: |
          sudo /bin/cp -a ${{ github.workspace }}/* .
          sudo docker run --rm --privileged --cap-add SYS_ADMIN \
            -v /dev:/dev -v /builder:/workspace -w /workspace \
            ubuntu:22.04 bash -c "chmod +x /workspace/kdevbuild/<name>_kernel.sh; /workspace/kdevbuild/<name>_kernel.sh"
      - name: List build output           # ls + md5sum /builder/release/*
      - uses: ncipollo/release-action@main
        with: { tag: <name>_kernel, artifacts: /builder/release/*, allowUpdates: true, replacesArtifacts: true, token: ${{ secrets.GITHUB_TOKEN }} }
  build-image:
    if: ${{ github.event.inputs.build_type == 'image' }}
    strategy: { fail-fast: false, matrix: { include: [ {set_vendor: ..., set_rootfs: ...} × 118 ] } }
    # docker run 额外传 -e set_vendor -e set_rootfs；release tag <name>_image
```

**Create simulated physical disk**（解决 GitHub runner 磁盘不足的核心技巧）：
```bash
mnt_size=$(df -h /mnt 可用GB - 1); root_size=$(df -h / 可用GB - 4)
truncate -s ${mnt_size}G /mnt/mnt.img; truncate -s ${root_size}G /root.img
losetup /dev/loop6 /mnt/mnt.img; losetup /dev/loop7 /root.img
pvcreate loop6 loop7; vgcreate github; lvcreate -n runner -l 100%FREE; mkfs.xfs
mount /dev/github/runner /builder; chown runner.runner /builder
```

脚本内 board.env 可用性：docker 挂载 `/builder` 为 `/workspace` 且整仓已 cp，脚本位于 `/workspace/kdevbuild/` → `source "$(dirname "$0")/board.env"` 可用；recovery workflow cd 进 `recovery_uboot20xx/` → source `../kdevbuild/board.env`。

## 四、github-actions MCP 操作指引

已接入 `github-actions` MCP（Code Mode 内 `tools["github-actions"].*`）：
- 触发构建：`trigger_workflow({ owner: "yifengyou", repo: "BDY_G98_RK3588", workflow_id: "<yml文件名>", ref: "master", inputs: { build_type: "kernel"|"image" } })`
- 查运行：`list_workflows` / `list_runs` / `get_run` / `get_run_logs` / `list_artifacts`
- 重跑/取消：`rerun_workflow` / `rerun_failed_jobs` / `cancel_run`

## 五、遗留事项（线上手动操作）

- 手动删除 root 仓 release：`emmc_recovery`、`emmc_recovery_uboot2026`（workflow 已不上传）
- 各 release 旧名资产（`uboot-g98_only-*`、`recovery-g98_only-*`、`BDY_G98_UBOOT.zip`、`G98-Recovery_ONLY-*`、`BDY-G98-Anadoid*` 等）：对应 workflow 下次构建时 `removeArtifacts: true` 自动清除，或手动删
- `ophub_6.1.y/` 补丁目录缺失（触发 6.1.y kernel 构建会失败）
- official_5.10.66 kernel 恢复：仓库 Variables 配 `OFFICIAL_KERNEL_REPO=<新内核源>`
