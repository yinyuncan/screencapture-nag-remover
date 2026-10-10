#!/bin/bash

################################################################################
# Resin 代理服务器一键安装脚本
# 用途：在 DDNS 服务器上快速部署 Resin Docker 容器
# 版本：1.0
# 日期：2026-06-18
################################################################################

set -e

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# 日志函数
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 检查是否以 root 权限运行
check_root() {
    if [[ $EUID -ne 0 ]]; then
        log_error "此脚本需要 root 权限运行"
        log_info "请使用: sudo $0"
        exit 1
    fi
}

# 检查系统类型
check_system() {
    log_info "检查操作系统..."

    if [[ -f /etc/os-release ]]; then
        . /etc/os-release
        OS=$ID
        VERSION=$VERSION_ID
        log_info "检测到系统: $OS $VERSION"
    else
        log_error "无法检测操作系统类型"
        exit 1
    fi
}

# 检查并安装 Docker
install_docker() {
    if command -v docker &> /dev/null; then
        DOCKER_VERSION=$(docker --version | awk '{print $3}' | tr -d ',')
        log_info "Docker 已安装: $DOCKER_VERSION"
        return 0
    fi

    log_info "开始安装 Docker..."

    # 更新包索引
    apt-get update

    # 安装依赖
    apt-get install -y \
        apt-transport-https \
        ca-certificates \
        curl \
        software-properties-common \
        gnupg \
        lsb-release

    # 添加 Docker 官方 GPG 密钥
    mkdir -p /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/${OS}/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg

    # 添加 Docker 仓库
    echo \
      "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/${OS} \
      $(lsb_release -cs) stable" | tee /etc/apt/sources.list.d/docker.list > /dev/null

    # 安装 Docker
    apt-get update
    apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

    # 启动 Docker 服务
    systemctl start docker
    systemctl enable docker

    log_info "Docker 安装完成"
}

# 检查并安装 Docker Compose
install_docker_compose() {
    if command -v docker-compose &> /dev/null; then
        COMPOSE_VERSION=$(docker-compose --version | awk '{print $3}' | tr -d ',')
        log_info "Docker Compose 已安装: $COMPOSE_VERSION"
        return 0
    fi

    log_info "开始安装 Docker Compose..."

    # 下载最新版本的 Docker Compose
    COMPOSE_VERSION="v2.20.0"
    curl -L "https://github.com/docker/compose/releases/download/${COMPOSE_VERSION}/docker-compose-$(uname -s)-$(uname -m)" \
        -o /usr/local/bin/docker-compose

    # 添加执行权限
    chmod +x /usr/local/bin/docker-compose

    log_info "Docker Compose 安装完成"
}

# 生成随机令牌
generate_token() {
    openssl rand -base64 32 | tr -d "=+/" | cut -c1-32
}

# 创建项目目录
create_project_dir() {
    log_info "创建项目目录..."

    INSTALL_DIR="/opt/resin-proxy"

    if [[ -d "$INSTALL_DIR" ]]; then
        log_warn "目录 $INSTALL_DIR 已存在"
        read -p "是否覆盖现有安装? (y/N): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            log_info "安装已取消"
            exit 0
        fi

        # 停止现有容器
        cd "$INSTALL_DIR"
        docker-compose down 2>/dev/null || true
    fi

    mkdir -p "$INSTALL_DIR"
    mkdir -p "$INSTALL_DIR/data/cache"
    mkdir -p "$INSTALL_DIR/data/state"
    mkdir -p "$INSTALL_DIR/data/log"

    cd "$INSTALL_DIR"
    log_info "项目目录: $INSTALL_DIR"
}

# 配置服务
configure_service() {
    log_info "配置 Resin 服务..."

    # 生成令牌
    ADMIN_TOKEN=$(generate_token)
    PROXY_TOKEN=$(generate_token)

    # 获取服务器 IP
    SERVER_IP=$(curl -s ifconfig.me || echo "YOUR_SERVER_IP")

    # 创建 docker-compose.yml
    cat > docker-compose.yml << EOF
version: '3.8'

services:
  resin:
    image: ghcr.io/resinat/resin:latest
    container_name: resin-proxy
    restart: unless-stopped

    environment:
      RESIN_AUTH_VERSION: "V1"
      RESIN_ADMIN_TOKEN: "${ADMIN_TOKEN}"
      RESIN_PROXY_TOKEN: "${PROXY_TOKEN}"
      RESIN_LISTEN_ADDRESS: "0.0.0.0"
      RESIN_PORT: "2260"
      RESIN_LOG_LEVEL: "info"
      RESIN_HEALTH_CHECK_INTERVAL: "300"
      RESIN_SUBSCRIPTION_REFRESH_INTERVAL: "3600"

    ports:
      - "2260:2260"

    volumes:
      - ./data/cache:/var/cache/resin
      - ./data/state:/var/lib/resin
      - ./data/log:/var/log/resin

    deploy:
      resources:
        limits:
          cpus: '2'
          memory: 2G
        reservations:
          cpus: '1'
          memory: 1G

    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:2260/health"]
      interval: 30s
      timeout: 10s
      retries: 3
      start_period: 40s

networks:
  default:
    name: resin-network
EOF

    # 保存配置信息
    cat > credentials.txt << EOF
========================================
Resin 代理服务器配置信息
========================================

服务器地址: http://${SERVER_IP}:2260
管理后台: http://${SERVER_IP}:2260

管理后台令牌 (ADMIN_TOKEN):
${ADMIN_TOKEN}

代理服务令牌 (PROXY_TOKEN):
${PROXY_TOKEN}

========================================
请妥善保存此文件！
========================================
EOF

    chmod 600 credentials.txt

    log_info "配置文件已生成"
}

# 配置防火墙
configure_firewall() {
    log_info "配置防火墙..."

    if command -v ufw &> /dev/null; then
        ufw allow 2260/tcp comment "Resin Proxy"
        log_info "防火墙规则已添加 (UFW)"
    elif command -v firewall-cmd &> /dev/null; then
        firewall-cmd --permanent --add-port=2260/tcp
        firewall-cmd --reload
        log_info "防火墙规则已添加 (firewalld)"
    else
        log_warn "未检测到防火墙管理工具，请手动开放端口 2260"
    fi
}

# 启动服务
start_service() {
    log_info "启动 Resin 服务..."

    # 拉取镜像
    docker-compose pull

    # 启动容器
    docker-compose up -d

    # 等待服务启动
    log_info "等待服务启动..."
    sleep 10

    # 检查容器状态
    if docker ps | grep -q resin-proxy; then
        log_info "容器启动成功"
    else
        log_error "容器启动失败"
        docker-compose logs
        exit 1
    fi
}

# 验证安装
verify_installation() {
    log_info "验证安装..."

    # 检查端口监听
    if netstat -tlnp | grep -q :2260; then
        log_info "端口 2260 正在监听"
    else
        log_warn "端口 2260 未监听，可能存在问题"
    fi

    # 检查健康状态
    sleep 5
    if curl -s -f http://localhost:2260/health > /dev/null 2>&1; then
        log_info "服务健康检查通过"
    else
        log_warn "服务健康检查失败，请查看日志"
    fi
}

# 显示安装信息
show_info() {
    SERVER_IP=$(curl -s ifconfig.me || echo "YOUR_SERVER_IP")

    echo ""
    echo "=========================================="
    log_info "Resin 代理服务器安装完成！"
    echo "=========================================="
    echo ""
    echo "访问地址: http://${SERVER_IP}:2260"
    echo "安装目录: ${INSTALL_DIR}"
    echo "配置文件: ${INSTALL_DIR}/docker-compose.yml"
    echo "凭证文件: ${INSTALL_DIR}/credentials.txt"
    echo ""
    echo "常用命令:"
    echo "  查看日志: cd ${INSTALL_DIR} && docker-compose logs -f"
    echo "  重启服务: cd ${INSTALL_DIR} && docker-compose restart"
    echo "  停止服务: cd ${INSTALL_DIR} && docker-compose down"
    echo "  启动服务: cd ${INSTALL_DIR} && docker-compose up -d"
    echo ""
    echo "配置信息已保存到: ${INSTALL_DIR}/credentials.txt"
    echo "=========================================="
}

# 主函数
main() {
    echo "=========================================="
    echo "  Resin 代理服务器一键安装脚本"
    echo "=========================================="
    echo ""

    check_root
    check_system
    install_docker
    install_docker_compose
    create_project_dir
    configure_service
    configure_firewall
    start_service
    verify_installation
    show_info

    log_info "安装完成！"
}

# 运行主函数
main
