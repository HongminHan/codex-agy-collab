# codex-agy-collab

在 Codex 里用 `$agy` 请 Antigravity 独立评估技术方案或审查代码，再由 Codex 核对证据，把结论带回当前对话。技能用纯 Bash 实现，无需 Python、Node.js 或 jq。

> 问问 agy，这两种缓存方案怎么选？如果你们意见不同，告诉我原因。

> 让 agy 审查刚才的改动，重点看并发和边界条件。你验证它指出的问题，先别改代码。

## 只安装 agy

准备好 Codex、Bash 3.2+ 和已登录的 [Google Antigravity CLI](https://antigravity.google/docs/getting-started/?tab=cli)。每个人使用自己的账号和额度。安装后的咨询、审查和预览用 Bash 内建功能处理数据，唯一调用的外部程序是 `agy`。

**从 ZIP 安装**　解压分享包 `codex-agy-collab.zip`，或从 [GitHub 仓库](https://github.com/HongminHan/codex-agy-collab) 的 **Code → Download ZIP** 下载源码并解压。在包含 `install.sh` 的目录执行以下命令。

```sh
bash install.sh
```

也可以用 Codex 打开解压后的文件夹，直接说「请检查并运行 install.sh，只安装本仓库的 agy 技能」。

**从 Git 安装**　已配置 GitHub SSH 的用户可以直接克隆并安装。

```sh
git clone git@github.com:HongminHan/codex-agy-collab.git
cd codex-agy-collab
bash install.sh
```

安装和卸载使用 macOS 或 Linux 常见的文件命令，全程离线。安装器只把技能说明、界面信息、调用脚本和许可证复制到 `~/.codex/skills/agy/`，并在其中创建空工作目录 `empty/`。设置了 `CODEX_HOME` 时使用该目录下的 `skills/agy/`。安装器不会下载 CLI、安装其他技能、改写配置或覆盖同名的不同版本。

真实调用前运行 `agy models` 确认模型可用，未登录时运行 `agy login`。

在 Codex 的新对话中输入 `$agy`。如果尚未显示，重启 Codex 后再试。第一次可以先用这句话检查安装，不消耗模型额度。

> `$agy` 用 `--dry-run` 预览发给模型的问题「单机保存 200 条配置，JSON 和 SQLite 选哪个？」，不要实际发送。

## 常用说法

| 目的 | 在 Codex 中输入 |
| --- | --- |
| 第二意见 | `问问 agy，刚才两个方案各自最大的风险是什么？` |
| 按需咨询 | `这次重构如果查完代码还有关键取舍拿不准，就问 agy。` |
| 审查变更 | `$agy 只审查暂存区的修改，给出能复现问题的输入。` |
| 指定模型 | `让 agy 列出可用模型，我选好再发。` |

默认沿用 CLI 的当前模型。需要指定时，在请求中写上 `agy models` 列出的模型 ID。单独安装本技能不会让普通开发任务自动外发代码。

咨询默认等待 300 秒，代码审查默认等待 600 秒。需要更长时间时可以说「让 agy 审查，超时设为 900 秒」，对应脚本参数 `review --timeout 900`。可选 1 至 86400 的整数秒，从启动 CLI 开始计时。超时或收到中断信号时，脚本会终止本次调用的本地进程组，不自动重发。已发出的请求仍可能消耗额度。

## 发送范围

每次真实调用会把选中的材料提交给 Antigravity。发送前检查项目的外发要求，去掉凭据、个人数据和无关代码。可以先要求 Codex 用 `--dry-run` 展示将要发送的内容。

- 脚本只接收标准输入中的 UTF-8 文本，单次最多 96 KiB。它不会主动收集整个仓库或聊天记录。
- 脚本会检查常见凭据赋值、带密码的连接串和敏感文件名。可以提交 `.env.example`、`.env.sample` 和 `.env.template` 的变更，文件内容仍会检查。请在发送前自行核对，过滤规则可能漏报或误报。
- 每次在独立于项目的空目录启动新的 [CLI 会话](https://antigravity.google/docs/cli/headless/)，用[会话权限规则](https://antigravity.google/docs/permissions/?tab=cli)拒绝模型工具读写文件、执行命令、访问 URL 或调用 MCP。CLI 自身仍使用本机账号、配置与会话存储。
- 脚本通过标准输入发送单条消息，保留成功的最终 JSON 事件。Codex 从 `result.response` 读取意见并核验。审查范围限于提交的材料。

## 更新与卸载

重复运行安装命令会保留相同版本。通过 `install.sh` 安装后，用原安装包运行以下命令可卸载该版本，更新时再从新版本运行安装命令。

```sh
bash install.sh --uninstall
```

若已有旧版、修改、额外文件或符号链接，安装器会停止。核对后将原来的 `agy` 目录移到 `skills` 目录之外备份，再运行 `bash install.sh`。卸载不会删除 Google CLI、账号或其他技能。

同一目录同时只允许一个安装或卸载任务。若断电或强制退出后提示安装锁被占用，确认相关任务都已停止，再用 `rmdir` 移除报错中标明的空目录 `.install-agy.lock`。若有未完成的安装，先将残留的 `agy` 目录移出备份。

## 开发与验证

[技能入口](skills/agy/SKILL.md)和[调用脚本](skills/agy/scripts/consult.sh)位于 `skills/agy/`。离线测试覆盖 macOS Bash 3.2 和 Linux Bash 5.2，真实调用在 macOS 上使用 agy 1.6.4 验证。直接从源码调用时若没有 `empty/`，脚本使用系统的 `mktemp`、`rmdir` 管理临时目录。

脚本按行解析 CLI 的 JSON 事件，接受字段换序、额外字段和格式空白。只接受 `init`、`step_update` 和最后唯一的 `result`。出现未知事件、重复键、转义键名、超过 64 层的嵌套、无效结果或 CLI 非零退出时，脚本会报错，不返回部分答复。

以下测试使用临时用户目录和模拟 CLI，不要求安装或登录 agy。

```sh
bash tests/run.sh
printf '%s\n' '单机配置文件如何避免写入中断？' | bash skills/agy/scripts/consult.sh ask --dry-run
printf '%s\n' 'can_fulfill() { (( $2 > 0 && $2 < $1 )); }' | bash skills/agy/scripts/consult.sh review --dry-run
```

## 生成分享包

在仓库根目录运行以下命令，从当前提交生成 `dist/codex-agy-collab.zip`。解压后的顶层目录为 `codex-agy-collab/`，不包含 Git 历史和未提交的改动。

```sh
mkdir -p dist
git archive --format=zip --prefix=codex-agy-collab/ -o dist/codex-agy-collab.zip HEAD
```

## 许可

本项目采用 [MIT 许可证](LICENSE)。这是一个独立的社区项目，未捆绑 Google Antigravity CLI 或 OpenAI Codex。
