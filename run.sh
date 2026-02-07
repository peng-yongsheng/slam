#!/bin/bash

# Livox Mid-360 + FAST-LIO + Foxglove Bridge 启动脚本

set -e

IMAGE_NAME="slam:latest"
CONTAINER_NAME="slam"
FOXGLOVE_PORT="8765"

# 显示帮助信息
show_help() {
    echo "用法: $0 [选项]"
    echo ""
    echo "选项:"
    echo "  start       启动容器 (默认)"
    echo "  stop        停止容器"
    echo "  restart     重启容器"
    echo "  shell       进入容器 Shell"
    echo "  logs        查看容器日志"
    echo "  build       重新构建镜像"
    echo "  clean       停止并删除容器"
    echo "  help        显示帮助信息"
    echo ""
    echo "示例:"
    echo "  $0 start      # 启动容器"
    echo "  $0 shell      # 进入容器"
    echo "  $0 logs -f    # 实时查看日志"
}

# 检查镜像是否存在
check_image() {
    if ! docker image inspect "$IMAGE_NAME" > /dev/null 2>&1; then
        echo "镜像 $IMAGE_NAME 不存在，开始构建..."
        docker build -t "$IMAGE_NAME" .
    fi
}

# 启动容器
do_start() {
    check_image
    
    # 检查容器是否已存在
    if docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
        echo "容器 $CONTAINER_NAME 已存在，尝试启动..."
        docker start "$CONTAINER_NAME"
    else
        echo "创建并启动容器 $CONTAINER_NAME..."
        docker run -d \
            --name "$CONTAINER_NAME" \
            --hostname slam \
            -p "$FOXGLOVE_PORT:$FOXGLOVE_PORT" \
            -p 56101:56101/udp \
            -p 56201:56201/udp \
            -p 56301:56301/udp \
            -p 56401:56401/udp \
            --restart unless-stopped \
            -v "$(pwd)/MID360_config.json:/root/lio_ws/src/livox_ros_driver2/config/MID360_config.json:ro" \
            "$IMAGE_NAME"
    fi
    
    echo ""
    echo "容器已启动！（使用 host 网络模式）"
    echo "Foxglove Bridge 地址: ws://localhost:$FOXGLOVE_PORT"
    echo ""
    echo "常用命令:"
    echo "  查看日志: $0 logs"
    echo "  进入容器: $0 shell"
    echo "  停止容器: $0 stop"
}

# 停止容器
do_stop() {
    echo "停止容器 $CONTAINER_NAME..."
    docker stop "$CONTAINER_NAME" 2>/dev/null || echo "容器未运行"
}

# 重启容器
do_restart() {
    do_stop
    sleep 1
    do_start
}

# 进入容器 Shell
do_shell() {
    docker exec -it "$CONTAINER_NAME" /bin/bash
}

# 查看日志
do_logs() {
    docker logs "$@" "$CONTAINER_NAME"
}

# 重新构建镜像
do_build() {
    echo "构建镜像 $IMAGE_NAME..."
    if [ -n "$APT_PROXY" ]; then
        echo "使用 apt 代理: $APT_PROXY"
        docker build --build-arg APT_PROXY="$APT_PROXY" -t "$IMAGE_NAME" .
    else
        docker build -t "$IMAGE_NAME" .
    fi
    echo "镜像构建完成！"
}

# 清理容器
do_clean() {
    echo "停止并删除容器 $CONTAINER_NAME..."
    docker rm -f "$CONTAINER_NAME" 2>/dev/null || echo "容器不存在"
    echo "清理完成"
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
    shell)
        do_shell
        ;;
    logs)
        shift
        do_logs "$@"
        ;;
    build)
        do_build
        ;;
    clean)
        do_clean
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        echo "未知选项: $1"
        show_help
        exit 1
        ;;
esac
