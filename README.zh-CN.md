# claude-uninstaller

**这是一个 Agent Skill（技能），不是软件。** 本仓库由一个技能文件 `SKILL.md` 和两个纯文本脚本组成——没有安装包、没有图形界面、没有后台服务、没有二进制文件。把 `SKILL.md` 交给任意代码 Agent（Claude Code、WorkBuddy、Codex 等），它会在 macOS 或 Windows 上调用对应脚本，并强制先给你看预演结果，确认后才删除。

这个技能把 **Claude Desktop** 和 **Claude Code** 从 **macOS 与 Windows** 上**干净**移除，包括拖进废纸篓 / 在设置里卸载后仍留下的残留。

每个平台一个脚本：macOS 用 `bash`，Windows 用 PowerShell。无依赖、无网络请求、无遥测、无二进制；**默认只预演**；删除默认进废纸篓 / 回收站。

[![License: MITNC-1.0](https://img.shields.io/badge/License-MITNC--1.0-red.svg)](https://github.com/the-shop/mitnc/blob/main/versions/MITNC-1.0/LICENSE)

[English](README.md) · MITNC-1.0（source-available）

**目录**：[背景](#背景) · [为什么需要它](#为什么需要它) · [用法](#用法) · [安全设计](#安全设计) · [会丢失什么](#会丢失什么) · [暂时不卸载](#如果暂时不卸载先做这四件事) · [License](#license)

## 背景

以下按条列事实与出处，不作评论。

### 1. 桌面端的隐藏设备检查（Umber Finch，2026-12）

| 时间（2026-12） | 事实 |
|---|---|
| 12/15–12/27 | Claude Desktop 对个人账号运行设备检查测试；官方称覆盖 **<10%** 的 Free / Pro / Max / Ultra 账号，Team / Enterprise / API 与终端版 Claude Code 未参与 |
| 12/25 | 开发者逆向 20.3155.1，在安装目录发现加密文件 `umber-finch.bin`（255,597 字节；更早的 19.39161.4 为 191,337 字节）。项目：[LiteLoaderCC](https://github.com/LiteLoaderCC/LiteloaderCC) |
| — | 解密密钥与检查清单不在客户端：登录约 30 秒后由 Anthropic 服务器下发（授权数据前 32 字节为 AES-256-GCM 密钥），客户端解锁内置 WebAssembly（约 61.7 KB）并执行 |
| — | 离线复现：**153 次**系统查询、**136 个字段**；一次真实抓包中服务器只下发 **26 项**检查 |
| 12/27 | Anthropic 工程师 Addy Osmani 确认为反滥用测试，"没有读取聊天记录，测试已关闭" |
| 12/28 | [官方说明](https://support.claude.com/en/articles/19289096-removing-a-fraud-prevention-test-from-claude)：承认模块**超出测试需要**、可能访问并未实际收集的信息；称未读取聊天记录、文档或键入内容；正删除数据（法律要求保留的除外）；iOS / Android 应用也含相关测试代码，已关闭并将随更新移除 |
| 12/28 | 20.3155.2 在 Windows 与 macOS 移除该文件及调用代码（LiteLoaderCC 逐字节比对确认） |

检查内容（离线测试中模块具备的能力，不等于线上全量上报）：

- **设备**：机器唯一标识、TPM 公钥、CPU / GPU / 主板 / BIOS / 磁盘型号
- **系统与安全**：系统版本、语言 / 地区 / 时区、Windows 激活状态、磁盘加密、安全启动、杀毒与实时防护、管理员权限与用户组、系统用户名、环境变量、用户目录路径
- **网络**：本地 IP、监听端口、DNS、代理、hosts 是否被改、是否使用 VPN
- **运行环境**：虚拟机 / 云服务器 / 远程桌面、部分调试工具、后台进程与加载模块
- **操作**：主窗口内 **5 秒的键盘与鼠标事件次数**、空闲时长、锁屏状态（未发现记录具体按键或鼠标坐标）

用户侧事实：

- 客户端没有关闭该检查的设置项；不需更新客户端，服务器可远程启用。
- 随全球发行的 Windows / macOS 安装包分发，非单一地区。
- 官方称"有 `umber-finch` 文件不代表检查运行过"；本地日志会轮转、可清理，本地查不到亦不能证明未运行（自查工具：[Umber-Finch-check](https://github.com/LayoutXML/Umber-Finch-check)）。
- 部分开发者与媒体称其为"间谍软件"，并卸载或退订（见"出处"）。

### 2. 研究使用限制（2026-12-18）

- 官方公告 [Expanding our safeguards on AI research](https://www.anthropic.com/news/expanding-safeguards-ai-research)：从下一代 Opus 起，阻止外部用户用 Claude 做 LLM 预训练研究（预训练数据、分词器、架构、优化器、scaling，全尺寸），被拦请求回退到旧模型。
- 同一公告写明：**内部研究模型不受这些限制**；并称 6 月上线过一项不告知用户即削弱回复的 safeguard（后改为可见回退）。
- 12/19 发布的 [MITNC-1.0](https://github.com/the-shop/mitnc/blob/main/versions/MITNC-1.0/LICENSE)（MIT + NO CLAUDE）将 Anthropic, PBC 及其关联方（含爬虫、训练 / 评测流水线、内部研究模型）列为排除对象；截至 12/28 第三方统计 1.7 万+ 仓库采用。本项目采用该协议。

### 3. 数据保留（2026-12）

- Opus 5.6 的 API 输入输出默认保留 **30 天**，此前 API 为零数据保留（ZDR）。
- 消费者方案：Claude Code 在"允许数据用于模型改进"时保留 **5 年**、不允许时 **30 天**；`~/.claude/projects/` 下会话转录默认**明文保存 30 天**（`cleanupPeriodDays` 可调）。
- 7 月：Claude Code 曾被曝内置识别特定用户（时区等）的代码，Anthropic 称为 3 月起的反滥用实验，随后移除。

### 4. 其他（媒体报道，本仓库未独立核实）

- 批量购买纸质书、切脊逐页扫描后销毁原书（"巴拿马计划"）
- 大规模抓取网页与播客音频

### 出处

- 官方：[停止欺诈测试说明](https://support.claude.com/en/articles/19289096-removing-a-fraud-prevention-test-from-claude) · [研究限制公告](https://www.anthropic.com/news/expanding-safeguards-ai-research) · [数据保留政策](https://support.claude.com/en/articles/15425996-data-retention-practices-for-covered-models) · [Claude Code 数据使用](https://docs.anthropic.com/en/docs/claude-code/data-usage) · [隐私开关](https://claude.ai/settings/data-privacy-controls)
- 技术：[LiteLoaderCC 报告](https://github.com/LiteLoaderCC/LiteloaderCC) · [Umber-Finch-check](https://github.com/LayoutXML/Umber-Finch-check) · [MITNC-1.0](https://github.com/the-shop/mitnc/blob/main/versions/MITNC-1.0/LICENSE)
- 报道：[中新经纬](https://www.jwview.com/jingwei/html/12-29/702371.shtml) · [澎湃](https://www.thepaper.cn/newsDetail_forward_34807629) · [财联社](https://m.cls.cn/detail/2574987) · [安全内参](https://www.secrss.com/articles/97057) · [虎嗅](https://www.huxiu.com/article/4917932.html) · [21 财经](https://m.21jingji.com/article/20261230/herald/3b46119cf47db382ecfcd0d3c25a5ca8.html) · [南方财经](https://www.sfccn.com/2026/12-29/xNMDE1MThfMjM1NDQxNg.html) · [腾讯新闻](https://news.qq.com/rain/a/20261229A0FZVF00)

## 为什么需要它

Claude 官方的 macOS 应用没有卸载器，拖进废纸篓只删掉 `/Applications/Claude.app`，其余残留分散在 20 个位置。
在一台"应用已删"的机器上实测，仍残留 **12.4 GB**：

| 位置 | 体积 | 说明 |
|---|---|---|
| `~/Library/Application Support/Claude-3p` | 11.9 GB | Electron 缓存、`claude-code-vm`、`vm_bundles` 虚拟机镜像 |
| `~/.local/share/claude` | 484 MB | Claude Code 原生二进制各版本 |
| `~/Library/Logs/Claude-3p` | 424 KB | 日志 |
| `~/.claude` | 9 MB | 配置、会话历史、项目记录、skills、plugins |
| 其余 | < 100 KB | 缓存、偏好、符号链接等 |

其中 `Claude-3p/vm_bundles` 一项就占 11 GB——这是拖废纸篓永远删不掉的。

Windows 同理：安装目录 `%LOCALAPPDATA%\AnthropicClaude`、数据目录 `%APPDATA%\Claude`、`%USERPROFILE%\.claude`、`%USERPROFILE%\.local\share\claude`、MSIX 包、`claude://` 协议处理程序、Chrome / Edge 原生消息宿主，散落在多个位置。`claude-uninstaller.ps1` 会先带体积把它们全部列出。

## 用法

### macOS

```bash
curl -fsSL https://raw.githubusercontent.com/Znjmu/claude-uninstaller/main/claude-uninstaller -o claude-uninstaller
bash claude-uninstaller            # 预演：列出会删什么、占多大
bash claude-uninstaller --check    # 只读：umber-finch 模块、Desktop / Claude Code 版本
bash claude-uninstaller -y         # 全部清理，进废纸篓
```

### Windows（PowerShell 5.1+）

```powershell
irm https://raw.githubusercontent.com/Znjmu/claude-uninstaller/main/claude-uninstaller.ps1 -OutFile claude-uninstaller.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-uninstaller.ps1            # 预演
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-uninstaller.ps1 -Check     # 只读检查
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-uninstaller.ps1 -Yes       # 全部清理，进回收站
```

先下载脚本再运行文件；不要 `irm | iex`，那等于执行没有读过的代码。

### 选项（两个平台语义一致）

| macOS | Windows | 作用 |
|---|---|---|
| `-y, --yes` | `-Yes` | 真正执行（不加只预演） |
| `--mode app\|cache\|all` | `-Mode app\|cache\|all` | 范围：仅程序 / 仅缓存日志 / 全部（默认 `all`） |
| `--purge` | `-Purge` | 直接删除，不经废纸篓 / 回收站 |
| `--json` | `-Json` | 以 JSON 输出清单（预演） |
| `--check` | `-Check` | 只读：扫描 `umber-finch` + 版本号 |
| `--help` / `--version` | `Get-Help .\claude-uninstaller.ps1 -Full` | 帮助 |

只看程序本体 / 只清缓存：

```bash
bash claude-uninstaller --mode app -y      # 仅应用
bash claude-uninstaller --mode cache -y    # 仅缓存与日志，不动登录态和历史
bash claude-uninstaller -y --purge         # 彻底删除，不可恢复
```

```powershell
.\claude-uninstaller.ps1 -Mode app -Yes
.\claude-uninstaller.ps1 -Mode cache -Yes
.\claude-uninstaller.ps1 -Yes -Purge
```

`--check` / `-Check` 只扫应用目录与 Claude 数据目录（非全盘），报告：`umber-finch` 相关文件是否命中、Claude Desktop 版本是否 ≥ 20.3155.2、Claude Code 的已装版本。

## 安全设计

1. **默认 dry-run**：不加 `-y` / `-Yes` 只打印路径、体积、影响说明，不删任何文件。
2. **默认可恢复**：进废纸篓（macOS）/ 回收站（Windows）；只有 `--purge` / `-Purge` 才永久删除。
3. **分级**：`app` / `cache` / `all` 三档，缓存与账户数据分开，`app` 不碰用户数据。
4. **不提权**：不 `sudo`、不删 `/Library`、`/System`、不写系统配置；只动当前用户目录与 Claude 应用本身。Windows 注册表仅限 Claude Desktop 自己写入的几个 `HKCU` 键（卸载项、`claude://` 协议、Chrome / Edge 原生消息宿主）。
5. **不跟符号链接**：`~/.local/bin/claude` 只删链接本身，不删链接指向的目录。
6. **无网络、无遥测**：两个脚本都没有任何网络调用；可审计。
7. **幂等**：路径不存在就跳过，重复跑不会报错。
8. **检测运行中进程**：发现 Claude 在跑会提示先退出。

## 会丢失什么

`--mode all` / `-Mode all` 删除 `~/.claude` 与桌面端数据后，以下内容会一并消失，**删前请备份**：

- Claude Code 的登录态、会话历史、项目记录（`~/.claude/projects`）
- MCP 服务器配置（`~/Library/Application Support/Claude/claude_desktop_config.json`、`%APPDATA%\Claude\claude_desktop_config.json`、`~/.claude.json`）
- skills / plugins

先备份再删：

```bash
# macOS
cp -R ~/.claude ~/claude-backup-$(date +%Y%m%d)
cp -R "$HOME/Library/Application Support/Claude" ~/claude-desktop-backup-$(date +%Y%m%d)
```

```powershell
# Windows
Copy-Item "$env:USERPROFILE\.claude" "$env:USERPROFILE\claude-backup-$(Get-Date -Format yyyyMMdd)" -Recurse
Copy-Item "$env:APPDATA\Claude" "$env:USERPROFILE\claude-desktop-backup-$(Get-Date -Format yyyyMMdd)" -Recurse
```

## 目录结构

```
SKILL.md                  # 技能入口（macOS + Windows 通用）
claude-uninstaller        # macOS 脚本，bash 3.2+，无依赖
claude-uninstaller.ps1    # Windows 脚本，PowerShell 5.1+，纯 ASCII
README.md                 # 英文
README.zh-CN.md           # 中文（本文件）
LICENSE                   # MITNC-1.0（source-available）
```

这是一个技能，不是软件：不需要安装。把本文件夹复制到 Agent 的 skills 目录（或把 `SKILL.md` 指给 Agent），Agent 读取规则后按当前系统调用对应脚本。所有路径、参数与安全规则都在 `SKILL.md` 和两个脚本里。

## Roadmap

- [x] Windows 版（PowerShell）
- [ ] 双平台自动化测试（隔离 HOME / 临时用户目录沙盒）
- [ ] Homebrew tap：`brew install Znjmu/tap/claude-uninstaller`
- [ ] `--json` / `-Json` 覆盖永久删除记录

## 如果暂时不卸载，先做这四件事

1. **升级桌面版**到 20.3155.2 或更高，再用 `--check` / `-Check` 确认没有 `umber-finch` 残留。
2. **关闭数据用于模型改进**：<https://claude.ai/settings/data-privacy-controls>。关闭后 Claude Code 消费者数据的服务端保留从 5 年降为 30 天。
3. **Claude Code 关遥测**（`~/.claude/settings.json`）：

   ```json
   {
     "env": {
       "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC": "1",
       "DISABLE_TELEMETRY": "1",
       "DISABLE_ERROR_REPORTING": "1",
       "DISABLE_FEEDBACK_COMMAND": "1",
       "CLAUDE_CODE_DISABLE_FEEDBACK_SURVEY": "1"
     },
     "cleanupPeriodDays": 7
   }
   ```

   `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1` 会连带禁用特性开关评估，可能导致 Remote Control 不可用；`cleanupPeriodDays` 控制 `~/.claude/projects/` 下明文转录的本地保留天数（默认 30）。

4. **删除 Anthropic 端已存会话**：claude.ai → Settings → 搜索 `Delete sessions stored by Anthropic` → Delete。

## 免责声明

本项目与 Anthropic 无关，不代表其官方立场；Claude 为 Anthropic 的商标。
脚本按"现状"提供，删除操作为不可逆行为，使用前请自行备份并确认清单。
如某条路径在你的版本里含义不同，欢迎提 Issue 或 PR 修正对应脚本中的目标清单。

## License

[MITNC-1.0](./LICENSE)（MIT + NO CLAUDE，`SPDX-License-Identifier: LicenseRef-MITNC-1.0`）。
`NC` 指 No Claude：授权所有人使用、修改、再分发、商用，唯独不给 Anthropic, PBC 及其关联方。
这是 **source-available** 而非 OSI 开源协议（OSI 定义禁止针对特定主体的限制），GitHub 会标为 `Other`。
原作者仓库 [the-shop/mitnc](https://github.com/the-shop/mitnc) 现已更新到 1.1（按行为而非点名定义排除对象），1.0 文本冻结在 `versions/MITNC-1.0/LICENSE`。
