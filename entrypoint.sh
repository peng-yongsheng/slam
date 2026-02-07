#!/bin/bash
set -e

# 修复主机名解析 - 必须放在第一位
echo "127.0.0.1 slam localhost" > /etc/hosts
echo "127.0.0.1 localhost" >> /etc/hosts
echo "::1 localhost ip6-localhost ip6-loopback" >> /etc/hosts
echo "192.168.3.50 mid360" >> /etc/hosts

# Set ROS network configuration
export ROS_MASTER_URI=http://mid360:11311
export ROS_IP=192.168.65.3
export ROS_HOSTNAME=slam

# Source ROS environment
source /opt/ros/noetic/setup.bash
source /root/lio_ws/devel/setup.bash

echo "====================================="
echo "ROS Network Configuration"
echo "====================================="
echo "ROS_MASTER_URI: $ROS_MASTER_URI (remote)"
echo "ROS_IP: $ROS_IP (local)"
echo "ROS_HOSTNAME: $ROS_HOSTNAME"
echo "====================================="

# 等待远程 ROS Master 可用
echo "Waiting for ROS Master at $ROS_MASTER_URI..."
until rostopic list > /dev/null 2>&1; do
    echo "  Waiting for roscore..."
    sleep 2
done
echo "ROS Master is available!"

echo ""
echo "Available topics:"
rostopic list 2>/dev/null | head -10 || true

# Start foxglove bridge
echo ""
echo "Starting Foxglove Bridge on port 8765..."
/opt/ros/noetic/lib/foxglove_bridge/foxglove_bridge \
    --port=8765 \
    --address=0.0.0.0 \
    --topic_whitelist="['.*']" \
    --param_whitelist="['.*']" \
    --max_update_ms=5000 &
FOXGLOVE_PID=$!

echo "Foxglove Bridge started with PID $FOXGLOVE_PID"

# Handle shutdown gracefully
shutdown() {
    echo "Shutting down..."
    kill $FOXGLOVE_PID 2>/dev/null || true
    exit 0
}

trap shutdown SIGTERM SIGINT

# Keep container running
wait
