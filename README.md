# agy · 在 Codex 里问 Antigravity

让 Antigravity 独立评估技术方案或审查代码，再由 Codex 核对证据，把结论带回当前对话。

> 问问 agy，这两种缓存方案怎么选？如果你们意见不同，告诉我原因。

> 让 agy 审查刚才的改动，重点看并发和边界条件。你验证它指出的问题，先别改代码。

## 只安装 agy

准备好 Codex、Python 3.9+ 和已登录的 [Google Antigravity CLI](https://antigravity.google/docs/getting-started/?tab=cli)。运行 `agy models` 检查账号可用的模型，未登录时运行 `agy login`。每个人使用自己的账号和额度。

下载并解压仓库 ZIP，或克隆仓库。在包含 `install.py` 的目录执行以下命令。

```sh
python3 install.py
```

也可以用 Codex 打开解压后的文件夹，直接说「请检查 install.py，运行它，只安装本仓库的 agy 技能」。

安装全程离线，只把技能说明、界面信息、调用脚本和许可证复制到 `~/.codex/skills/agy/`。设置了 `CODEX_HOME` 时使用该目录下的 `skills/agy/`。安装器不会下载 CLI、安装其他技能、改写配置或覆盖同名的不同版本。运行脚本只依赖 Python 标准库。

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

## 发送范围

每次真实调用会把选中的材料提交给 Antigravity。发送前检查项目的外发要求，去掉凭据、个人数据和无关代码。脚本只拦截部分常见敏感模式。可以先要求 Codex 用 `--dry-run` 展示将要发送的内容。

- 脚本只接收标准输入中的 UTF-8 文本，单次最多 96 KiB。它不会主动收集整个仓库或聊天记录。
- 每次在空临时目录启动独立的 [CLI 会话](https://antigravity.google/docs/cli/headless/)，用[会话权限规则](https://antigravity.google/docs/permissions/?tab=cli)拒绝模型工具读写文件、执行命令、访问 URL 或调用 MCP。CLI 自身仍使用本机账号、配置与会话存储。
- 只有成功的最终答复会作为意见返回。超时不自动重发。审查将受所选材料限制，关键发现仍需本地验证。

## 更新与卸载

重复运行安装命令会保留相同版本。通过 `install.py` 安装后，用原安装包运行以下命令可卸载该版本，更新时再从新版本运行安装命令。

```sh
python3 install.py --uninstall
```

若目录包含修改、额外文件或符号链接，安装器会停止。先核对内容并将需要保留的目录移到技能目录之外，再安装新版本。卸载不会删除 Google CLI、账号或其他技能。

## 开发与验证

[技能入口](skills/agy/SKILL.md)和[调用脚本](skills/agy/scripts/consult.py)位于 `skills/agy/`。本项目使用 macOS 和 agy 1.6.4 做过实际调用验证。以下测试不要求安装或登录 agy。

```sh
python3 -B -m unittest discover -s tests -v
printf '%s\n' '单机配置文件如何避免写入中断？' | python3 skills/agy/scripts/consult.py ask --dry-run
printf '%s\n' 'def can_fulfill(stock, quantity):' '    return 0 < quantity < stock' | python3 skills/agy/scripts/consult.py review --dry-run
```

## 许可

本项目采用 [MIT 许可证](LICENSE)。这是一个独立的社区项目，未捆绑 Google Antigravity CLI 或 OpenAI Codex。
