#!/bin/bash

# apt-cacher-ng 缓存容器管理脚本
# 用于加速 Docker 构建过程中的 apt 包下载

set -e

CONTAINER_NAME="apt-cacher-ng"
IMAGE_NAME="sameersbn/apt-cacher-ng"
CACHE_VOLUME="apt-cache-data"
HOST_PORT="3142"

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# 显示帮助信息
show_help() {
    echo "apt-cacher-ng 缓存容器管理脚本"
    echo ""
    echo "用法: $0 [命令]"
    echo ""
    echo "命令:"
    echo "  start       启动 apt 缓存容器（默认）"
    echo "  stop        停止 apt 缓存容器"
    echo "  restart     重启 apt 缓存容器"
    echo "  status      查看缓存容器状态"
    echo "  logs        查看缓存容器日志"
    echo "  stats       查看缓存统计信息"
    echo "  clean       清理缓存数据"
    echo "  remove      停止并删除缓存容器"
    echo "  help        显示帮助信息"
    echo ""
    echo "示例:"
    echo "  $0 start              # 启动缓存容器"
    echo "  $0 stats              # 查看缓存统计"
    echo "  docker build --build-arg APT_PROXY=http://host.docker.internal:3142 -t mid360 ."
}

# 检查容器是否已存在
check_container() {
    docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"
}

# 检查容器是否正在运行
is_running() {
    docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"
}

# 启动缓存容器
do_start() {
    if is_running; then
        echo -e "${GREEN}apt 缓存容器已在运行${NC}"
        echo "代理地址: http://host.docker.internal:${HOST_PORT}"
        echo "Web 界面: http://localhost:${HOST_PORT}"
        return 0
    fi

    if check_container; then
        echo "启动已存在的 apt 缓存容器..."
        docker start "${CONTAINER_NAME}"
    else
        echo "创建并启动 apt 缓存容器..."
        docker run -d \
            --name "${CONTAINER_NAME}" \
            --restart always \
            -v "${CACHE_VOLUME}":/var/cache/apt-cacher-ng \
            -p "${HOST_PORT}:3142" \
            "${IMAGE_NAME}"
        echo -e "${GREEN}apt 缓存容器已启动${NC}"
    fi

    echo ""
    echo "====================================="
    echo -e "${GREEN}✓ apt 缓存服务已就绪${NC}"
    echo "====================================="
    echo "代理地址: http://host.docker.internal:${HOST_PORT}"
    echo "Web 界面: http://localhost:${HOST_PORT}"
    echo ""
    echo "使用方式:"
    echo "  1. 命令行: docker build --build-arg APT_PROXY=http://host.docker.internal:${HOST_PORT} -t mid360 ."
    echo "  2. run.sh: APT_PROXY=http://host.docker.internal:${HOST_PORT} ./run.sh build"
}

# 停止缓存容器
do_stop() {
    if ! is_running; then
        echo -e "${YELLOW}apt 缓存容器未在运行${NC}"
        return 0
    fi
    
    echo "停止 apt 缓存容器..."
    docker stop "${CONTAINER_NAME}"
    echo -e "${GREEN}✓ 已停止${NC}"
}

# 重启缓存容器
do_restart() {
    do_stop
    sleep 2
    do_start
}

# 查看状态
do_status() {
    echo "====================================="
    echo "      apt 缓存容器状态"
    echo "====================================="
    
    if ! check_container; then
        echo -e "${RED}✗ 容器不存在${NC}"
        return 1
    fi

    if is_running; then
        echo -e "状态: ${GREEN}运行中${NC}"
        echo "代理地址: http://host.docker.internal:${HOST_PORT}"
        echo "Web 界面: http://localhost:${HOST_PORT}"
        echo ""
        echo "容器信息:"
        docker ps --filter "name=${CONTAINER_NAME}" --format "  容器ID: {{.ID}}\n  镜像: {{.Image}}\n  端口: {{.Ports}}\n  启动时间: {{.RunningFor}}"
    else
        echo -e "状态: ${YELLOW}已停止${NC}"
        echo "使用 '$0 start' 启动容器"
    fi
}

# 查看日志
do_logs() {
    if ! check_container; then
        echo -e "${RED}容器不存在${NC}"
        return 1
    fi
    
    docker logs "$@" "${CONTAINER_NAME}"
}

# 查看统计信息
do_stats() {
    echo "====================================="
    echo "      apt 缓存统计信息"
    echo "====================================="
    
    if ! is_running; then
        echo -e "${YELLOW}容器未运行${NC}"
        return 1
    fi

    echo "缓存磁盘使用:"
    docker exec "${CONTAINER_NAME}" du -sh /var/cache/apt-cacher-ng 2>/dev/null || echo "  无法获取"
    
    echo ""
    echo "Web 统计界面: http://localhost:${HOST_PORT}"
    echo ""
    echo "常用操作:"
    echo "  查看缓存包列表: curl -s http://localhost:${HOST_PORT}/acng-report.html | grep -i 'cache size'"
}

# 清理缓存
do_clean() {
    echo "====================================="
    echo "      清理 apt 缓存"
    echo "====================================="
    
    if is_running; then
        echo "正在清理过期缓存..."
        docker exec "${CONTAINER_NAME}" /etc/cron.daily/apt-cacher-ng
        echo -e "${GREEN}✓ 清理完成${NC}"
    else
        echo -e "${YELLOW}容器未运行，无法清理${NC}"
        return 1
    fi
    
    echo ""
    echo "如需完全清空缓存，执行:"
    echo "  docker volume rm ${CACHE_VOLUME}"
    echo "  $0 start  # 重新启动"
}

# 删除容器
do_remove() {
    echo "====================================="
    echo "      删除 apt 缓存容器"
    echo "====================================="
    
    if check_container; then
        echo "停止并删除容器..."
        docker rm -f "${CONTAINER_NAME}"
        echo -e "${GREEN}✓ 容器已删除${NC}"
    else
        echo -e "${YELLOW}容器不存在${NC}"
    fi
    
    read -p "是否同时删除缓存数据卷? [y/N] " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        docker volume rm -f "${CACHE_VOLUME}" 2>/dev/null && echo -e "${GREEN}✓ 缓存数据已删除${NC}" || echo "无缓存数据"
    fi
}

# 主程序
case "${1:-start}" in
    start)
        do_start
        ;;
    stop)
        do_stop
        ;;
    restart)
        do_restart
        ;;
    status)
        do_status
        ;;
    logs)
        shift
        do_logs "$@"
        ;;
    stats)
        do_stats
        ;;
    clean)
        do_clean
        ;;
    remove)
        do_remove
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        echo -e "${RED}未知选项: $1${NC}"
        show_help
        exit 1
        ;;
esac
