# clash_linux

<p align="center">
  <img src="asserts/clash_linux.png" alt="image.png">
</p>

> 当前测试分支已接入 Mihomo 原生 Provider、配置预检、进程健康检查和失败回滚。
> 首次启动会安装项目固定的 Mihomo 稳定版本；建议先在测试环境验证订阅与系统
> 架构，再迁移生产实例。

## 快速开始

在 Linux 服务器上克隆项目后，选择“订阅 URL”或“本地完整配置”其中一种方式。
`init` 会完成配置、环境诊断和首次启动，并在结尾打印下一步操作。

### 使用订阅 URL（推荐）

```bash
git clone https://github.com/lzt2323/clash_linux.git
cd clash_linux

# 只需要安装一次。重开终端后，可在任意目录直接使用 clash 命令。
./clash shell-init

# URL 中常含有 &、? 等字符，务必使用引号。
clash init 'https://example.com/subscription?token=replace-me'
```

URL 会写入本机 `.env`，不会在诊断输出中展示。不要把 `.env`、订阅 token 或
Dashboard Secret 提交到 Git，也不要粘贴到聊天或公开日志。

### 使用本地 Mihomo YAML

```bash
git clone https://github.com/lzt2323/clash_linux.git
cd clash_linux
./clash shell-init

clash init --config ~/config.yaml
```

本地文件必须是完整的 Mihomo YAML。初始化流程会原样保留其中的 `dns`、
`proxy-providers`、`rule-providers` 等字段，并在替换当前配置前执行语法验证。

### 初始化后

```bash
# shell-init 后，重开终端即可在任意目录使用 clash。
# 之后直接修改当前终端的代理环境
clash on
clash off
clash mode rule
clash switch hk
clash test

# 环境和端口诊断（只读，不访问网络）
clash doctor

# 查看 Dashboard 的安全访问指引
clash dashboard
```

安装器只会在当前用户的 `~/.bashrc` 或 `~/.zshrc` 写入一段带标记的加载语句，
不会使用 sudo 或写入 `/etc`；重复安装不会产生重复内容。若不想修改 rc 文件，
可只在当前终端临时加载：

```bash
eval "$(scripts/shell_integration.sh print)"
```

自动识别使用 `$SHELL`。也可以明确选择：

```bash
scripts/shell_integration.sh install --shell bash
scripts/shell_integration.sh install --shell zsh
```

`doctor` 的退出码为 `0` 表示必需项就绪（可能仍有 jq 等可选警告），`1` 表示
存在必须处理的问题，`2` 表示命令参数错误。它会按 Debian/Ubuntu、Fedora/RHEL、
Arch、Alpine、openSUSE 等发行版给出缺失依赖的安装建议。

---

## 控制面板

服务器上的 Dashboard 不应直接开放到公网。使用引导命令生成与你的 controller/API
端口匹配的 SSH 转发命令：

```bash
clash dashboard --host server.example --user alice
```

它会打印类似下面的命令，请在你的电脑（不是服务器）上执行：

```bash
ssh -N -L 9090:127.0.0.1:9090 alice@server.example
```

保持 SSH 会话运行，在你的电脑浏览器打开
[http://127.0.0.1:9090/ui](http://127.0.0.1:9090/ui)。如果本地 9090 已占用，
可指定另一端口：

```bash
clash dashboard --host server.example --user alice --local-port 19090
```

引导脚本会直接显示 Dashboard Secret，方便复制到面板。Secret 相当于控制面板密码，
不要截图、不要发到聊天里、不要提交到 Git。共享服务器上用完建议清屏或关闭终端。

<p align="center">
  <img src="asserts/image.png" alt="image.png">
</p>

<p align="center">
  <img src="asserts/image%201.png" alt="image.png">
</p>

<p align="center">
  <img src="asserts/image%202.png" alt="image.png">
</p>

---

## 终端菜单

项目提供了终端菜单，可以快速切换代理模式和节点，查看网络延迟，适合无ui情况

```bash
proxy menu
```

**切换代理模式**

<p align="center">
  <img src="asserts/image%203.png" alt="image.png">
</p>

**切换节点**

查看当前节点只用看每个group指向哪里，如这个订阅，其他group指向国外流量，国外流量指向卢森堡，so当前节点上卢森堡

<p align="center">
  <img src="asserts/image%204.png" alt="image.png">
</p>

---

## 终端 Shell 集成

加载集成后，`clash` 是当前 Shell 中的轻量包装函数。`on` 和 `off` 能真实修改
父 Shell 的环境；其他命令及参数会透明传给项目根目录的 `./clash`，即使项目
路径或参数包含空格也可正常工作。

```bash
clash on          # 当前 Shell 开启代理
clash off         # 当前 Shell 清除大小写 HTTP/HTTPS/ALL/FTP/SOCKS 等代理变量
clash status      # 查看 Mihomo 和节点状态
clash menu        # 交互式切换模式与节点
clash logs        # 查看最近日志
clash restart     # 重启 Mihomo
clash stop        # 停止 Mihomo，同时清除当前 Shell 的代理变量
```

`clash stop` 会先调用项目 CLI 停止 Mihomo，再清除当前 Shell 的全部常见代理变量。
即使停止失败，变量也仍会清除，同时函数会显示警告并返回原停止命令的非零退出码。
因此不会出现“服务已经不可用，但当前终端仍把请求发往旧代理端口”的隐蔽状态。

卸载只删除安装器管理的标记块，不改动 rc 文件中的其他内容：

```bash
clash shell-uninstall
# 或指定 shell
clash shell-uninstall --shell zsh
```

需要绕过包装函数时，可直接使用项目路径，例如 `./clash status`。长期使用建议直接运行 `clash`，不需要进入项目目录。

### 旧入口兼容

已有部署仍可使用旧脚本入口：

```bash
bash start.sh
bash restart.sh
bash shutdown.sh
```

新安装建议使用 `./clash`，它提供一致的 `init`、`doctor`、`dashboard` 和生命周期
命令。旧版生成的 `proxy_on`、`proxy_off`、`proxy menu` 等快捷命令继续兼容，
但新安装建议统一使用 `clash on`、`clash off` 和 `clash menu`。

---

## Mihomo 架构

### 为什么迁移

项目保留当前适合无桌面 Linux/SSH 环境的安装和命令体验，并把代理内核迁移
到持续维护的 Mihomo，以改善 VLESS/Reality、Hysteria2、TUIC、AnyTLS、
Shadowsocks 2022 等现代协议的兼容性，并使用 Mihomo 原生
`proxy-providers` 处理订阅更新、缓存和健康检查。

Mihomo 提供 Linux 二进制，迁移目标覆盖仓库原有的主要架构：

- Linux x86-64（amd64）
- Linux ARM64（aarch64/arm64）
- Linux ARMv7（armv7）

实际可用架构以所固定 Mihomo 版本的官方 release 产物为准。安装器会固定版本
并校验 SHA-256，不建议在无人验证的情况下自动跟随 alpha 或 latest。

### 弱网与离线安装

安装器会优先使用 `MIHOMO_ARCHIVE` 指定的本地压缩包，其次使用用户缓存
（默认 `~/.cache/clash-linux`），最后才访问 GitHub。成功下载并校验的压缩包会
自动进入缓存，后续重装不再访问网络。项目固定版本的 amd64、arm64、armv7
官方 SHA-256 已随仓库保存。

服务器需要借助现有本地代理下载时：

```bash
MIHOMO_DOWNLOAD_PROXY='http://127.0.0.1:7890' ./clash install
```

完全离线时，可在其他机器下载对应的 `.gz` Release 文件并复制到服务器：

```bash
MIHOMO_ARCHIVE='/path/to/mihomo-linux-amd64-v1.19.29.gz' ./clash install
```

自定义版本或第三方镜像应同时设置 `MIHOMO_SHA256`。已经准备好解压后的 Mihomo
二进制时，可在 `.env` 设置 `MIHOMO_BINARY=/absolute/path/to/mihomo`，启动流程
将完全跳过安装器。

### 配置来源设计

`.env` 中的 `CLASH_URL` 和 `CLASH_CONFIG_FILE` 必须二选一。不要把真实订阅地址、
token 或 `CLASH_SECRET` 提交到 Git。

Provider 模式是 URL 订阅的默认实现：

```bash
export CLASH_URL='https://example.com/subscription?token=replace-me'
export SUBSCRIPTION_MODE='provider'
export SUBSCRIPTION_USER_AGENT='clash-verge/v2.5.2'
export SUBSCRIPTION_INTERVAL='3600'
export SUBSCRIPTION_PROXY='' # 可选，填写 Mihomo 代理或策略组名称
export CLASH_SECRET='replace-with-a-strong-secret'
```

生成器接口如下；它只生成配置，不访问订阅网络：

```bash
bash scripts/generate_mihomo_config.sh provider \
  --url "$CLASH_URL" \
  --output conf/config.yaml \
  --secret "$CLASH_SECRET" \
  --user-agent "$SUBSCRIPTION_USER_AGENT" \
  --interval "$SUBSCRIPTION_INTERVAL"
```

本地 profile 模式用于已有的完整 Mihomo YAML。生成器会原样保留整个文件，
包括 `proxies:` 之前的 `dns`、`proxy-providers`、`rule-providers` 等字段，不再
按文本从 `proxies:` 截断：

```bash
export CLASH_CONFIG_FILE='my-mihomo.yaml'
export SUBSCRIPTION_MODE='local-profile'

bash scripts/generate_mihomo_config.sh local-profile \
  --input "$CLASH_CONFIG_FILE" \
  --output conf/config.yaml
```

`remote-profile` 尚不在首阶段支持范围内。URL 默认按 provider 处理；若服务商
只提供完整远程配置，应先明确评估其来源和合并策略。

### 更新与回滚

当前启动流程为：

1. 把候选配置写入临时文件。
2. 使用 Mihomo `-t` 验证候选配置。
3. 验证成功后停止受 PID 文件管理的旧进程，原子替换 `conf/config.yaml`。
4. 启动后检查进程和 API；失败时恢复 `conf/config.yaml.previous` 并尝试恢复服务。

### 迁移诊断接口

运行时脚本命令如下：

```bash
# 查看选中的二进制和版本
bash scripts/mihomo_runtime.sh binary
bash scripts/mihomo_runtime.sh version

# 验证配置、检查进程/API健康状态
bash scripts/mihomo_runtime.sh validate
bash scripts/mihomo_runtime.sh health

# 日志和 PID
tail -n 100 logs/mihomo.log
cat runtime/mihomo.pid
```

常见排查顺序：

1. 确认 `CLASH_URL` 与 `CLASH_CONFIG_FILE` 没有同时设置。
2. 对 URL 订阅检查 User-Agent、HTTP 状态、重定向和下载代理。
3. 运行 `validate` 区分 YAML/协议错误与网络错误。
4. 检查 `logs/mihomo.log`，再检查 `health` 和 9090 API。
5. 更新失败时继续使用上一份已验证配置，不要删除 provider 缓存后盲目重试。

### 离线验收

测试不需要 root，也不会访问网络：

```bash
bash tests/run.sh
```

它检查所有 shell 脚本语法、provider 关键字段、URL/secret 的 YAML 转义，以及
provider-only 和本地完整 YAML 不被截断。若生成器尚未合入，对应动态用例会明确
显示 `SKIP`；生成器存在且可执行后，会自动执行真实契约测试。
