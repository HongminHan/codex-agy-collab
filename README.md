# codex-agy-collab

在 Codex 里用 `$agy` 调用 Antigravity，或用 `$grok` 调用 Grok Build。两个技能都能评估方案、审查代码、对照多张截图和[根据文字生成图片](#文生图)。`$agy` 还可以[理解音频、转写语音和审查视频](#音频理解语音转写和视频审查)。可以只装一个，也可以让两家独立完成同一项受支持的任务。

**通常只需准备所选服务的 CLI 并登录。** 咨询、代码审查、生图和音视频处理使用纯 Bash 与系统命令。看图优先复用现有运行时，也能使用 Bash 和系统文件工具。无需另装 Node.js、npm 包、Python、jq 或 FFmpeg，安装器不会下载软件或修改全局配置。

> 问问 agy，这两种缓存方案怎么选？如果你们意见不同，告诉我原因。

> 让 Grok Build 审查刚才的改动，重点看并发和边界条件。你验证它指出的问题，先别改代码。

> 让 agy 和 grok 各生成一张 3:2 的复古收音机产品照，用相同的提示词。保存到当前目录，给我看两张原图。

## 按需安装

适用于本地 macOS 或 Linux，需要 Codex、Bash 3.2+、常见系统命令和所选服务已登录的 CLI。每个人使用自己的账号和额度。看图需要该 CLI 在 ACP v1 中声明支持图片，生图需要 CLI 和账号开放原生生图工具。原生 Windows PowerShell 未适配。

| Codex 入口 | 所需命令行工具 | 检查可用模型 | 登录 |
| --- | --- | --- | --- |
| `$agy` | [Google Antigravity CLI](https://antigravity.google/docs/getting-started/?tab=cli) | `agy models` | `agy login` |
| `$grok` | [Grok Build CLI](https://docs.grok.com/build/overview) | `grok models` | `grok login` |

收到 `codex-agy-collab.zip` 后直接解压，进入包含 `install.sh` 的目录。使用分享包无需 Git。也可以取 [GitHub 源码 ZIP](https://github.com/HongminHan/codex-agy-collab/archive/refs/heads/main.zip) 或克隆已发布的版本。

```sh
git clone git@github.com:HongminHan/codex-agy-collab.git
cd codex-agy-collab
```

**默认只安装 `$agy`**

```sh
bash install.sh
```

**单独安装 `$grok`**

```sh
bash install.sh grok
```

两者都需要时分别执行上面两条命令。已有 `$agy` 时可直接加装 `$grok`。也可以用 Codex 打开解压后的文件夹，告诉它「请检查并运行 `bash install.sh grok`，只安装 Grok 技能」。

安装和卸载使用 macOS 或 Linux 常见的文件命令，全程离线。技能位于 `~/.codex/skills/agy/` 或 `~/.codex/skills/grok/`。设置了 `CODEX_HOME` 时安装到其 `skills/` 下。请在本地文件系统中使用安装器。它会复制公共脚本、创建工作目录和占用标记，不会下载 CLI、改写配置或覆盖其他版本。

脚本优先查找 `~/.local/bin/` 下对应的可执行文件。Grok 还会尝试 `~/.grok/bin/grok`，最后查找 `PATH` 中的命令。若 CLI 装在自定义位置，可在单次命令前设置 `CODEX_AGY_CLI=/绝对路径/agy` 或 `CODEX_GROK_CLI=/绝对路径/grok`，无需修改 `PATH`。

## 第一次使用

在安装后的技能目录运行 `bash scripts/consult.sh doctor`。也可以直接告诉 Codex「运行 $agy 的 doctor，然后只预览问题，不发送」。使用 Grok 时换成 `$grok`。以下以默认安装的 agy 为例。

```bash
skill="${CODEX_HOME:-$HOME/.codex}/skills/agy"
bash "$skill/scripts/consult.sh" doctor
printf '%s\n' '如何避免配置文件写到一半中断？' | bash "$skill/scripts/consult.sh" ask --dry-run
```

`doctor` 仅检查本机的 CLI 路径、Bash 版本和媒体处理所需的本地环境。它不启动服务 CLI，也不验证账号和模型能力。即使尚未安装服务 CLI，也能本地预览。

在 Codex 新对话中输入 `$agy` 或 `$grok`。如果尚未显示，重启 Codex 后再试。如果所在客户端只读取[官方文档列出的用户技能目录](https://learn.chatgpt.com/docs/build-skills#where-codex-loads-local-skills)，可在安装时使用 `CODEX_HOME="$HOME/.agents" bash install.sh`。只选一个位置，卸载时沿用相同前缀。

> `$grok` 用 `--dry-run` 预览问题「单机保存 200 条配置，JSON 和 SQLite 选哪个？」，不要实际发送。

## 常用说法

| 目的 | 在 Codex 中输入 |
| --- | --- |
| 第二意见 | `问问 agy，刚才两个方案各自最大的风险是什么？` |
| 按需咨询 | `这次重构如果查完代码还有关键取舍拿不准，就问 agy。` |
| 审查变更 | `$grok 只审查暂存区的修改，给出能复现问题的输入。` |
| 交叉审查 | `让 agy 和 Grok Build 分别审查同一段补丁，再核对它们的分歧。` |
| 音频理解 | `$agy 听一下 note.wav，列出谈到的决定和待办，标出没听清的地方。` |
| 语音转写 | `$agy 把 interview.mp3 逐字转成文字，保留原语言和数字。` |
| 视频审查 | `$agy 看一下 demo.mp4，按时间顺序检查画面遮挡、转场和声音同步。` |
| 生图 | `$grok 画一只橙色折纸狐狸，1:1，存为 fox.jpg。` |
| 预览生图请求 | `$agy 先预览 16:9 的首页配图提示词，计划保存为 hero.jpg，暂不生成。` |
| 指定模型 | `让 agy 列出可用模型，我选好再发。` |

默认沿用 CLI 的当前模型。咨询和代码审查可以指定 `agy models` 或 `grok models` 列出的模型 ID。普通开发任务不会自动外发代码。只点名一家时，仅调用这一家，失败也不会切换服务。

咨询默认等待 300 秒，代码审查默认等待 600 秒。需要更长时间时可以说「让 agy 审查，超时设为 900 秒」，对应脚本参数 `review --timeout 900`。可选 1 至 86400 的整数秒，从启动 CLI 开始计时。超时或收到中断信号时，脚本会终止本次调用的本地进程组，不自动重发。已发出的请求仍可能消耗额度。

安装后每个技能可同时运行两次。每次调用独占 `empty/` 或 `empty-2/`，两个目录都忙时会在发送前退出。两个技能各用自己的目录，互不占用。`--dry-run` 不占用工作目录。

## 音频理解、语音转写和视频审查

这三个命令仅供 `$agy` 使用，直接复用本机 Antigravity CLI 的登录和 ACP v1 通信。无需单独的 API Key，不接入其他转写或视频服务。**真实调用会把完整原文件发给 Antigravity**，包括背景声、画面、音轨和元数据，可能消耗额度或保留会话。请先确认允许外发。只想在本地核对时保留 `--dry-run`。

| 命令 | 输入 | 默认行为 |
| --- | --- | --- |
| `audio --audio` | 一份音频 | 理解声音、内容及其变化，可提具体问题 |
| `transcribe --audio` | 一份音频 | 按原语言转写语音，标记听不清的内容 |
| `transcribe --video` | 一份视频 | 转写视频中的语音，整段视频都会发送 |
| `video --video` | 一份视频 | 按时间顺序审查画面和声音，指出问题和建议 |

下面的命令只做离线预览。使用 Bash 或 Zsh，替换成自己的文件名。问题通过标准输入提供，可以省略。

```bash
agy_script="${CODEX_HOME:-$HOME/.codex}/skills/agy/scripts/consult.sh"
bash "$agy_script" audio --audio ./note.wav --dry-run <<<'请提取会议决定和待办。'
bash "$agy_script" transcribe --audio ./interview.mp3 --dry-run </dev/null
bash "$agy_script" transcribe --video ./demo.mp4 --dry-run </dev/null
bash "$agy_script" video --video ./demo.mp4 --dry-run <<<'哪里出现了遮挡或音画不同步？'
```

核对预览中的 `provider`、`mode`、`text` 和 `media`。确认允许发送后，把对应命令的 `--dry-run` 换成 `--sha256` 和预览返回的 `media.sha256`，保持文件和问题不变。例如要发送上面的转写请求，在下方填入对应音频的 64 位小写十六进制摘要。

```bash
bash "$agy_script" transcribe --audio ./interview.mp3 --sha256 '替换为预览中的摘要' </dev/null
```

- 脚本每次只接收一个本地普通文件，最大 12 MiB，不接受符号链接。音频支持识别 WAV、MP3、FLAC、M4A，视频支持识别 MP4、MOV、WebM、AVI。优先使用已实测的 WAV 和 MP4。扩展名和文件头检查无法保证模型能解码所有编码，也不会清除隐私信息。
- `--sha256` 用于绑定预览时的内容。若摘要不一致，脚本在启动 CLI 前停止。直接省略该参数会跳过与预览的比对。脚本不抽帧、不转码、不拆分文件，也不会把源文件路径附加到提示词。
- 使用 CLI 当前模型。音频默认等待 300 秒、视频 600 秒，可用 `--timeout 秒` 调整。附件通过 Bash 和[图片审查](#图片审查)已有的系统命令传送，不探测 Node。音频要求 CLI 声明 `audio` 能力，视频使用 `embeddedContext` 内嵌二进制资源。失败或超时不自动重发。
- 成功时输出一行 JSON。核对 `provider` 为 `agy`、`mode` 和 `media` 与预览一致、`stopReason` 为 `end_turn`，再读取 `answer`。协议成功不保证模型看到了视频或听到了声音。请用已知事实核验数字和对白，视频时间点只作近似定位。

## 文生图

用 `generate` 把文字描述交给所选 CLI 的内置工具，每次生成一张新图。脚本使用现有登录状态，不需要单独配置生图 API Key。此入口只收文字，不上传参考图、不编辑已有图片。要让模型评价图片，请用下方的 `visual`。

在准备存图的目录执行下面的命令。第一条仅在本地预览，检查 `provider`、`prompt`、比例和目标路径。第二条会**向 agy 发送提示词并可能消耗额度**。

```bash
skills="${CODEX_HOME:-$HOME/.codex}/skills"
prompt='薄荷绿复古收音机，右边坐着一只橙色折纸狐狸。暖白背景，午后阳光，产品摄影。'
bash "$skills/agy/scripts/consult.sh" generate --aspect 3:2 --output ./agy-radio.jpg --dry-run <<<"$prompt"
bash "$skills/agy/scripts/consult.sh" generate --aspect 3:2 --output ./agy-radio.jpg <<<"$prompt"
```

如需 Grok 独立生成同一画面，使用另一个文件名。以下命令只预览，确认后去掉 `--dry-run`。

```bash
bash "$skills/grok/scripts/consult.sh" generate --aspect 3:2 --output ./grok-radio.jpg --dry-run <<<"$prompt"
```

- `--output` 必填。请选择已有、可写且支持硬链接的本地目录和新文件名。建议使用 `.jpg`，也支持 `.jpeg`、`.png`。不覆盖已有文件。文件名和本地目标路径不会附加到提示词中。
- `--aspect` 默认 `auto`，也可选 `1:1`、`3:2`、`2:3`、`16:9`、`9:16`。实际比例和分辨率由服务决定。`--timeout` 默认 300 秒。预览不需要服务 CLI 或登录。
- 生成成功时返回一行 JSON，其中 `output` 是本地绝对路径，`mimeType` 和 `bytes` 来自原图，`aspect` 是请求的比例。请打开成图检查画面和文字。脚本不转码，若实际格式与后缀不同，会停止保存并提示已核验的原图位置。
- 脚本仅发起一次 CLI 请求。服务可能自行处理多步生成，无法据此推断计费次数。失败、超时或中断后请先核对 CLI 会话和额度，脚本不会自动重发或换服务。

### 生图工具和文件校验

agy 使用内置 `image-generator`，保留沙箱及普通文件、命令、URL 和 MCP 限制。Grok 只开放 `image_gen`，关闭记忆、子代理和网页搜索。两者都通过标准输入接收提示词。脚本要求工具完成、最终事件成功、会话 ID 一致且 CLI 正常退出。

脚本按本次会话 ID 在 `~/.gemini/antigravity-cli/brain/` 或 `~/.grok/sessions/` 查找唯一原图，忽略答复正文中的路径。只接受最多 16 MiB 的普通 JPEG 或 PNG 文件，检查时间、链接、字节数和文件头尾，不做完整图像解码。若 CLI 改变事件格式或保存位置，脚本会报错，请先检查原会话。CLI 自身可能保留原图和记录。

生图脚本使用系统自带的 `mktemp`、`stat`、`head`、`od`、`tr`、`ln`、`rm`、`rmdir` 和 `/dev/fd`。无需配置 Node 环境或修改 PATH。

## 图片审查

脚本在本地选好一种运行方式后才启动服务。不会在请求失败后切换运行时、切换模型或重新发送图片。

| 使用环境 | 自动查找的资源 |
| --- | --- |
| Codex 桌面端 | 会话提供的 `CODEX_MCP_NODE_PATH`、用户目录里的 Codex 运行时缓存，以及 macOS 上 Codex.app 中可执行的 Node |
| [Codex CLI](https://learn.chatgpt.com/docs/codex/cli#getting-started) | 不假定独立安装的 CLI 带有 Node。可以使用已有的本地运行时或系统工具 |
| macOS 上另装了 ChatGPT 桌面应用 | 也会检查 ChatGPT.app 中的 Node。单独安装该应用并非要求 |

以上路径是可选线索，可能因版本、安装位置或当前会话而变化。脚本依次探测会话、缓存、macOS 应用和 `PATH` 中的 Node，要求版本为 20+ 且所需内建模块能加载。只使用已有文件，不运行包管理器。是否启用以 `doctor` 的结果为准。

找不到合适的 Node 时，会自动使用 Bash、`base64`、`head`、`od`、`stat`、`tr`、`mkfifo`、`mktemp`、`rm`、`rmdir` 和一种 SHA-256 工具（`sha256sum`、`shasum` 或 `openssl`）。图片数据保存在内存中，私有临时目录仅存放通信管道。精简系统如缺少这些命令、`/dev/fd` 或可写且支持命名管道的临时目录，仍能使用纯文本功能。

可以用 `CODEX_AGY_NODE=system` 对单次命令指定系统工具，或用 `CODEX_AGY_NODE=/绝对路径/node` 指向已有的 Node 20+。该选项对两个技能都有效。两种运行环境都不可用时，最简单的回退是仅提交经核对的文字描述，不会自动发送图片。

> 让 agy 和 Grok 各自盲审这两张截图，先指出能核对的画面细节，再评价信息层次。不要改代码。

仅向用户指定的服务发送获准图片。先检查画面、EXIF 等元数据和问题，再预览。下面的命令不会启动服务 CLI。核对问题、图片顺序和摘要，确认获准外发后才移除 `--dry-run`。如果材料有变化，重新预览。将 `agy` 换成 `grok` 可单独使用 Grok。

```bash
bash "${CODEX_HOME:-$HOME/.codex}/skills/agy/scripts/consult.sh" visual --dry-run \
  --image ./desktop.jpg --image ./mobile.png <<'QUESTION'
分别描述 F01、F02 中的按钮文字，标出小屏上容易误读的位置。
QUESTION
```

- 只接收明确列出的 1 至 16 张本地 PNG、JPEG 普通文件，每张最多 4 MiB，合计最多 12 MiB。脚本检查文件特征，不扫描或清除图片中的隐私信息。
- 预览显示问题、图片编号、类型、字节数与 SHA-256。真实调用通过 ACP v1 标准输入传递原始图片和问题，不在提示中附加本地路径。每次用新会话，要求 CLI 声明图片能力，使用当前模型，默认超时 300 秒。
- 只有退出码为零、`stopReason` 为 `end_turn` 且 `answer` 非空才采纳答复。用 `images` 核对顺序和摘要。能力声明不保证识别准确，先核对未在提示中给出的文字、数值或遮挡关系。

## 发送范围

每次真实调用会把选中的材料提交给指定服务。要求交叉审查时，两家都会收到材料并各自消耗额度。发送前检查项目的外发要求，去掉凭据、个人数据和无关代码。可以先要求 Codex 用 `--dry-run` 展示将要发送的内容。

- 问题和代码以 UTF-8 文本从标准输入传入，单次最多 96 KiB。`visual` 会附加指定图片，agy 的 `audio`、`transcribe` 和 `video` 会附加指定音频或视频。脚本不会主动收集整个仓库或聊天记录。
- 脚本会检查常见凭据赋值、带密码的连接串和敏感文件名。可以提交 `.env.example`、`.env.sample` 和 `.env.template` 的变更，文件内容仍会检查。请在发送前自行核对，过滤规则可能漏报或误报。
- 每次调用都从独立空目录启动新会话，通过标准输入发送材料。CLI 仍使用本机账号、配置和会话存储，请留意全局技能、插件及钩子。脚本对模型工具的限制不能替代外发前的检查。
- 文本模式的 Antigravity 使用[非交互会话](https://antigravity.google/docs/cli/headless/)和[会话权限规则](https://antigravity.google/docs/permissions/?tab=cli)，拒绝模型工具读写文件、执行命令、访问 URL 或调用 MCP。
- 文本模式的 Grok Build 使用[单次调用](https://docs.grok.com/build/cli/headless-scripting)，开启沙箱，禁用跨会话记忆、子代理和网页搜索，并通过[权限规则](https://docs.grok.com/build/features/permissions)拒绝常用文件、命令、网络和 MCP 工具。CLI 仍可能保存本次会话。

## 更新与卸载

重复安装相同版本不会覆盖文件。等待该技能的调用结束，用原安装包卸载，再从新版安装。卸载其中一个会保留另一个、CLI、账号和 Codex 配置。

| 操作 | 命令 |
| --- | --- |
| 卸载 `$agy` | `bash install.sh --uninstall` |
| 卸载 `$grok` | `bash install.sh grok --uninstall` |

若已有不同版本、修改、额外文件或符号链接，安装器会停止。核对后将对应的技能目录移到 `skills` 之外备份，再执行所需的安装命令。

每个技能分别加锁。断电或强制退出后，先确认该技能的所有调用、安装和卸载任务都已停止，再按情况恢复。

- 如果工作目录一直报忙，检查技能目录下的 `.empty.claim` 和 `.empty-2.claim`。正常空闲时它们是空文件。仅在确认其中只有已结束的进程号且对应工作目录为空时，才清空相应标记的内容，保留文件。目录里如有其他内容，先移出备份。
- 如果安装锁被占用，用 `rmdir` 移除报错中标明的空锁目录。未完成安装的技能目录需先移出备份。
- 卸载会先检查权限，再将已核对的技能整体移到 `skills/.uninstall-技能名.随机后缀/` 中清理。如果移出后清理失败，可以直接重装。请单独核对提示的残留目录，保留需要的文件。

## 开发与验证

[agy](skills/agy/SKILL.md) 和 [grok](skills/grok/SKILL.md) 各有独立的 CLI 参数和结果校验逻辑，共用[输入检查、超时控制和 JSON 解析](scripts/consult-common.sh)。安装后文本模式只调用 Bash 内建命令和所选 CLI。文生图共用 [Bash 生图脚本](scripts/generate.sh)。图片审查共用 [Node 适配器](scripts/vision.mjs) 和 [Bash 适配器](scripts/vision.sh)。直接从源码运行时，脚本使用系统的 `mktemp`、`rmdir` 管理临时目录。

文本模式只返回唯一且成功的最终 JSON 事件。Antigravity 的答复在 `result.response`，Grok Build 的答复在 `result`。未知事件、重复键、转义键名、超过 64 层的嵌套、无效结果或 CLI 非零退出都会报错，不返回中间内容。

离线测试覆盖 macOS Bash 3.2、Linux Bash 5.2 和 5.3，包括 96 KiB 多字节输入、长答复、并发与取消、超时和卸载恢复。项目曾在 macOS 上使用 agy 1.6.4 和 grok 1.0.116 验证真实调用。以下命令无需安装或登录任何 CLI。

```sh
bash tests/run.sh
bash tests/generate.sh            # 空 PATH 下模拟两家生图、文件校验、超时和清理
bash tests/media.sh               # agy 音频、转写、视频、摘要比对和异常 ACP 响应
bash tests/recipient.sh           # 空 PATH 下安装、咨询、审查和双图模拟
node --test tests/vision.test.mjs  # 可选开发测试，使用 Node 20+ 交叉验证两种适配器
printf '%s\n' '单机配置文件如何避免写入中断？' | bash skills/agy/scripts/consult.sh ask --dry-run
printf '%s\n' 'can_fulfill() { (( $2 > 0 && $2 < $1 )); }' | bash skills/grok/scripts/consult.sh review --dry-run
```

## 生成分享包

维护者在仓库根目录执行以下命令，用 `zip` 和 `unzip` 生成并检查 `dist/codex-agy-collab.zip`。脚本按文件清单打包工作区当前内容，包括清单内尚未提交的修改。分享前请核对改动。解压后的顶层目录为 `codex-agy-collab/`，不包含 Git 历史或本机安装状态。

```sh
bash scripts/package.sh
```

## 许可

本项目采用 [MIT 许可证](LICENSE)。这是一个独立的社区项目，未捆绑 Google Antigravity CLI、Grok Build 或 OpenAI Codex。
