# 彼度云 BDY-G98(BDY-Z98)

![](./images/49007261450600.png)

![](./images/766241268200.png)

![](./images/1350178069500.png)

## 目录

* [硬件规格](docs/硬件规格.md)
* [固件列表](docs/固件列表.md)
* [刷机指引](docs/刷机指引.md)
  * [ophub armbian](docs/刷机指引/ophub_armbian.md)
  * [ophub 飞牛](docs/刷机指引/ophub_fnos.md)
  * [ophub openwrt](docs/刷机指引/ophub_openwrt.md)
  * [原厂wayos](docs/刷机指引/原厂wayos.md)
  * [Recovery固件刷写（SPI）](docs/刷机指引/recovery.md)
  * [android12固件](docs/刷机指引/android12.md)
  * [android13固件](docs/刷机指引/android13.md)
  * [android14固件](docs/刷机指引/android14.md)
* [适配记录](docs/适配记录.md)
  * [uboot v2017](docs/适配记录/uboot2017.md)
  * [uboot v2026](docs/适配记录/uboot2026.md)
  * [recovery](docs/适配记录/recovery.md)
  * [rkdeveloptool](docs/适配记录/rkdeveloptool.md)
  * [kernel](docs/适配记录/kernel.md)
  * [android12适配](docs/适配记录/android/android12.md)
  * [android13适配](docs/适配记录/android/android13.md)
  * [android14适配](docs/适配记录/android/android14.md)
  * [edk2 uefi适配](docs/适配记录/edk2_uefi.md)
* [外壳机箱](docs/外壳机箱.md)
* [需求清单](docs/需求清单.md)


## 换板适配（board.env 单点配置）

整套构建系统的板级参数集中在 [kdevbuild/board.env](kdevbuild/board.env)：板标识、defconfig/dtb、分区 UUID、串口控制台，以及 U-Boot / Recovery / 各发行版内核子仓的供应链坐标。换板时先改它，再按下表补齐少量改动：

| 改动点 | 说明 |
| :-- | :-- |
| `kdevbuild/board.env` | 板标识与供应链坐标（核心单点） |
| `README.md` | 标题与参数规格表 |
| 各子仓 `kdev-build.sh` | 顶部「板级变量区」（fork 改名后逐仓修改） |
| `recovery_uboot{2017,2026}/` | `spi_full_disk.img` 底盘与 `recovery/` RKDevTool 模板目录 |
| `docs/` | `刷机指引/recovery.md`、`固件列表.md` 下载链接 |
| `.github/workflows/` | recovery 固件 release tag 与产物名（`recovery_uboot*.yml`） |

> 本板出厂标配 SPI Nor Flash 启动（32MB）。SPI 与 eMMC 引脚互斥、物理上二选一，固件仅提供 SPI 单路（原 EMMC 测试固件已下线）。


## 参数规格

| 项目 | 参数说明 |
|------|----------|
| CPU型号 | **RK3588**（瑞芯微八核ARM SoC） |
| 架构 | 八核 ARM Cortex-A76（+四核Cortex-A55，典型RK3588配置） |
| 主频 | 2.4 GHz（A76大核） |
| 双核GPU | 算力6T（指 Mali-G610 MP4 GPU，标称AI算力约6 TOPS INT8） |
| 内存 | **DDR4 16GB**（板载，不可扩展） |
| 无线规格 | —（无内置Wi-Fi模块） |
| 硬盘接口 | NVMe×2（PCIE3.0*2） + SATA×1 |
| RJ45电口数 | 10个网口：<br>• 2.5G网口 ×2<br>• 千兆网口 ×8 |
| USB口数 | USB3.0*2 |
| AC/DC接口 | 220V交流输入 + DC-IN直流输入（双供电冗余设计） |


## 相关链接

* 官方介绍: <https://aibidu.com/?m=home&c=View&a=index&aid=579>
* ophub适配申请：<https://github.com/ophub/fnnas/issues/606>
* g18交流贴：<https://github.com/ophub/amlogic-s9xxx-openwrt/issues/845>


## maskrom短接点、TTL、硬盘电源

- maskrom短接点：

主板背面位置

![](./images/4911583855300.png)

- debug调试口

主板正面，有丝印

![](./images/4918530057200.png)

- 硬盘电源连接线

**务必注意线序！颜色顺序基本是正确的，严格按照颜色对应连接。**
**已有一个三星 2.5 寸 SSD 因线序接反被 12V 击穿烧毁，此为实测血泪教训**

![](./images/4930994372300.png)


## 内核适配进度

| 仓库地址 | 分支 | 适配进度 | 备注 |
| :--- | :--- | :--- | :--- |
| `https://github.com/ophub/linux-6.18.y.git` | `ophub_6.18.y` | ✅ 已完成 | 初步完成 |
| `https://github.com/rockchip-linux/kernel.git` | `develop-6.1` | ✅ 已完成 | 初步完成 |
| `https://github.com/rockchip-linux/kernel.git` | `develop-6.6` | ✅ 已完成 | 初步完成 |
| `https://mirrors.cernet.edu.cn/linux-stable.git` | `master` | ✅ 已完成 | 初步完成 |
| `https://atomgit.com/openeuler/kernel` | `OLK-6.6` | ✅ 已完成 | 初步完成 |
| `https://gitee.com/OpenCloudOS/OpenCloudOS-Kernel` | `linux-6.6` | ✅ 已完成 | 初步完成 |
| `https://gitee.com/anolis/cloud-kernel` | `devel-6.6` | ✅ 已完成 | 初步完成 |


| 仓库地址 | 分支 | 适配进度 | 备注 |
| :--- | :--- | :--- | :--- |
| `https://github.com/ophub/ophub_6.1.y` | `master` | 🔄 进行中 | 适配中 |
| `https://github.com/ophub/ophub_6.6.y` | `master` | 🔄 进行中 | 适配中 |
| `https://github.com/ophub/ophub_6.12.y` | `master` | 🔄 进行中 | 适配中 |
| `https://github.com/ophub/linux-6.1.y-rockchip` | `linux-6.1.y-rockchip` | 🔄 进行中 | 适配中 |

---

## 免责申明

- 本仓库所提供的内容均基于公开、合法渠道整理，仅供用户参考与学习之用。
- 严格遵守国家相关法律法规，尊重并保护个人隐私及知识产权。
- 如您认为相关内容涉及您的隐私、版权或其他合法权益，请及时联系，将依法核实并在必要时予以删除或下架。
- 对于因使用或无法使用本网站/平台内容所引发的任何直接或间接损失，不承担任何法律责任。
- 用户在使用过程中应自行判断信息的适用性，并承担相应风险。


