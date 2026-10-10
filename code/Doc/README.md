# Resin 代理服务器使用指南

本目录包含 Resin 代理服务器的完整部署和使用文档。

## 📚 文档列表

### 1. [Resin代理服务器Docker安装指南.md](./Resin代理服务器Docker安装指南.md)

**完整的安装和运维文档**，包含：

- 项目简介和核心特性
- 系统要求和环境准备
- 详细的安装步骤
- 代理订阅配置方法
- 三种使用方式（HTTP/SOCKS5/反向代理）
- 日常运维命令
- 性能优化建议
- 监控与告警配置
- 故障排查指南
- 安全最佳实践
- 高可用部署方案

### 2. [resin-install.sh](./resin-install.sh)

**一键安装脚本**，自动完成：

- Docker 和 Docker Compose 安装
- 项目目录创建
- 服务配置生成
- 防火墙规则配置
- 服务启动和验证
- 自动生成安全令牌

## 🚀 快速开始

### 方式一：使用一键安装脚本（推荐）

```bash
# 1. 下载安装脚本
wget https://your-server/resin-install.sh
# 或
curl -O https://your-server/resin-install.sh

# 2. 添加执行权限
chmod +x resin-install.sh

# 3. 运行安装脚本（需要 root 权限）
sudo ./resin-install.sh
```

安装完成后，脚本会显示：
- 访问地址和端口
- 管理后台令牌
- 代理服务令牌
- 常用运维命令

### 方式二：手动安装

按照 [Resin代理服务器Docker安装指南.md](./Resin代理服务器Docker安装指南.md) 中的详细步骤操作。

## 📋 安装后的配置

### 1. 访问管理后台

```
http://YOUR_SERVER_IP:2260
```

使用安装时生成的 `ADMIN_TOKEN` 登录。

### 2. 添加代理订阅

在管理后台的**订阅管理**页面：

1. 点击"添加订阅"
2. 填写订阅 URL
3. 选择订阅类型（sing-box/Clash/URI）
4. 设置刷新间隔
5. 保存并刷新

### 3. 配置 Platform（节点池）

在**Platform 管理**页面：

1. 创建 Platform（如"美国节点池"）
2. 绑定订阅源
3. 配置节点过滤规则（可选）

### 4. 配置 Account（业务账号）

在**Account 管理**页面：

1. 创建 Account（如"user-alice"）
2. 选择所属 Platform
3. 选择会话保持策略（粘性/无状态）

## 💡 使用示例

### HTTP 代理

```bash
# 基本使用
curl -x "http://YOUR_SERVER_IP:2260" \
     -H "Proxy-Authorization: Bearer YOUR_PROXY_TOKEN" \
     https://api.ipify.org?format=json

# 使用粘性代理（会话保持）
curl -x "http://YOUR_SERVER_IP:2260" \
     -H "Proxy-Authorization: Bearer YOUR_PROXY_TOKEN" \
     -H "Resin-Platform: platform-001" \
     -H "Resin-Account: user-alice" \
     https://api.ipify.org?format=json
```

### Python 集成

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

## 🔧 常用运维命令

```bash
# 查看服务状态
cd /opt/resin-proxy
docker-compose ps

# 查看实时日志
docker-compose logs -f resin

# 重启服务
docker-compose restart resin

# 停止服务
docker-compose down

# 启动服务
docker-compose up -d

# 更新到最新版本
docker-compose pull resin
docker-compose up -d --force-recreate resin

# 查看资源使用
docker stats resin-proxy

# 备份数据
tar -czf resin-backup-$(date +%Y%m%d).tar.gz data/
```

## 📊 监控端点

```bash
# 健康检查
curl http://YOUR_SERVER_IP:2260/health

# Prometheus 指标
curl -H "Authorization: Bearer YOUR_ADMIN_TOKEN" \
     http://YOUR_SERVER_IP:2260/metrics
```

## 🛡️ 安全建议

1. **修改默认令牌**：安装后立即修改 `ADMIN_TOKEN` 和 `PROXY_TOKEN`
2. **限制访问来源**：配置防火墙规则，只允许信任的 IP 访问
3. **使用 HTTPS**：在生产环境中通过 Nginx 反向代理启用 SSL
4. **定期备份**：定期备份 `data` 目录
5. **定期更新**：及时更新到最新版本

## 🐛 常见问题

### 服务无法启动

```bash
# 检查端口占用
sudo netstat -tlnp | grep 2260

# 查看详细日志
docker-compose logs resin

# 检查目录权限
ls -la data/
```

### 无法访问管理后台

```bash
# 检查容器状态
docker ps | grep resin

# 检查防火墙
sudo ufw status

# 测试本地访问
curl http://localhost:2260/health
```

### 代理连接失败

```bash
# 检查订阅状态（管理后台）
# 手动刷新订阅

# 查看节点列表
# 检查是否有健康的节点

# 查看实时日志
docker-compose logs -f resin
```

## 📖 更多资源

- **官方仓库**：https://github.com/Resinat/Resin
- **Docker 镜像**：https://ghcr.io/resinat/resin
- **问题反馈**：https://github.com/Resinat/Resin/issues

## 📝 文档版本

- **版本**：1.0
- **最后更新**：2026-06-18
- **维护者**：系统管理员

## 📧 支持

如有问题或建议，请通过以下方式联系：

1. 查看完整文档：[Resin代理服务器Docker安装指南.md](./Resin代理服务器Docker安装指南.md)
2. 提交 Issue：https://github.com/Resinat/Resin/issues
3. 查看项目 Wiki：https://github.com/Resinat/Resin/wiki

---

**重要提示**：

- 请妥善保管 `credentials.txt` 文件中的令牌信息
- 定期备份数据目录（`/opt/resin-proxy/data`）
- 关注官方仓库获取最新更新和安全公告
