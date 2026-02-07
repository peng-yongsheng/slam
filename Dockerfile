# =============================================================================
# Dockerfile for Livox Mid-360 LiDAR on OrangePI 5
# 
# 功能：集成 Livox Mid-360 驱动、FAST-LIO SLAM、Foxglove Bridge
# 基础镜像：ROS Noetic (Ubuntu 20.04)
# =============================================================================

# -----------------------------------------------------------------------------
# 基础镜像
# -----------------------------------------------------------------------------
FROM ros:noetic

# apt 代理配置（可选，用于加速构建）
# 使用方法: docker build --build-arg APT_PROXY=http://host.docker.internal:3142 -t mid360 .
ARG APT_PROXY
RUN if [ -n "$APT_PROXY" ]; then \
        echo "Acquire::http::Proxy \"${APT_PROXY}\";" > /etc/apt/apt.conf.d/01proxy; \
        echo "Acquire::https::Proxy \"${APT_PROXY}\";" >> /etc/apt/apt.conf.d/01proxy; \
    fi

# -----------------------------------------------------------------------------
# 环境变量设置
# -----------------------------------------------------------------------------
# 非交互式安装，避免 apt 安装时提示输入
ENV DEBIAN_FRONTEND=noninteractive

# ROS 版本
ENV ROS_DISTRO=noetic

# 工作空间路径
ENV LIVOX_WS=/root/livox_ws
ENV LIO_WS=/root/lio_ws

# Python 版本
ENV ROS_PYTHON_VERSION=3

# HTTP/HTTPS 代理（根据你的网络环境修改）
ENV http_proxy="http://host.docker.internal:10808/"
ENV https_proxy="http://host.docker.internal:10808/"

# -----------------------------------------------------------------------------
# 基础依赖安装
# -----------------------------------------------------------------------------
# 更新包列表并升级
RUN apt-get update
RUN apt-get upgrade -y

# 安装基础工具
RUN apt-get install -y cmake wget curl
RUN apt-get install -y gnupg2 lsb-release software-properties-common
RUN apt-get install -y locales iputils-ping net-tools

# 设置系统 locale
RUN locale-gen en_US.UTF-8 && update-locale LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
RUN rm -rf /var/lib/apt/lists/*

ENV LANG=en_US.UTF-8

# -----------------------------------------------------------------------------
# 配置国内镜像源（加速下载）- 仅 Ubuntu 源，ROS 保持官方源
# -----------------------------------------------------------------------------
RUN sed -i 's|http://ports.ubuntu.com/ubuntu-ports|https://mirrors.tuna.tsinghua.edu.cn/ubuntu-ports|g' /etc/apt/sources.list

# -----------------------------------------------------------------------------
# ROS 相关依赖安装
# -----------------------------------------------------------------------------
RUN apt-get update

# ROS 桌面完整版（包含可视化工具）
RUN apt-get install -y ros-${ROS_DISTRO}-desktop

# PCL 点云库
RUN apt-get install -y ros-${ROS_DISTRO}-pcl-ros
RUN apt-get install -y ros-${ROS_DISTRO}-pcl-conversions

# OpenCV 视觉库
RUN apt-get install -y ros-${ROS_DISTRO}-vision-opencv

# Foxglove Bridge（用于 Foxglove Studio 可视化）
RUN apt-get install -y ros-${ROS_DISTRO}-foxglove-bridge

# Python 工具
RUN apt-get install -y python3-pip
RUN apt-get install -y python3-colcon-common-extensions
RUN apt-get install -y python3-rosdep
RUN apt-get install -y python3-vcstool

# C++ 库依赖
RUN apt-get install -y libpcl-dev
RUN apt-get install -y libeigen3-dev
RUN apt-get install -y libgflags-dev
RUN apt-get install -y libgoogle-glog-dev
RUN apt-get install -y libopencv-dev

# -----------------------------------------------------------------------------
# 初始化 rosdep
# -----------------------------------------------------------------------------
RUN rosdep init || true && rosdep update

# 安装 git
RUN apt-get install -y git

# -----------------------------------------------------------------------------
# 编译安装 Livox-SDK2
# Livox 官方 SDK，用于与 LiDAR 硬件通信
# 预下载到 deps/ 目录，然后 COPY 进容器
# -----------------------------------------------------------------------------
COPY deps/Livox-SDK2 /tmp/Livox-SDK2
WORKDIR /tmp/Livox-SDK2
RUN mkdir build && cd build \
    && cmake .. && make -j$(nproc) \
    && make install \
    && ldconfig

# -----------------------------------------------------------------------------
# 编译安装 Sophus
# Lie 群/代数库，FAST-LIO 依赖
# 预下载到 deps/ 目录，然后 COPY 进容器
# -----------------------------------------------------------------------------
COPY deps/Sophus /tmp/Sophus
WORKDIR /tmp/Sophus
RUN sed -i -E \
        -e 's/unit_complex_\.real\(\) = ([0-9.]+);/unit_complex_.real(\1);/' \
        -e 's/unit_complex_\.imag\(\) = ([0-9.]+);/unit_complex_.imag(\1);/' \
        ./sophus/so2.cpp \
    && mkdir build && cd build \
    && cmake .. -DBUILD_TESTS=OFF \
    && make install

# -----------------------------------------------------------------------------
# 创建工作空间
# -----------------------------------------------------------------------------
RUN mkdir -p ${LIVOX_WS}/src
RUN mkdir -p ${LIO_WS}/src

# 复制 Livox ROS Driver 2 到工作空间
COPY ./livox_ros_driver2 ${LIO_WS}/src/livox_ros_driver2

# 设置默认 Shell 为 bash
SHELL ["/bin/bash", "-c"]

# -----------------------------------------------------------------------------
# 编译 Livox ROS Driver 2
# -----------------------------------------------------------------------------
WORKDIR ${LIO_WS}
RUN source /opt/ros/${ROS_DISTRO}/setup.sh \
    && cd ${LIO_WS}/src/livox_ros_driver2 \
    && ./build.sh ROS1

# -----------------------------------------------------------------------------
# 复制 livox_ros_driver（ROS1 旧版驱动，兼容需要）
# 预下载到 deps/ 目录
# -----------------------------------------------------------------------------
COPY deps/livox_ros_driver src/livox_ros_driver

# -----------------------------------------------------------------------------
# 安装 catkin 构建工具
# -----------------------------------------------------------------------------
RUN apt-get install -y python3-pip python3-catkin-tools python3-vcstool python3-wstool python3-rosdep ninja-build stow
RUN apt-get update
RUN apt-get install -y ros-$ROS_DISTRO-catkin

# -----------------------------------------------------------------------------
# 复制 FAST-LIO 依赖库
# 预下载到 deps/ 目录
# -----------------------------------------------------------------------------
WORKDIR ${LIO_WS}

# RPG VIKIT 视觉工具库
COPY deps/rpg_vikit src/rpg_vikit

# -----------------------------------------------------------------------------
# 复制 FAST-LIO（包含子模块）
# FAST-LIO: 快速 LiDAR 惯性里程计
# -----------------------------------------------------------------------------
COPY deps/FAST_LIO src/FAST_LIO

# -----------------------------------------------------------------------------
# 编译工作空间
# -----------------------------------------------------------------------------
WORKDIR ${LIO_WS}
RUN source /opt/ros/noetic/setup.bash && catkin_make

# -----------------------------------------------------------------------------
# 设置 ROS 环境变量（每次启动容器时自动 source）
# -----------------------------------------------------------------------------
RUN echo "source /opt/ros/${ROS_DISTRO}/setup.bash" >> ~/.bashrc \
    && echo "source ${LIO_WS}/devel/setup.bash" >> ~/.bashrc \
    && echo "export ROS_MASTER_URI=http://mid360:11311" >> ~/.bashrc \
    && echo "export ROS_HOSTNAME=slam" >> ~/.bashrc

# -----------------------------------------------------------------------------
# 暴露 Foxglove Bridge 端口
# -----------------------------------------------------------------------------
EXPOSE 8765

# -----------------------------------------------------------------------------
# 复制配置文件和启动脚本
# -----------------------------------------------------------------------------
# 安装编辑器（便于调试）
RUN apt-get install -y vim

# 复制 LiDAR 配置文件
COPY ./MID360_config.json ${LIO_WS}/src/livox_ros_driver2/config/MID360_config.json

# 复制启动脚本
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# -----------------------------------------------------------------------------
# 默认命令：启动 entrypoint.sh
# 启动 roscore 和 foxglove_bridge
# -----------------------------------------------------------------------------
CMD ["/entrypoint.sh"]
