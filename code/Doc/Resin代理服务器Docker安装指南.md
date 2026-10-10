# Resin 代理服务器 Docker 安装指南

## 项目简介

**Resin** 是一个高性能智能代理池网关，专门用于管理海量代理节点。它将大量代理订阅转化为统一、稳定的代理入口，提供智能调度、会话保持、健康探测等企业级特性。

### 核心特性

- **海量节点管理**：支持十万级代理节点的高并发处理
- **智能调度**：自动健康探测、熔断机制、P2C 算法选择最优节点
- **粘性代理（会话保持）**：同一业务账号绑定稳定出口 IP，节点异常时自动切换同 IP 节点
- **多种接入方式**：HTTP 正向代理、SOCKS5 正向代理、URL 反向代理
- **可视化管理**：Web 管理后台，包含性能指标和结构化请求日志
- **跨订阅去重**：自动合并相同节点，避免重复探测
- **热更新**：配置更新不重启，订阅刷新不断连
- **状态持久化**：重启后恢复健康数据、延迟统计与租约绑定

### 支持的协议

**订阅格式**：
- sing-box JSON
- Clash YAML/JSON
- URI 格式（vmess、vless、trojan、ss、hysteria2 等）
- 纯 HTTP 代理行
- Base64 订阅

**节点协议**：
- socks、http、shadowsocks、vmess、trojan
- wireguard、hysteria、vless、tuic、hysteria2、ssh 等

---

## 系统要求

### 硬件要求

- **CPU**：2 核心以上（推荐 4 核心）
- **内存**：2GB 以上（推荐 4GB）
- **磁盘**：10GB 以上可用空间
- **网络**：稳定的互联网连接

### 软件要求

- **操作系统**：Linux（推荐 Ubuntu 20.04+、Debian 11+、CentOS 7+）
- **Docker**：20.10+ 版本
- **Docker Compose**：1.29+ 版本

---

## 安装步骤

### 1. 准备工作

#### 1.1 安装 Docker

如果服务器未安装 Docker，执行以下命令：

```bash
# 更新包索引
sudo apt update

# 安装必要的依赖
sudo apt install -y apt-transport-https ca-certificates curl software-properties-common

# 添加 Docker 官方 GPG 密钥
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg

# 添加 Docker 仓库
echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

# 安装 Docker
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io

# 验证安装
sudo docker --version
```

#### 1.2 安装 Docker Compose

```bash
# 下载 Docker Compose
sudo curl -L "https://github.com/docker/compose/releases/download/v2.20.0/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose

# 添加执行权限
sudo chmod +x /usr/local/bin/docker-compose

# 验证安装
docker-compose --version
```

#### 1.3 创建项目目录

```bash
# 创建 Resin 项目目录
mkdir -p ~/resin-proxy
cd ~/resin-proxy

# 创建数据持久化目录
mkdir -p data/cache data/state data/log
```

### 2. 配置 Docker Compose

创建 `docker-compose.yml` 文件：

```bash
cat > docker-compose.yml << 'EOF'
version: '3.8'

services:
  resin:
    image: ghcr.io/resinat/resin:latest
    container_name: resin-proxy
    restart: unless-stopped
    
    environment:
      # 认证版本（V1: 基于 token 认证）
      RESIN_AUTH_VERSION: "V1"
      
      # 管理后台访问令牌（请修改为强密码）
      RESIN_ADMIN_TOKEN: "your-secure-admin-token-here"
      
      # 代理服务访问令牌（请修改为强密码）
      RESIN_PROXY_TOKEN: "your-secure-proxy-token-here"
      
      # 监听地址（0.0.0.0 允许外部访问）
      RESIN_LISTEN_ADDRESS: "0.0.0.0"
      
      # 服务端口
      RESIN_PORT: "2260"
      
      # 日志级别（debug/info/warn/error）
      RESIN_LOG_LEVEL: "info"
      
      # 健康检查间隔（秒）
      RESIN_HEALTH_CHECK_INTERVAL: "300"
      
      # 订阅刷新间隔（秒）
      RESIN_SUBSCRIPTION_REFRESH_INTERVAL: "3600"
    
    ports:
      # 格式：宿主机端口:容器端口
      - "2260:2260"
    
    volumes:
      # 持久化数据目录
      - ./data/cache:/var/cache/resin
      - ./data/state:/var/lib/resin
      - ./data/log:/var/log/resin
    
    # 资源限制（可选）
    deploy:
      resources:
        limits:
          cpus: '2'
          memory: 2G
        reservations:
          cpus: '1'
          memory: 1G
    
    # 健康检查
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
```

### 3. 安全配置

#### 3.1 修改默认令牌

**重要**：务必修改 `docker-compose.yml` 中的以下配置：

```yaml
RESIN_ADMIN_TOKEN: "your-secure-admin-token-here"  # 管理后台访问令牌
RESIN_PROXY_TOKEN: "your-secure-proxy-token-here"  # 代理服务访问令牌
```

生成强密码的方法：

```bash
# 生成随机 32 字符的令牌
openssl rand -base64 32
```

#### 3.2 配置防火墙（可选）

如果使用 UFW 防火墙：

```bash
# 允许 Resin 服务端口
sudo ufw allow 2260/tcp

# 如果需要限制访问源 IP
sudo ufw allow from 192.168.1.0/24 to any port 2260
```

### 4. 启动服务

```bash
# 拉取最新镜像
docker-compose pull

# 启动服务（后台运行）
docker-compose up -d

# 查看服务状态
docker-compose ps

# 查看日志
docker-compose logs -f resin
```

### 5. 验证安装

#### 5.1 检查服务状态

```bash
# 查看容器状态
docker ps | grep resin

# 检查端口监听
sudo netstat -tlnp | grep 2260

# 查看服务日志
docker-compose logs --tail=50 resin
```

#### 5.2 访问管理后台

在浏览器中打开：

```
http://YOUR_SERVER_IP:2260
```

使用 `RESIN_ADMIN_TOKEN` 中配置的令牌登录。

---

## 配置代理订阅

### 1. 添加订阅源

登录管理后台后，进入**订阅管理**页面：

1. 点击**添加订阅**
2. 填写订阅信息：
   - **订阅名称**：自定义名称（如"优质订阅A"）
   - **订阅 URL**：你的代理订阅链接
   - **订阅类型**：自动检测或手动选择（sing-box/Clash/URI）
   - **刷新间隔**：订阅更新频率（默认 3600 秒）
3. 点击**保存**并**立即刷新**

### 2. 配置 Platform（节点池）

Platform 用于组织和隔离不同的代理节点组：

1. 进入**Platform 管理**
2. 点击**创建 Platform**
3. 填写信息：
   - **Platform ID**：唯一标识符（如 `platform-001`）
   - **名称**：显示名称（如"美国节点池"）
   - **绑定订阅**：选择要包含的订阅源
   - **节点过滤规则**：可选，使用正则表达式过滤节点（如 `.*美国.*`）
4. 点击**保存**

### 3. 配置 Account（业务账号）

Account 用于实现粘性代理（会话保持）：

1. 进入**Account 管理**
2. 点击**创建 Account**
3. 填写信息：
   - **Account ID**：唯一标识符（如 `user-alice`）
   - **所属 Platform**：选择节点池
   - **会话保持策略**：
     - **无状态**：每次请求随机选择节点
     - **粘性代理**：绑定固定出口 IP，节点失效时自动切换同 IP 节点
4. 点击**保存**

---

## 使用代理服务

### 1. HTTP 正向代理

#### 基本使用

```bash
# 使用 curl 测试（无 Account）
curl -x "http://YOUR_SERVER_IP:2260" \
     -H "Proxy-Authorization: Bearer YOUR_PROXY_TOKEN" \
     https://api.ipify.org?format=json

# 使用指定 Platform
curl -x "http://YOUR_SERVER_IP:2260" \
     -H "Proxy-Authorization: Bearer YOUR_PROXY_TOKEN" \
     -H "Resin-Platform: platform-001" \
     https://api.ipify.org?format=json

# 使用粘性代理（Account）
curl -x "http://YOUR_SERVER_IP:2260" \
     -H "Proxy-Authorization: Bearer YOUR_PROXY_TOKEN" \
     -H "Resin-Platform: platform-001" \
     -H "Resin-Account: user-alice" \
     https://api.ipify.org?format=json
```

#### 程序集成示例（Python）

```python
import requests

proxies = {
    'http': 'http://YOUR_SERVER_IP:2260',
    'https': 'http://YOUR_SERVER_IP:2260'
}

headers = {
    'Proxy-Authorization': 'Bearer YOUR_PROXY_TOKEN',
    'Resin-Platform': 'platform-001',
    'Resin-Account': 'user-alice'
}

response = requests.get(
    'https://api.ipify.org?format=json',
    proxies=proxies,
    headers=headers
)

print(response.json())
```

### 2. SOCKS5 正向代理

```bash
# 配置 SOCKS5 代理
curl --socks5 "YOUR_SERVER_IP:2260" \
     --proxy-user "YOUR_PROXY_TOKEN:platform-001:user-alice" \
     https://api.ipify.org?format=json
```

### 3. URL 反向代理

Resin 可以作为反向代理使用：

```bash
# 通过 URL 路径指定目标
curl "http://YOUR_SERVER_IP:2260/proxy/https://api.ipify.org?format=json" \
     -H "Authorization: Bearer YOUR_PROXY_TOKEN" \
     -H "Resin-Platform: platform-001" \
     -H "Resin-Account: user-alice"
```

---

## 日常运维

### 查看日志

```bash
# 实时查看日志
docker-compose logs -f resin

# 查看最近 100 行日志
docker-compose logs --tail=100 resin

# 导出日志到文件
docker-compose logs resin > resin.log
```

### 重启服务

```bash
# 重启服务
docker-compose restart resin

# 停止服务
docker-compose stop resin

# 启动服务
docker-compose start resin
```

### 更新镜像

```bash
# 拉取最新镜像
docker-compose pull resin

# 重新创建容器
docker-compose up -d --force-recreate resin
```

### 备份数据

```bash
# 创建备份目录
mkdir -p ~/resin-backups/$(date +%Y%m%d)

# 备份数据目录
cp -r data ~/resin-backups/$(date +%Y%m%d)/

# 备份配置文件
cp docker-compose.yml ~/resin-backups/$(date +%Y%m%d)/
```

### 恢复数据

```bash
# 停止服务
docker-compose down

# 恢复数据目录
cp -r ~/resin-backups/YYYYMMDD/data/* data/

# 启动服务
docker-compose up -d
```

### 清理日志

```bash
# 清理超过 7 天的日志
find data/log -name "*.log" -mtime +7 -delete

# 限制 Docker 日志大小（修改 docker-compose.yml）
services:
  resin:
    logging:
      driver: "json-file"
      options:
        max-size: "10m"
        max-file: "3"
```

---

## 性能优化

### 1. 资源配置调优

根据代理节点数量调整资源限制：

| 节点数量 | CPU 核心 | 内存 |
|---------|---------|------|
| < 1000  | 2 核    | 2GB  |
| 1000-5000 | 4 核  | 4GB  |
| 5000-10000 | 8 核 | 8GB  |
| > 10000 | 16 核   | 16GB |

修改 `docker-compose.yml`：

```yaml
deploy:
  resources:
    limits:
      cpus: '8'
      memory: 8G
    reservations:
      cpus: '4'
      memory: 4G
```

### 2. 健康检查优化

```yaml
environment:
  # 增加健康检查间隔（减少系统负载）
  RESIN_HEALTH_CHECK_INTERVAL: "600"
  
  # 增加订阅刷新间隔（减少网络请求）
  RESIN_SUBSCRIPTION_REFRESH_INTERVAL: "7200"
```

### 3. 连接池配置

```yaml
environment:
  # 最大并发连接数
  RESIN_MAX_CONNECTIONS: "10000"
  
  # 连接超时时间（秒）
  RESIN_CONNECTION_TIMEOUT: "30"
  
  # 请求超时时间（秒）
  RESIN_REQUEST_TIMEOUT: "60"
```

---

## 监控与告警

### 1. 健康检查端点

Resin 提供健康检查端点：

```bash
# 检查服务健康状态
curl http://YOUR_SERVER_IP:2260/health

# 预期返回
{"status":"healthy","timestamp":"2024-01-01T00:00:00Z"}
```

### 2. 集成 Prometheus

创建 `prometheus.yml` 配置：

```yaml
scrape_configs:
  - job_name: 'resin'
    static_configs:
      - targets: ['YOUR_SERVER_IP:2260']
    metrics_path: '/metrics'
    bearer_token: 'YOUR_ADMIN_TOKEN'
```

### 3. 日志监控

使用 `docker-compose` 日志驱动集成日志收集工具：

```yaml
services:
  resin:
    logging:
      driver: "syslog"
      options:
        syslog-address: "tcp://YOUR_LOG_SERVER:514"
        tag: "resin-proxy"
```

---

## 故障排查

### 常见问题

#### 1. 服务无法启动

**现象**：`docker-compose up -d` 失败

**排查步骤**：

```bash
# 查看详细错误
docker-compose up

# 检查端口占用
sudo netstat -tlnp | grep 2260

# 检查目录权限
ls -la data/
```

**解决方案**：

- 端口被占用：修改 `docker-compose.yml` 中的端口映射
- 权限不足：执行 `chmod -R 755 data/`

#### 2. 无法访问管理后台

**现象**：浏览器无法打开 `http://YOUR_SERVER_IP:2260`

**排查步骤**：

```bash
# 检查容器是否运行
docker ps | grep resin

# 检查端口映射
docker port resin-proxy

# 检查防火墙
sudo ufw status
```

**解决方案**：

- 容器未运行：执行 `docker-compose up -d`
- 防火墙阻止：执行 `sudo ufw allow 2260/tcp`

#### 3. 代理连接失败

**现象**：使用代理时返回错误

**排查步骤**：

```bash
# 查看实时日志
docker-compose logs -f resin

# 检查订阅状态
# 在管理后台查看订阅刷新状态

# 测试单个节点
curl -x "http://YOUR_SERVER_IP:2260" \
     -H "Proxy-Authorization: Bearer YOUR_PROXY_TOKEN" \
     -v https://api.ipify.org
```

**解决方案**：

- 订阅无效：检查订阅 URL 是否正确
- 令牌错误：核对 `RESIN_PROXY_TOKEN`
- 节点全部失效：手动刷新订阅或等待自动刷新

#### 4. 内存占用过高

**现象**：容器内存使用超过限制

**排查步骤**：

```bash
# 查看容器资源使用
docker stats resin-proxy

# 查看节点数量
# 在管理后台查看总节点数
```

**解决方案**：

- 增加内存限制
- 减少订阅数量
- 增加健康检查间隔

---

## 安全最佳实践

### 1. 网络隔离

```bash
# 使用 Docker 网络隔离
docker network create --driver bridge resin-isolated

# 修改 docker-compose.yml
networks:
  default:
    external:
      name: resin-isolated
```

### 2. 使用 HTTPS

配置 Nginx 反向代理并启用 SSL：

```nginx
server {
    listen 443 ssl http2;
    server_name proxy.yourdomain.com;

    ssl_certificate /path/to/cert.pem;
    ssl_certificate_key /path/to/key.pem;

    location / {
        proxy_pass http://127.0.0.1:2260;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

### 3. 限制访问来源

```yaml
# 在 docker-compose.yml 中绑定到本地
environment:
  RESIN_LISTEN_ADDRESS: "127.0.0.1"

ports:
  - "127.0.0.1:2260:2260"
```

### 4. 定期更新令牌

```bash
# 生成新令牌
NEW_TOKEN=$(openssl rand -base64 32)

# 更新 docker-compose.yml
sed -i "s/RESIN_PROXY_TOKEN: .*/RESIN_PROXY_TOKEN: \"$NEW_TOKEN\"/" docker-compose.yml

# 重启服务
docker-compose up -d
```

---

## 高可用部署

### 方案一：主备模式

使用 Keepalived 实现主备切换：

```bash
# 主节点和备节点都部署 Resin
# 使用共享存储（NFS/GlusterFS）同步数据目录

# 安装 Keepalived
sudo apt install -y keepalived

# 配置虚拟 IP
# 编辑 /etc/keepalived/keepalived.conf
```

### 方案二：负载均衡

使用 Nginx/HAProxy 实现负载均衡：

```nginx
upstream resin_backend {
    least_conn;
    server 192.168.1.10:2260;
    server 192.168.1.11:2260;
    server 192.168.1.12:2260;
}

server {
    listen 80;
    
    location / {
        proxy_pass http://resin_backend;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }
}
```

---

## 参考资源

- **官方仓库**：https://github.com/Resinat/Resin
- **Docker Hub**：https://ghcr.io/resinat/resin
- **问题反馈**：https://github.com/Resinat/Resin/issues

---

## 附录

### A. 完整环境变量列表

| 变量名 | 默认值 | 说明 |
|--------|--------|------|
| `RESIN_AUTH_VERSION` | V1 | 认证版本 |
| `RESIN_ADMIN_TOKEN` | - | 管理后台令牌（必填） |
| `RESIN_PROXY_TOKEN` | - | 代理服务令牌（必填） |
| `RESIN_LISTEN_ADDRESS` | 0.0.0.0 | 监听地址 |
| `RESIN_PORT` | 2260 | 服务端口 |
| `RESIN_LOG_LEVEL` | info | 日志级别 |
| `RESIN_HEALTH_CHECK_INTERVAL` | 300 | 健康检查间隔（秒） |
| `RESIN_SUBSCRIPTION_REFRESH_INTERVAL` | 3600 | 订阅刷新间隔（秒） |
| `RESIN_MAX_CONNECTIONS` | 10000 | 最大并发连接数 |
| `RESIN_CONNECTION_TIMEOUT` | 30 | 连接超时（秒） |
| `RESIN_REQUEST_TIMEOUT` | 60 | 请求超时（秒） |

### B. API 端点列表

| 端点 | 方法 | 说明 |
|------|------|------|
| `/health` | GET | 健康检查 |
| `/metrics` | GET | Prometheus 指标 |
| `/api/subscriptions` | GET/POST | 订阅管理 |
| `/api/platforms` | GET/POST | Platform 管理 |
| `/api/accounts` | GET/POST | Account 管理 |
| `/api/nodes` | GET | 节点列表 |
| `/api/stats` | GET | 统计信息 |

### C. 常用命令速查

```bash
# 启动服务
docker-compose up -d

# 停止服务
docker-compose down

# 重启服务
docker-compose restart

# 查看日志
docker-compose logs -f

# 更新镜像
docker-compose pull && docker-compose up -d --force-recreate

# 备份数据
tar -czf resin-backup-$(date +%Y%m%d).tar.gz data/

# 恢复数据
tar -xzf resin-backup-YYYYMMDD.tar.gz

# 清理旧容器
docker system prune -a
```

---

**文档版本**：1.0  
**最后更新**：2026-06-18  
**维护者**：系统管理员
