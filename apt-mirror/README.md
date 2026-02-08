# APT Mirror 本地镜像服务

## 简介

本地 APT 镜像服务器，用于加速 Docker 构建和局域网内多台机器的软件包安装。

## 存储需求

| 镜像内容 | 预估大小 |
|---------|---------|
| Ubuntu 20.04 (amd64) | ~30GB |
| Ubuntu Ports (arm64) | ~20GB |
| ROS Noetic | ~15GB |
| **总计** | **~65GB** |

建议预留 **100GB** 存储空间。

## 快速开始

### 1. 准备存储目录

```bash
# 默认使用 /Volumes/Data/apt-mirror（macOS 外接磁盘示例）
# 或修改为其他路径
export APT_MIRROR_PATH=/Volumes/Data/apt-mirror
```

### 2. 首次同步（下载完整镜像）

```bash
./start-apt-mirror.sh
# 选择 1) 首次同步
```

同步过程需要 **数小时**，建议夜间运行。

### 3. 启动服务

```bash
./start-apt-mirror.sh
# 选择 3) 仅启动服务
```

服务启动后访问：http://localhost:8080

### 4. Docker 使用本地镜像

```bash
# 方法 1: 使用 Dockerfile.apt-mirror
docker build \
    --build-arg APT_MIRROR=http://host.docker.internal:8080 \
    --build-arg USE_MIRROR=true \
    -f Dockerfile.apt-mirror \
    -t slam:mirror .

# 方法 2: 修改 Dockerfile 的 APT_PROXY
docker build \
    --build-arg APT_PROXY=http://host.docker.internal:8080 \
    -t slam:latest .
```

## 配置客户端使用镜像

### 方法一：临时使用（单条命令）

```bash
apt-get -o Acquire::http::Proxy=http://localhost:8080 update
```

### 方法二：永久配置（修改 sources.list）

```bash
# 备份原配置
sudo cp /etc/apt/sources.list /etc/apt/sources.list.bak

# 使用本地镜像
cat | sudo tee /etc/apt/sources.list << EOF
deb http://localhost:8080/archive.ubuntu.com/ubuntu focal main restricted universe multiverse
deb http://localhost:8080/archive.ubuntu.com/ubuntu focal-updates main restricted universe multiverse
deb http://localhost:8080/archive.ubuntu.com/ubuntu focal-backports main restricted universe multiverse
deb http://localhost:8080/security.ubuntu.com/ubuntu focal-security main restricted universe multiverse
EOF

# 更新
sudo apt-get update
```

### 方法三：使用代理方式（推荐）

```bash
# 配置 apt 使用代理
echo 'Acquire::http::Proxy "http://localhost:8080";' | sudo tee /etc/apt/apt.conf.d/99proxy

# 更新时自动走代理
sudo apt-get update
```

## 定时自动更新

添加 crontab 任务，每天凌晨 3 点自动同步：

```bash
0 3 * * * cd /path/to/mid360 && docker-compose -f docker-compose.apt-mirror.yml run --rm apt-mirror >> /var/log/apt-mirror.log 2>&1
```

## 故障排除

### 同步失败/卡住

```bash
# 查看日志
docker-compose -f docker-compose.apt-mirror.yml logs -f apt-mirror

# 重新同步
rm -rf /Volumes/Data/apt-mirror/var/*.lock
docker-compose -f docker-compose.apt-mirror.yml run --rm apt-mirror
```

### 磁盘空间不足

```bash
# 查看镜像大小
du -sh /Volumes/Data/apt-mirror/mirror/*

# 清理旧版本（谨慎操作）
rm -rf /Volumes/Data/apt-mirror/mirror/*/dists/focal-backports
```

### Docker 无法访问镜像

```bash
# 测试连接
curl http://localhost:8080

# 检查防火墙
sudo lsof -i :8080

# Docker 容器内测试
docker run --rm alpine wget -O- http://host.docker.internal:8080
```

## 目录结构

```
apt-mirror/
├── mirror.list          # 镜像源配置
├── nginx.conf           # nginx 服务配置
└── README.md            # 本文件

docker-compose.apt-mirror.yml  # Docker Compose 配置
start-apt-mirror.sh           # 启动脚本
Dockerfile.apt-mirror         # 使用镜像的 Dockerfile 示例
```

## 注意事项

1. **首次同步耗时很长**：建议在网络空闲时段进行
2. **存储空间**：确保有足够磁盘空间
3. **定期更新**：镜像会过时，建议每周更新
4. **多架构支持**：默认包含 amd64 和 arm64
