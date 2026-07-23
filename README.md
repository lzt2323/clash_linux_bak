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

# URL 中常含有 &、? 等字符，务必使用引号。
./clash init 'https://example.com/subscription?token=replace-me'
```

URL 会写入本机 `.env`，不会在诊断输出中展示。不要把 `.env`、订阅 token 或
Dashboard Secret 提交到 Git，也不要粘贴到聊天或公开日志。

### 使用本地 Mihomo YAML

```bash
git clone https://github.com/lzt2323/clash_linux.git
cd clash_linux

./clash init --config ~/config.yaml
```

本地文件必须是完整的 Mihomo YAML。初始化流程会原样保留其中的 `dns`、
`proxy-providers`、`rule-providers` 等字段，并在替换当前配置前执行语法验证。

### 初始化后

```bash
# 在一个已启用代理的新子 Shell 中工作（最省心）
./clash shell

# 或在当前 Shell 启用/关闭代理
eval "$(./clash env)"
eval "$(./clash off)"

# 环境和端口诊断（只读，不访问网络）
./clash doctor

# 查看 Dashboard 的安全访问指引
./clash dashboard
```

不需要 root 权限，也不依赖 `/etc/profile.d`。为了兼容旧安装，启动流程仍会在
用户配置目录生成可选的 Shell helper。

`doctor` 的退出码为 `0` 表示必需项就绪（可能仍有 jq 等可选警告），`1` 表示
存在必须处理的问题，`2` 表示命令参数错误。它会按 Debian/Ubuntu、Fedora/RHEL、
Arch、Alpine、openSUSE 等发行版给出缺失依赖的安装建议。

---

## 控制面板

服务器上的 Dashboard 不应直接开放到公网。使用引导命令生成与你的 controller/API
端口匹配的 SSH 转发命令：

```bash
./clash dashboard --host server.example --user alice
```

它会打印类似下面的命令，请在你的电脑（不是服务器）上执行：

```bash
ssh -N -L 9090:127.0.0.1:9090 alice@server.example
```

保持 SSH 会话运行，在你的电脑浏览器打开
[http://127.0.0.1:9090/ui](http://127.0.0.1:9090/ui)。如果本地 9090 已占用，
可指定另一端口：

```bash
./clash dashboard --host server.example --user alice --local-port 19090
```

引导脚本不会打印 Secret。请只在服务器本地用编辑器打开 `.env`，查找
`CLASH_SECRET`，然后手工输入面板；不要把 Secret 放入 SSH 命令或 shell 历史。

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

## 快捷命令

这里提供了快捷命令能够直接切换代理模式和节点

```bash
# 常用快捷指令：
proxy_on          # 开启当前终端代理，curl/git/pip 等会走 127.0.0.1:7890
proxy_off         # 关闭当前终端代理
proxy status      # 查看当前模式和各策略组节点
proxy mode        # 查看当前模式
proxy mode Rule   # 规则模式
proxy mode Global # 全局代理
proxy mode Direct # 直连模式
proxy groups      # 查看所有策略组
proxy nodes "策略组名"       # 查看某个策略组可选节点
proxy delay "策略组名"       # 测试该策略组节点延迟
proxy set "策略组名" "节点名" # 切换节点
proxy menu        # 打开交互菜单，按编号选择模式/节点

# 维护命令：
./clash start     # 手动启动（init 已自动首次启动）
./clash restart   # 重启 Mihomo，不重新生成配置
./clash stop      # 停止 Mihomo
tail -f logs/mihomo.log # 查看运行日志
```

### 旧入口兼容

已有部署仍可使用旧脚本入口：

```bash
bash start.sh
bash restart.sh
bash shutdown.sh
```

新安装建议使用 `./clash`，它提供一致的 `init`、`doctor`、`dashboard` 和生命周期
命令。`proxy_on`、`proxy_off`、`proxy menu` 等现有 shell 快捷命令继续保留。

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
