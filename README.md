# ops-toolkit

一套面向 Linux 运维场景的轻量级 Shell 工具集：系统信息采集、日志清理、磁盘监控告警。
纯 Bash 实现，零第三方依赖，可直接 `git clone` 后在任意 Linux 服务器运行，适合作为
运维自动化、面试作品集的入门工程。

---

## ✨ 功能特性

| 命令 | 作用 | 亮点 |
|------|------|------|
| `sysinfo` | 采集 CPU / 内存 / 磁盘 / 网络 | 支持 `-f json` 输出，便于被监控平台二次消费 |
| `logclean` | 按时间 / 大小清理旧日志 | 默认 `dry-run` 安全预览，绝不误删 |
| `disk-monitor` | 磁盘使用率监控与告警 | 超阈值自动推送钉钉 webhook，自带进程锁防并发 |

**工程化亮点（面试加分项）：**
- 严格模式 `set -euo pipefail`，杜绝“静默失败”
- 统一入口 + 子命令模式（类似 `git` / `docker`），易扩展
- 公共函数库 `lib/common.sh`：日志、报错、依赖检查、进程锁、告警复用
- 参数解析用 `getopts` + 长选项，对错误输入友好提示
- 破坏性操作一律默认“预览”，符合运维安全规范
- 配套 README / LICENSE / .gitignore / 冒烟测试，仓库可直接开源

---

## 📁 目录结构

```
ops-toolkit/
├── bin/                 # 可执行脚本
│   ├── ops.sh           # 统一入口（子命令分发）
│   ├── sysinfo.sh       # 系统信息采集
│   ├── logclean.sh      # 日志清理
│   └── disk-monitor.sh  # 磁盘监控告警
├── lib/
│   └── common.sh        # 公共函数库（被所有脚本 source）
├── config/
│   └── ops.conf.example # 配置示例（复制为 ops.conf 生效）
├── tests/
│   └── smoke.sh         # 冒烟测试
├── README.md
├── LICENSE
└── .gitignore
```

---

## 🚀 安装与快速开始

```bash
git clone <your-repo>/ops-toolkit.git
cd ops-toolkit
chmod +x bin/*.sh tests/*.smoke.sh

# 跑一下冒烟测试，确认环境没问题
bash tests/smoke.sh

# 复制配置并按需修改（可选）
cp config/ops.conf.example config/ops.conf
```

### 常用命令

```bash
# 系统信息（人类可读）
./bin/ops.sh sysinfo

# 系统信息（机器可读，适合被采集）
./bin/ops.sh sysinfo -f json

# 日志清理预览（只看不删，默认行为）
./bin/ops.sh logclean --dry-run -d 7 -p '*.log'

# 真正删除 30 天前、且大于 500M 的日志
./bin/ops.sh logclean --apply -d 30 -s 500M

# 磁盘监控（阈值 80%，超了推钉钉）
./bin/ops.sh disk-monitor -t 80

# 只盯某个挂载点，本地调试不真发告警
./bin/ops.sh disk-monitor -t 90 -m /data --no-alert
```

---

## ⚙️ 配置

复制 `config/ops.conf.example` 为 `config/ops.conf`：

```bash
ALERT_WEBHOOK=""      # 钉钉/企微机器人 webhook；留空则只本地提示
LOG_DIRS="/var/log"   # 日志清理默认目录（可被 -D 覆盖）
DISK_THRESHOLD=80     # 磁盘监控默认阈值（%）
```

> ⚠️ `config/ops.conf` 已在 `.gitignore` 中，不会提交，避免泄露 webhook 凭证。

---

## ⏰ 接入 crontab（定时任务）

这是三个脚本最常见的生产用法。编辑当前用户 crontab：

```bash
crontab -e
```

```cron
# 每 30 分钟检查一次磁盘，超 85% 告警
*/30 * * * * /path/ops-toolkit/bin/ops.sh disk-monitor -t 85 >> /var/log/ops-disk.log 2>&1

# 每天凌晨 3 点清理 /var/log 下 7 天前的 .log
0 3 * * * /path/ops-toolkit/bin/ops.sh logclean --apply -d 7 -p '*.log' -D /var/log >> /var/log/ops-clean.log 2>&1
```

**crontab 要点（面试常问）：**
- 五个字段分别是 `分 时 日 月 周`
- 命令用**绝对路径**，cron 的环境变量极少，别依赖 `PATH`
- 输出重定向到日志，否则 cron 会把输出当邮件发给你
- 重任务要配进程锁（本项目 `disk-monitor` 已内置 `flock`，防止上一次没跑完下一次又起）

---

## 🧠 设计思路（为什么这么写）

1. **统一入口 + 子命令**：用户只需记一个 `ops.sh`，新增工具只加 `bin/xxx.sh` + 一行 `case`，
   扩展成本极低，也显得工程化、有规划。
2. **公共函数库**：日志、报错、依赖检查、锁、告警全部抽到 `common.sh`，子脚本只写业务逻辑，
   避免复制粘贴、风格不一。
3. **严格模式 + 早失败**：`set -euo pipefail` + `require_cmd` + 目录校验，问题在最早暴露，
   而不是跑到一半才崩。
4. **安全优先**：`logclean` 默认 `dry-run`；任何删除前先让人看到清单。这是运维的底线。
5. **可观测 / 可集成**：`sysinfo -f json` 输出结构化数据，方便被 Prometheus、自研平台采集；
   `disk-monitor` 的 webhook 让告警直接进群，闭环。

---

## 🎯 面试可体现的考点

- Bash 严格模式与防御性编程
- `getopts` 参数解析、长选项处理
- 管道与文本处理（`awk` / `sed` / `find`）
- 进程锁 `flock` 解决 cron 并发
- `/proc` 文件系统与系统命令（`free` / `df` / `loadavg`）的取舍
- 配置外置、日志分级、告警解耦
- 工程化意识：目录结构、README、LICENSE、.gitignore、测试

---

## 🔧 扩展方向

- [ ] `sysinfo` 增加历史趋势（采集后写入时序文件）
- [ ] `logclean` 支持压缩归档而非直接删除（`logrotate` 思路）
- [ ] `disk-monitor` 支持邮件告警（SMTP）
- [ ] 增加 `health-check.sh`：端口探活 / 进程存活检查
- [ ] 单元测试用 `bats` 框架
