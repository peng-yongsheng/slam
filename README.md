# Livox Mid-360 + FAST-LIO + Foxglove Bridge

Docker 化部署 Livox Mid-360 LiDAR 驱动、FAST-LIO SLAM 算法和 Foxglove Bridge，用于实时点云数据采集与可视化。

## 功能特性

- **Livox ROS Driver 2**: Livox Mid-360 LiDAR 驱动
- **FAST-LIO**: 快速 LiDAR 惯性里程计与建图
- **Foxglove Bridge**: WebSocket 桥接，支持 Foxglove Studio 可视化
- **ROS Noetic**: 基于 Ubuntu 20.04 + ROS Noetic

## 文件结构

```
.
├── Dockerfile              # Docker 镜像构建文件
├── entrypoint.sh           # 容器启动脚本
├── run.sh                  # 容器管理脚本
├── download-deps.sh        # 下载依赖脚本
├── start-apt-cache.sh      # apt 缓存容器管理脚本
├── MID360_config.json      # Livox Mid-360 配置文件
├── livox_ros_driver2/      # Livox ROS2 驱动源码
├── deps/                   # 外部依赖（由 download-deps.sh 下载）
│   ├── Livox-SDK2/         # Livox 官方 SDK
│   ├── Sophus/             # Lie 群/代数库
│   ├── livox_ros_driver/   # Livox ROS1 驱动
│   ├── rpg_vikit/          # 视觉工具库
│   └── FAST_LIO/           # FAST-LIO 算法
└── README.md              # 本文件
```

## 快速开始

### 1. 下载依赖

首次构建前，需要下载依赖库到本地：

```bash
./download-deps.sh
```

这会下载以下依赖到 `deps/` 目录：
- `Livox-SDK2/` - Livox 官方 SDK
- `Sophus/` - Lie 群/代数库
- `livox_ros_driver/` - Livox ROS1 驱动
- `rpg_vikit/` - RPG 视觉工具库
- `FAST_LIO/` - FAST-LIO 算法（含子模块）

### 2. 构建镜像

#### 标准构建
```bash
./run.sh build
```

或直接使用 Docker:
```bash
docker build -t slam:latest .
```

#### 使用 apt 代理缓存（加速多次构建）

**步骤 1**: 启动 apt 缓存容器
```bash
./start-apt-cache.sh start
```

**步骤 2**: 构建时使用代理
```bash
./start-apt-cache.sh start              # 启动缓存服务
APT_PROXY=http://host.docker.internal:3142 ./run.sh build
```

**管理缓存容器**:
```bash
./start-apt-cache.sh status             # 查看状态
./start-apt-cache.sh stats              # 查看缓存统计
./start-apt-cache.sh logs -f            # 实时查看日志
./start-apt-cache.sh clean              # 清理过期缓存
./start-apt-cache.sh stop               # 停止缓存服务
./start-apt-cache.sh remove             # 删除容器和缓存
```

**效果**: 首次构建后，后续构建速度提升 **10-50 倍**

### 3. 启动容器

```bash
./run.sh start
```

容器启动后会自动运行:
- `roscore` - ROS 主节点
- `foxglove_bridge` - WebSocket 服务 (端口 8765)

### 4. 连接 Foxglove Studio

1. 打开 [Foxglove Studio](https://studio.foxglove.dev/) 或桌面客户端
2. 选择 "Open Connection"
3. 选择 "Foxglove WebSocket"
4. 输入 URL: `ws://localhost:8765`
5. 点击连接

### 5. 启动 LiDAR 和 SLAM

进入容器执行:
```bash
./run.sh shell

# 在容器内
roslaunch livox_ros_driver2 msg_MID360.launch    # 启动 LiDAR 驱动
roslaunch fast_lio mapping_mid360.launch         # 启动 FAST-LIO
```

## 脚本命令

| 命令 | 说明 |
|------|------|
| `./run.sh start` | 启动容器 |
| `./run.sh stop` | 停止容器 |
| `./run.sh restart` | 重启容器 |
| `./run.sh shell` | 进入容器 Shell |
| `./run.sh logs` | 查看容器日志 |
| `./run.sh logs -f` | 实时查看日志 |
| `./run.sh build` | 重新构建镜像 |
| `./run.sh clean` | 停止并删除容器 |
| `./run.sh help` | 显示帮助 |

## 网络配置

容器使用 **host 网络模式**，便于与主机及其他 ROS 节点通信:

| 端口 | 服务 |
|------|------|
| 8765 | Foxglove WebSocket |
| 11311 | ROS Master |

## 环境变量

| 变量 | 值 | 说明 |
|------|-----|------|
| `ROS_DISTRO` | noetic | ROS 版本 |
| `LIVOX_WS` | /root/livox_ws | Livox 工作空间 |
| `LIO_WS` | /root/lio_ws | SLAM 工作空间 |

## 手动运行 Docker

如果不想使用 `run.sh`:

```bash
# 启动容器
docker run -d \
    --name slam \
    --hostname slam \
    --restart unless-stopped \
    -p 8765:8765 \
    -v $(pwd)/MID360_config.json:/root/lio_ws/src/livox_ros_driver2/config/MID360_config.json:ro \
    slam:latest

# 进入容器
docker exec -it slam /bin/bash
```

## 配置 LiDAR

编辑 `MID360_config.json` 修改 LiDAR 参数:

```json
{
    "lidar_ip": "192.168.1.12",
    "host_ip": "192.168.1.5",
    "host_net_port": 63750,
    "lidar_net_port": 59009
}
```

## 依赖

- Docker
- Docker Compose (可选)
- [Foxglove Studio](https://foxglove.dev/download)

## 参考

- [Livox ROS Driver 2](https://github.com/Livox-SDK/livox_ros_driver2)
- [FAST-LIO](https://github.com/hku-mars/FAST_LIO)
- [Foxglove Bridge](https://github.com/foxglove/ros-foxglove-bridge)
