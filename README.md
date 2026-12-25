# screencapture-nag-remover

macOS 截屏隐私弹窗去除工具 —— 基于 [luckman212/screencapture-nag-remover](https://github.com/luckman212/screencapture-nag-remover) 改造，适配 macOS 15+（已在 macOS 27.2 验证）。

## 原理

macOS 15 (Sequoia) 起，每次有 app 截屏时会弹出隐私授权窗口，要求用户逐 app 确认。脚本通过写入 `~/Library/Group Containers/group.com.apple.replayd/ScreenCaptureApprovals.plist`，把每个 app 的 `kScreenCaptureApprovalLastAlerted` 和 `kScreenCaptureApprovalLastUsed` 设到 **100 年后**，让系统认为"已经授权过"，从而永远不再弹窗。

## 快速开始

### 1. 给 `/bin/bash` 授权 Full Disk Access

脚本依赖 `/bin/bash` 有完全磁盘访问权限来读写那个 plist。

打开 **系统设置 → 隐私与安全性 → 完全磁盘访问权限**：

1. 点 `+`
2. 按 `⌘⇧G`，输入 `/bin/bash`
3. 添加并启用

### 2. 安装 LaunchAgent

```bash
chmod +x screencapture-nag-remover.sh
./screencapture-nag-remover.sh --install
```

脚本会注册一个 LaunchAgent，每 24 小时自动运行一次，确保所有已知 app 的授权时间戳始终在未来。

### 3. 验证

```bash
# 查看当前注册状态
launchctl list | grep screencapture

# 手动触发一次
launchctl kickstart gui/$UID/screencapture-nag-remover.agent

# 查看输出
cat /private/tmp/screencapture-nag-remover.stdout
```

## 命令一览

| 命令 | 说明 |
|------|------|
| `--install` | 安装 LaunchAgent（需要 `/bin/bash` 的 FDA 权限） |
| `--uninstall` | 卸载 LaunchAgent |
| `--generate_profile` | 生成 MDM 配置文件（`~/Downloads/macOS_<版本>_DisableScreenCaptureAlerts.mobileconfig`） |
| `--add <bundle_id>` | 手动压制某个 app 的弹窗 |
| `--print` | 打印当前 plist 内容 |
| `--reveal` | 在 Finder 中显示 plist 文件 |
| `--reset` | 初始化空的 plist |
| `-h, --help` | 帮助 |

## 新 app 怎么处理

LaunchAgent 每 24 小时跑一次，但新装的 app 第一次截图时还是会弹一次窗。弹完后会被写进 plist，下次 LaunchAgent 跑的时候就会压到 100 年后。

如果想**即时压制**某个新 app：

```bash
./screencapture-nag-remover.sh --add com.newapp.bundleid
```

查 bundle ID：

```bash
mdls -name kMDItemCFBundleIdentifier /Applications/SomeApp.app
```

## MDM 方式（可选）

macOS 15.1+ 支持通过 MDM 配置文件一次性压制**所有 app** 的截屏弹窗：

```bash
./screencapture-nag-remover.sh --generate_profile
```

生成的 `.mobileconfig` 导入你的 MDM（Jamf / Mosyle / Addigy 等）下发即可。Apple 不允许自助安装这类 profile，只能通过 MDM 推送。

## 与上游的差异

| 改动 | 说明 |
|------|------|
| `MDM_PROFILE` 文件名 | 从写死的 `macOS_15.1_...` 改为根据当前系统版本动态生成 |
| `PayloadDescription` | 加入本机版本号，方便区分不同机器的 profile |
| `_generate_mdm_profile` 保护 | macOS < 15.1 时提示并返回，避免生成无效 profile |
| `killall -q` | 静默模式，避免 `cfprefsd` 不在运行时打 stderr |
| `chmod 644` 目标 | 修正为 `"$AGENT_PLIST"`（上游误写成 `"$PLIST"`） |

## 卸载

```bash
./screencapture-nag-remover.sh --uninstall
```

## 环境要求

- macOS 15 (Sequoia) 或更高
- `/bin/bash` 有 Full Disk Access 权限
- 有 MDM 的话可以用 `--generate_profile` 一劳永逸