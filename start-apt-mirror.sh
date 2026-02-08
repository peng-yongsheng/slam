#!/bin/bash
#
# APT Mirror 服务启动脚本
# 提供本地 Ubuntu/ROS 软件包镜像
#

set -e

# 镜像存储路径（修改为你有足够空间的目录）
MIRROR_PATH="${APT_MIRROR_PATH:-/Volumes/Data/apt-mirror}"

# 创建存储目录
mkdir -p "$MIRROR_PATH"

echo "============================================"
echo "APT Mirror 服务"
echo "============================================"
echo ""
echo "存储路径: $MIRROR_PATH"
echo "所需空间: 约 50-100GB"
echo ""

# 检查磁盘空间
AVAILABLE=$(df -h "$MIRROR_PATH" | awk 'NR==2 {print $4}' | sed 's/Gi//')
echo "可用空间: ${AVAILABLE}GB"

if [[ "$AVAILABLE" < "50" ]]; then
    echo "⚠️  警告: 可用空间不足 50GB，可能无法完整镜像"
    echo "建议挂载外部磁盘或修改 APT_MIRROR_PATH"
    echo ""
fi

echo "操作选择:"
echo "1) 首次同步 - 下载完整镜像（耗时数小时）"
echo "2) 更新同步 - 增量更新镜像"
echo "3) 仅启动服务 - 如果已有镜像数据"
echo "4) 停止服务"
echo ""
read -p "请选择 [1-4]: " choice

case $choice in
    1)
        echo ""
        echo "开始首次同步..."
        echo "这将下载约 50-100GB 数据，耗时数小时"
        echo "按 Ctrl+C 取消，或按回车继续..."
        read
        
        # 使用自定义镜像列表进行同步
        docker-compose -f docker-compose.apt-mirror.yml run --rm apt-mirror
        
        echo ""
        echo "同步完成，启动 nginx 服务..."
        docker-compose -f docker-compose.apt-mirror.yml up -d apt-server
        ;;
        
    2)
        echo ""
        echo "开始增量更新..."
        docker-compose -f docker-compose.apt-mirror.yml run --rm apt-mirror
        echo "更新完成"
        ;;
        
    3)
        echo ""
        echo "启动 nginx 服务..."
        docker-compose -f docker-compose.apt-mirror.yml up -d apt-server
        ;;
        
    4)
        echo ""
        echo "停止服务..."
        docker-compose -f docker-compose.apt-mirror.yml down
        ;;
        
    *)
        echo "无效选择"
        exit 1
        ;;
esac

echo ""
echo "============================================"
echo "服务状态:"
docker-compose -f docker-compose.apt-mirror.yml ps 2>/dev/null || true
echo ""
echo "镜像地址: http://localhost:8080"
echo "Docker 使用: http://host.docker.internal:8080"
echo "============================================"
