#!/bin/bash

# 下载项目依赖到本地（用于离线构建）

set -e

# 代理设置
export https_proxy="http://localhost:10808/"
export http_proxy="http://localhost:10808/"

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

DEPS_DIR="deps"

echo "====================================="
echo "    下载项目依赖"
echo "====================================="

# 创建依赖目录
mkdir -p "${DEPS_DIR}"

# 下载 Livox-SDK2
if [ -d "${DEPS_DIR}/Livox-SDK2" ]; then
    echo -e "${YELLOW}Livox-SDK2 已存在，跳过下载${NC}"
else
    echo "下载 Livox-SDK2..."
    git clone --depth 1 https://github.com/Livox-SDK/Livox-SDK2.git "${DEPS_DIR}/Livox-SDK2"
    echo -e "${GREEN}✓ Livox-SDK2 下载完成${NC}"
fi

# 下载 Sophus（需要完整历史以切换到指定 commit）
if [ -d "${DEPS_DIR}/Sophus" ]; then
    echo -e "${YELLOW}Sophus 已存在，跳过下载${NC}"
else
    echo "下载 Sophus..."
    git clone https://github.com/strasdat/Sophus.git "${DEPS_DIR}/Sophus"
    cd "${DEPS_DIR}/Sophus"
    git checkout a621ff
    cd ../..
    echo -e "${GREEN}✓ Sophus 下载完成${NC}"
fi

# 下载 livox_ros_driver
if [ -d "${DEPS_DIR}/livox_ros_driver" ]; then
    echo -e "${YELLOW}livox_ros_driver 已存在，跳过下载${NC}"
else
    echo "下载 livox_ros_driver..."
    git clone --depth 1 https://github.com/Livox-SDK/livox_ros_driver.git "${DEPS_DIR}/livox_ros_driver"
    echo -e "${GREEN}✓ livox_ros_driver 下载完成${NC}"
fi

# 下载 rpg_vikit
if [ -d "${DEPS_DIR}/rpg_vikit" ]; then
    echo -e "${YELLOW}rpg_vikit 已存在，跳过下载${NC}"
else
    echo "下载 rpg_vikit..."
    git clone --depth 1 https://github.com/xuankuzcr/rpg_vikit.git "${DEPS_DIR}/rpg_vikit"
    echo -e "${GREEN}✓ rpg_vikit 下载完成${NC}"
fi

# 下载 FAST_LIO
if [ -d "${DEPS_DIR}/FAST_LIO" ]; then
    echo -e "${YELLOW}FAST_LIO 已存在，跳过下载${NC}"
else
    echo "下载 FAST_LIO..."
    git clone --depth 1 --recurse-submodules https://github.com/hku-mars/FAST_LIO.git "${DEPS_DIR}/FAST_LIO"
    echo -e "${GREEN}✓ FAST_LIO 下载完成${NC}"
fi

echo ""
echo "====================================="
echo -e "${GREEN}✓ 所有依赖下载完成${NC}"
echo "====================================="
echo "依赖目录: ${DEPS_DIR}/"
echo ""
echo "现在可以运行: docker build -t mid360:latest ."
