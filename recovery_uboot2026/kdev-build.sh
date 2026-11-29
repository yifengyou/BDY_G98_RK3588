#!/bin/bash

set -xe

# 板级单点配置：换板适配请改 kdevbuild/board.env（详见 README「换板适配」）
source "$(dirname "$0")/../kdevbuild/board.env"

WORKDIR=`pwd`
TIMESTAMP=$(date +%Y%m%d)

# clean
rm -rf output
mkdir output

# SPI 单路（出厂标配 SPI Nor Flash；SPI 与 eMMC 引脚互斥，不提供 eMMC 固件）
cd ${WORKDIR}/recovery
rm -f ${BOARD_UBOOT_MAINLINE_IMG} ${BOARD_RECOVERY_IMG} ${BOARD_UBOOT_MAINLINE_LOADER}
wget -c ${BOARD_GH}/${BOARD_UBOOT_MAINLINE_REPO}/releases/download/${BOARD_UBOOT_MAINLINE_TAG}/${BOARD_UBOOT_MAINLINE_LOADER}
wget -c ${BOARD_GH}/${BOARD_UBOOT_MAINLINE_REPO}/releases/download/${BOARD_UBOOT_MAINLINE_TAG}/${BOARD_UBOOT_MAINLINE_IMG}
wget -c ${BOARD_GH}/${BOARD_RECOVERY_REPO}/releases/download/${BOARD_RECOVERY_TAG}/${BOARD_RECOVERY_IMG}

zip -r ${WORKDIR}/output/${BOARD_RECOVERY_ZIP} ./*
cp -a ${WORKDIR}/output/${BOARD_RECOVERY_ZIP} ${WORKDIR}/output/${BOARD_CODE}-Recovery_${TIMESTAMP}.zip

cp ${WORKDIR}/spi_full_disk.img ${WORKDIR}/output/spi_full_disk.img
dd if=${BOARD_UBOOT_MAINLINE_IMG} of=${WORKDIR}/output/spi_full_disk.img bs=512 seek=64 conv=notrunc
dd if=${BOARD_RECOVERY_IMG} of=${WORKDIR}/output/spi_full_disk.img bs=512 seek=8192 conv=notrunc
cp -a ${WORKDIR}/output/spi_full_disk.img ${WORKDIR}/output/spi_full_disk_${TIMESTAMP}.img

echo "All done!"
