# codex-agy-collab

在 Codex 里用 `$agy` 调用 Antigravity、`$grok` 调用 Grok Build、`$oc` 调用 OpenCode Go。三个技能独立安装，都能评估方案、审查代码和对照多张截图。可以点名一个，也可以让几家独立审查后再比较分歧。

| 能力 | `$agy` | `$grok` | `$oc` |
| --- | --- | --- | --- |
| 咨询、审查代码、[多图审查](#图片审查) | 支持 | 支持 | 支持 |
| 文本工作区 | 默认 `workspace` | 仅提交文本 | 默认 `workspace` |
| [音频理解、转写和视频审查](#音频理解语音转写和视频审查) | 支持 | — | 支持 |
| [文生图](#文生图)、[改图](#图片编辑) | 支持 | 支持 | — |

**通常只需准备所选服务的 CLI 并登录。** 咨询、代码审查、生图、改图和音视频处理使用纯 Bash 与系统命令。看图优先复用现有运行时，也能使用 Bash 和系统文件工具。无需另装 Node.js、npm 包、Python、jq 或 FFmpeg，安装器不会下载软件或修改全局配置。

> 问问 agy，这两种缓存方案怎么选？如果你们意见不同，告诉我原因。

> 让 agy 审查 src/main.sh，可以在副本里验证修复，只运行 bash -n src/main.sh，给我看补丁。

> 让 Grok Build 审查刚才的改动，重点看并发和边界条件。你验证它指出的问题，先别改代码。

> $oc 在临时副本里检查 src/main.sh，给我最小复现，不要改原文件。

> 让 agy 和 grok 各生成一张 3:2 的复古收音机产品照，用相同的提示词。保存到当前目录，给我看两张原图。

## 按需安装

适用于本地 macOS 或 Linux，需要 Codex、Bash 3.2+、常见系统命令和所选服务已登录的 CLI。每个人使用自己的账号和额度。agy、Grok 看图需要 CLI 在 ACP v1 中声明支持图片，生图和改图需要开放相应的原生工具。oc 使用 OpenCode CLI 的文件附件功能。原生 Windows PowerShell 未适配。

| Codex 入口 | 所需命令行工具 | 检查可用模型 | 登录 |
| --- | --- | --- | --- |
| `$agy` | [Google Antigravity CLI](https://antigravity.google/docs/getting-started/?tab=cli) | `agy models` | `agy login` |
| `$grok` | [Grok Build CLI](https://docs.grok.com/build/overview) | `grok models` | `grok login` |
| `$oc` | OpenCode CLI 或 macOS 应用内的 `opencode-cli`，需有 Go 套餐 | `opencode models --standalone` 中的 `opencode-go/` 条目 | `opencode auth login` |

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

**单独安装 `$oc`**

```sh
bash install.sh oc
```

需要多个技能时分别执行对应命令，已装的其他技能不会改变。也可以用 Codex 打开解压后的文件夹，告诉它「请检查并运行 `bash install.sh oc`，只安装 OpenCode 技能」。

安装和卸载使用 macOS 或 Linux 常见的文件命令，全程离线。技能分别位于 `~/.codex/skills/` 下的 `agy/`、`grok/` 和 `oc/`。设置了 `CODEX_HOME` 时安装到其 `skills/` 下。请在本地文件系统中使用安装器。它会复制公共脚本、创建工作目录和占用标记，不会下载 CLI、改写配置或覆盖其他版本。

agy 和 Grok 优先查找 `~/.local/bin/` 下对应的可执行文件。Grok 还会尝试 `~/.grok/bin/grok`，最后查找 `PATH` 中的命令。可按次设置 `CODEX_AGY_CLI=/绝对路径/agy` 或 `CODEX_GROK_CLI=/绝对路径/grok`。

`$oc` 依次查找 `~/.opencode/bin/opencode`、`~/.local/bin/opencode`、`PATH` 中的 `opencode` 以及 `~/Applications` 和 `/Applications` 下的 `OpenCode.app/Contents/Resources/opencode-cli`。应用内路径可能随版本变化。可用 `CODEX_OC_CLI=/绝对路径/opencode` 指向已有的 CLI，无需修改 `PATH`。`oc` 只是技能简称，脚本不会运行 OpenShift 的 `oc` 命令。

## 第一次使用

在安装后的技能目录运行 `bash scripts/consult.sh doctor`。也可以直接告诉 Codex「运行 $agy 的 doctor，然后只预览问题，不发送」。其他技能换成 `$grok` 或 `$oc`。以下以默认安装的 agy 为例。

```bash
skill="${CODEX_HOME:-$HOME/.codex}/skills/agy"
bash "$skill/scripts/consult.sh" doctor
printf '%s\n' '如何避免配置文件写到一半中断？' | bash "$skill/scripts/consult.sh" ask --dry-run
```

`doctor` 仅检查本机的 CLI 路径、Bash 版本和媒体处理所需的本地环境。它不启动服务 CLI，也不验证账号和模型能力。即使尚未安装服务 CLI，也能本地预览。

在 Codex 新对话中输入已安装的 `$agy`、`$grok` 或 `$oc`。如果尚未显示，重启 Codex 后再试。如果所在客户端只读取[官方文档列出的用户技能目录](https://learn.chatgpt.com/docs/build-skills#where-codex-loads-local-skills)，可在安装时使用 `CODEX_HOME="$HOME/.agents" bash install.sh` 并按需加上技能名。只选一个位置，卸载时沿用相同前缀。

> `$grok` 用 `--dry-run` 预览问题「单机保存 200 条配置，JSON 和 SQLite 选哪个？」，不要实际发送。

## 常用说法

| 目的 | 在 Codex 中输入 |
| --- | --- |
| 第二意见 | `问问 agy，刚才两个方案各自最大的风险是什么？` |
| 按需咨询 | `这次重构如果查完代码还有关键取舍拿不准，就问 agy。` |
| 工作区验证 | `$agy 在临时副本里验证 main.sh 的修改，可以运行 bash -n main.sh。不要修改原文件。` |
| 只读研究 | `$agy 用 research 模式阅读 src/main.sh，允许查阅 gnu.org 上的文档。` |
| 纯文本 | `$agy 用 safe 模式，只评估我贴在下面的方案。` |
| 审查变更 | `$grok 只审查暂存区的修改，给出能复现问题的输入。` |
| 交叉审查 | `让 agy 和 Grok Build 分别审查同一段补丁，再核对它们的分歧。` |
| 音频理解 | `$agy 听一下 note.wav，列出谈到的决定和待办，标出没听清的地方。` |
| 语音转写 | `$agy 把 interview.mp3 逐字转成文字，保留原语言和数字。` |
| 视频审查 | `$agy 看一下 demo.mp4，按时间顺序检查画面遮挡、转场和声音同步。` |
| 生图 | `$grok 画一只橙色折纸狐狸，1:1，存为 fox.jpg。` |
| 预览生图请求 | `$agy 先预览 16:9 的首页配图提示词，计划保存为 hero.jpg，暂不生成。` |
| 图片编辑 | `$grok 把 radio.jpg 的收音机外壳改成樱桃红，其他保持不变，另存为 red.jpg。` |
| 对比编辑效果 | `请 agy 和 grok 各自修改同一张 radio.jpg，把 WAVE 改成 FM88。另存两份，检查改字和背景变化。` |
| 指定模型 | `让 agy 列出可用模型，我选好再发。` |

agy、Grok 默认沿用各自 CLI 的当前模型，咨询和代码审查可以指定 `agy models` 或 `grok models` 列出的模型 ID。oc 按任务选择 Go 模型。普通开发任务不会自动外发代码。只点名一家时，仅调用这一家，失败也不会切换服务。

咨询默认等待 300 秒，代码审查默认等待 600 秒。需要更长时间时可以说「让 agy 审查，超时设为 900 秒」，对应脚本参数 `review --timeout 900`。可选 1 至 86400 的整数秒，从启动 CLI 开始计时。超时或收到中断信号时，脚本会终止本次调用的本地进程组，不自动重发。已发出的请求仍可能消耗额度。

安装后每个技能可同时运行两次。每次调用预留 `empty/` 或 `empty-2/`，两个目录都忙时会在发送前退出。各技能的目录互不占用。`--dry-run` 不占用工作目录。

## oc 模型与工作区

`$oc` 只通过现有 OpenCode CLI 使用 Go 套餐。预览和实际结果都显示选定的完整模型 ID。

| 任务 | 默认模型 | Go 模型 ID |
| --- | --- | --- |
| `ask`、`review`、`visual`（含多图） | DeepSeek V4.1 Flash Fast | `opencode-go/deepseek-v4.1-flash-fast` |
| `audio`、`transcribe`（音频和视频）、`video` | Gemini 4 Argon | `opencode-go/gemini-4-argon` |

可以直接说「$oc 用 DeepSeek V4 Pro 只审查这段补丁」或「$oc 用 Gemini 4 Argon 对比这两张截图」。所有任务都支持 `--model`，可以传短 ID 或完整的 `opencode-go/` ID。脚本拒绝其他供应商。模型清单不保证推理权限或附件能力。不支持、额度用尽或失败时，不自动换模型、换套餐或重发。

```bash
oc_script="${CODEX_HOME:-$HOME/.codex}/skills/oc/scripts/consult.sh"
bash "$oc_script" doctor
bash "$oc_script" ask --dry-run <<<'离线账本如何处理断电恢复？'
bash "$oc_script" review --file src/main.sh --allow-command 'bash -n src/main.sh' \
  --dry-run <<<'在副本里验证修复，给出最小补丁。'
bash "$oc_script" review --mode safe --model deepseek-v4-pro --dry-run < reviewed.diff
bash "$oc_script" visual --image a.png --image b.jpg --model opencode-go/gemini-4-argon \
  --dry-run <<<'比较两版表单的可读性。'
bash "$oc_script" transcribe --audio note.wav --dry-run </dev/null
bash "$oc_script" video --video demo.mp4 --dry-run <<<'按时间检查字幕与音画同步。'
```

- `ask` 和 `review` 默认在一次性 `workspace` 工作。用 `--file` 提供相对路径的文本副本，最多 16 份，每份 96 KiB。不自动读取当前项目。只读可用 `--mode research`，纯文本禁用工具可用 `--mode safe`。
- `--workspace DIR` 直接访问指定目录，不能与 `--file` 混用。目录内容可能外发，默认模式下修改会保留，失败也不会回滚。只对授权覆盖的可信目录使用。`--allow-command` 仅在 workspace 下按完整命令授权，须检查命令副作用。oc 不开放域名或 MCP 授权。
- 脚本以精简环境启动 `run --standalone --archived --format json --agent build`。用本次进程的配置限制 Go 提供商、主模型、辅助模型和工具权限。无需独立 API 密钥，仍会联网使用套餐。OpenCode 的工具权限不能替代系统沙箱。请核对本机 CLI 配置与插件，归档不会删除会话。
- 先核对 `--dry-run`，仅在允许外发后执行。附件须核对内容和元数据，按下文传入摘要。成功时从 `answer` 读取最后一步答复，`stopReason` 为 `stop`。脚本丢弃工具调用前的草稿，遇到异常工具或会话、截断回复、非零退出时不返回部分结论。

## agy 工作区与权限

**`$agy` 的 `ask`、`review` 默认使用 `workspace`。** 不用改全局配置。默认在私有临时目录中工作，不会自动打开当前项目。Grok 和媒体命令的权限保持独立。

| 选择 | 文件范围 | 命令与外部工具 |
| --- | --- | --- |
| `workspace`（默认） | 可读写临时工作区或明确指定的目录 | 可按次授权命令、域名和 MCP 工具 |
| `--mode research` | 只读工作区 | 不执行命令，可指定域名和只读 MCP 工具 |
| `--mode safe` | 只接收标准输入，不开放文件访问 | 不接受额外授权 |

### 在临时副本中验证

从项目根目录运行。以下示例只做本地预览。核对文件内容、权限和问题后，去掉 `--dry-run` 即可发送。

```bash
agy="${CODEX_HOME:-$HOME/.codex}/skills/agy/scripts/consult.sh"
bash "$agy" review --file src/main.sh --allow-command 'bash -n src/main.sh' \
  --dry-run <<<'请在副本里验证修复，给出补丁和语法检查结果。'
```

`--file` 可以重复，最多 16 个文件。每个文件须为非空 UTF-8 普通文本，最多 96 KiB，使用相对路径，不能包含隐藏路径、`..` 或符号链接。脚本检查常见凭据并按原相对路径写入副本。副本不保留可执行位，可指定解释器。临时目录在调用结束时清理，修改不会写回原项目。预览显示文件名，正式调用会重新读取文件。

### 直接使用指定目录

**`--workspace DIR` 会让 agy 直接访问该目录，默认模式的修改会保留，即使调用最终失败。** 建议选用专门准备的工作副本。整个目录可能被读取，包括隐藏文件，脚本不会逐个扫描或过滤目录内容。只在确认目录、项目配置和任务可信后使用。它和 `--file` 不能混用。

```bash
bash "$agy" review --mode research --workspace ./project-copy \
  --allow-domain gnu.org --dry-run <<<'查阅 Bash 文档，找出脚本中不兼容 Bash 3.2 的写法。'
bash "$agy" ask --mode safe --dry-run <<<'单进程保存少量配置，JSON 和 SQLite 怎么选？'
```

### 按次授权

- `--allow-command 'bash -n src/main.sh'` 仅适用于 `workspace`。脚本生成首尾锚定的命令规则。每次指定一条简单命令，最长 256 字节，不支持管道、重定向或命令替换。脚本、构建工具及其依赖仍能执行代码，只授权可信操作。
- `--allow-domain docs.example.com` 用于读取该域名和子域名下的网页，不能限定到单个页面。`--allow-mcp docs/lookup` 授权具体服务器上的一个工具。请先核对工具的副作用，研究模式下只选只读工具。以上选项均可重复。
- 这些模式由 Skill 实现。`workspace` 使用 agy 的 `accept-edits`、`request-review`、`--sandbox` 和本次会话的 `--settings`。未指定的命令、域名或 MCP 类别默认禁止。命令依然受 CLI、宿主和组织策略限制。非交互调用可能在某项操作未获批准时仍返回成功，请核对实际文件和测试结果。

## 音频理解、语音转写和视频审查

`$agy` 和 `$oc` 均支持下面的命令。使用 oc 时把示例中的脚本路径换成 `skills/oc/scripts/consult.sh`。无需单独的 API Key，不接入其他转写或视频服务。**真实调用会把完整原文件发给选定服务**，包括背景声、画面、音轨和元数据，可能消耗额度或保留会话。请先确认允许外发。只想在本地核对时保留 `--dry-run`。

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
- 音频默认等待 300 秒、视频 600 秒，可用 `--timeout 秒` 调整。附件通过 Bash 和系统命令传送，不探测 Node。agy 使用当前模型和 ACP v1，音频要求 CLI 声明 `audio` 能力，视频使用 `embeddedContext` 内嵌二进制资源。oc 默认使用 Gemini 4 Argon，通过 CLI 的 `--file` 传送只读临时副本。失败或超时不自动重发。
- 成功时输出一行 JSON。核对 `provider`、`mode`、`media` 和所选模型，确认 `stopReason` 为 `end_turn`（agy）或 `stop`（oc），再读取 `answer`。协议成功不保证模型看到了视频或听到了声音。请用已知事实核验数字和对白，视频时间点只作近似定位。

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

## 图片编辑

用 `edit` 把**一张原图和修改要求**交给所选 CLI。每次另存一张新图。只想点评图片时用 [`visual`](#图片审查)，从文字生成新图用 [`generate`](#文生图)。三个入口不会互相切换。

先检查图片、EXIF 等元数据及修改要求。下面的命令只做本地预览，不启动 CLI。要使用 Grok，先将 `provider=agy` 改成 `provider=grok` 再预览。

```bash
provider=agy
script="${CODEX_HOME:-$HOME/.codex}/skills/$provider/scripts/consult.sh"
src=./radio.jpg
dest="./$provider-edited.jpg"
brief='把收音机外壳改成樱桃红，把铭牌上的 WAVE 换成 FM88，保留狐狸、构图和光线。'
bash "$script" edit --image "$src" --output "$dest" --dry-run <<<"$brief"
```

核对预览里的 `provider`、`prompt`、`output` 和 `input`。确认可以向该服务发送这张原图后，把下面的占位值换成 `input.sha256` 的 64 位小写摘要，在同一个终端运行。文件内容发生变化会在启动 CLI 前停止。

```bash
hash='粘贴刚才预览得到的 input.sha256'
bash "$script" edit --image "$src" --output "$dest" --sha256 "$hash" <<<"$brief"
```

- `--image` 只接收一个本地 JPEG 或 PNG 普通文件，最大 4 MiB，不接收符号链接、网址、多张参考图或蒙版。发送原始字节，不清除元数据。CLI 或服务可能留存图片与会话。
- `--output` 需要已存在、可写且支持硬链接的本地目录和新文件名，推荐 `.jpg`。沿用上方的文件校验、16 MiB 成品上限和不覆盖规则。不做格式转换，实际格式与后缀不符时会提示已核验的成品位置。默认超时 300 秒，支持 `--timeout`。不接受 `--aspect` 或 `--model`。
- 成功时返回一行 JSON，包含 `provider`、`mode: "edit"`、原图信息 `input`、新文件绝对路径 `output` 和成品的 `mimeType`、`bytes`。请对照原图检查文字、构图和未指定的区域。脚本会拒绝与原图字节完全相同的结果，无法保证局部修改以外的像素不变。

| 服务 | CLI 如何接收原图 | 脚本如何识别编辑结果 |
| --- | --- | --- |
| agy | 通过 ACP v1 传图片附件，保留沙箱和权限限制。 | 核对会话内的 `invoke_subagent` 调用、`image-generator` 类型、当前附件引用、完成通知和 `end_turn`。ACP 未直接提供内部 `generate_image` 的完整执行记录。 |
| Grok Build | 只开放 `image_edit`。脚本在 `/tmp` 下新建私有目录，写入只读副本。预览中的 `<REFERENCE>` 会替换为副本路径。 | 核对 `image_edit` 实际参数中的唯一副本路径、调用 ID、`ImageEdit` 结果和最终成功事件。正常退出、失败或超时会清理副本。 |

两者只使用已登录的 CLI，不单独请求外部 API。编辑复用生图与看图的系统命令，Grok 还用到 `chmod`。脚本不会把源文件名或目标路径附加到提示词中，也不会按模型自报的路径读取文件。即使工具报告完成，本次会话没有唯一合格的图片也会报错。遇到容量不足、超时或失败，请先检查原会话和额度，不会自动重发。

## 图片审查

`$oc` 只用 Bash、系统文件工具和 OpenCode CLI。图片、音频和视频均按已校验的原始字节写入私有临时目录，以 `F01.png`、`F02.jpg` 等只读副本依次传给 `--file`。正常结束、失败或超时后清理。不会传入原文件路径。图片预览后可以依次传入 `--sha256 第一张摘要 --sha256 第二张摘要`，数量、内容或顺序不符时停止。

以下运行时探测仅适用于 agy 和 Grok。脚本在本地选好一种运行方式后才启动服务。不会在请求失败后切换运行时、切换模型或重新发送图片。

| 使用环境 | 自动查找的资源 |
| --- | --- |
| Codex 桌面端 | 会话提供的 `CODEX_MCP_NODE_PATH`、用户目录里的 Codex 运行时缓存，以及 macOS 上 Codex.app 中可执行的 Node |
| [Codex CLI](https://learn.chatgpt.com/docs/codex/cli#getting-started) | 不假定独立安装的 CLI 带有 Node。可以使用已有的本地运行时或系统工具 |
| macOS 上另装了 ChatGPT 桌面应用 | 也会检查 ChatGPT.app 中的 Node。单独安装该应用并非要求 |

以上路径是可选线索，可能因版本、安装位置或当前会话而变化。脚本依次探测会话、缓存、macOS 应用和 `PATH` 中的 Node，要求版本为 20+ 且所需内建模块能加载。只使用已有文件，不运行包管理器。是否启用以 `doctor` 的结果为准。

找不到合适的 Node 时，会自动使用 Bash、`base64`、`head`、`od`、`stat`、`tr`、`mkfifo`、`mktemp`、`rm`、`rmdir` 和一种 SHA-256 工具（`sha256sum`、`shasum` 或 `openssl`）。图片数据保存在内存中，私有临时目录仅存放通信管道。精简系统如缺少这些命令、`/dev/fd` 或可写且支持命名管道的临时目录，仍能使用纯文本功能。

可以用 `CODEX_AGY_NODE=system` 对单次命令指定系统工具，或用 `CODEX_AGY_NODE=/绝对路径/node` 指向已有的 Node 20+。该选项对两个技能都有效。两种运行环境都不可用时，最简单的回退是仅提交经核对的文字描述，不会自动发送图片。

> 让 agy 和 Grok 各自盲审这两张截图，先指出能核对的画面细节，再评价信息层次。不要改代码。

仅向用户指定的服务发送获准图片。先检查画面、EXIF 等元数据和问题，再预览。下面的命令不会启动服务 CLI。核对问题、图片顺序和摘要，确认获准外发后才移除 `--dry-run`。如果材料有变化，重新预览。将 `agy` 换成 `grok` 或 `oc` 可使用相应技能。

```bash
bash "${CODEX_HOME:-$HOME/.codex}/skills/agy/scripts/consult.sh" visual --dry-run \
  --image ./desktop.jpg --image ./mobile.png <<'QUESTION'
分别描述 F01、F02 中的按钮文字，标出小屏上容易误读的位置。
QUESTION
```

- 只接收明确列出的 1 至 16 张本地 PNG、JPEG 普通文件，每张最多 4 MiB，合计最多 12 MiB。脚本检查文件特征，不扫描或清除图片中的隐私信息。
- 预览显示问题、图片编号、类型、字节数与 SHA-256。agy 和 Grok 通过 ACP v1 传递图片和问题，要求 CLI 声明图片能力，使用当前模型。oc 默认使用 DeepSeek V4.1 Flash Fast。每次用新会话，默认超时 300 秒。
- 只有退出码为零、`stopReason` 为 `end_turn`（agy、Grok）或 `stop`（oc）且 `answer` 非空才采纳答复。用 `images` 核对顺序和摘要。能力声明不保证识别准确，先核对未在提示中给出的文字、数值或遮挡关系。

## 发送范围

每次真实调用会把选中的材料提交给指定服务。要求交叉审查时，每家都会收到材料并各自消耗额度。发送前检查项目的外发要求，去掉凭据、个人数据和无关代码。可以先要求 Codex 用 `--dry-run` 展示将要发送的内容。

- 问题、代码和修改要求以 UTF-8 文本从标准输入传入，单次最多 96 KiB。`visual` 和 `edit` 会提交指定图片，agy 和 oc 的 `audio`、`transcribe` 和 `video` 会附加指定音频或视频。脚本不会主动收集整个仓库或聊天记录。
- 脚本会检查常见凭据赋值、带密码的连接串和敏感文件名。可以提交 `.env.example`、`.env.sample` 和 `.env.template` 的变更，文件内容仍会检查。请在发送前自行核对，过滤规则可能漏报或误报。
- 每次调用启动新会话。agy 和 oc 文本任务使用各自的工作区规则，Grok 编辑和 oc 媒体任务使用私有附件副本，其余模式从空目录启动。CLI 仍使用本机账号、配置和会话存储，请留意全局技能、插件及钩子。脚本对模型工具的限制不能替代外发前的检查。
- 文本模式的 Antigravity 使用[非交互会话](https://antigravity.google/docs/cli/headless/)和[会话权限规则](https://antigravity.google/docs/permissions/?tab=cli)。项目文件、域名和 MCP 工具都可能扩大外发范围。需要原有严格限制时使用 `--mode safe`。
- 文本模式的 Grok Build 使用[单次调用](https://docs.grok.com/build/cli/headless-scripting)，开启沙箱，禁用跨会话记忆、子代理和网页搜索，并通过[权限规则](https://docs.grok.com/build/features/permissions)拒绝常用文件、命令、网络和 MCP 工具。CLI 仍可能保存本次会话。

## 更新与卸载

重复安装相同版本不会覆盖文件。等待该技能的调用结束，用原安装包卸载，再从新版安装。卸载其中一个会保留其他技能、CLI、账号和 Codex 配置。

| 操作 | 命令 |
| --- | --- |
| 卸载 `$agy` | `bash install.sh --uninstall` |
| 卸载 `$grok` | `bash install.sh grok --uninstall` |
| 卸载 `$oc` | `bash install.sh oc --uninstall` |

若已有不同版本、修改、额外文件或符号链接，安装器会停止。核对后将对应的技能目录移到 `skills` 之外备份，再执行所需的安装命令。

每个技能分别加锁。断电或强制退出后，先确认该技能的所有调用、安装和卸载任务都已停止，再按情况恢复。

- 如果工作目录一直报忙，检查技能目录下的 `.empty.claim` 和 `.empty-2.claim`。正常空闲时它们是空文件。仅在确认其中只有已结束的进程号且对应工作目录为空时，才清空相应标记的内容，保留文件。目录里如有其他内容，先移出备份。
- 如果安装锁被占用，用 `rmdir` 移除报错中标明的空锁目录。未完成安装的技能目录需先移出备份。
- 卸载会先检查权限，再将已核对的技能整体移到 `skills/.uninstall-技能名.随机后缀/` 中清理。如果移出后清理失败，可以直接重装。请单独核对提示的残留目录，保留需要的文件。

## 开发与验证

[agy](skills/agy/SKILL.md)、[grok](skills/grok/SKILL.md) 和 [oc](skills/oc/SKILL.md) 各有独立的 CLI 参数和结果校验逻辑，共用[输入检查、超时控制和 JSON 解析](scripts/consult-common.sh)。agy 与 oc 共享[工作区](scripts/workspace.sh)和[音视频检查](scripts/media.sh)。[图片编辑](scripts/edit.sh)和[文生图](scripts/generate.sh)共用成品校验和保存逻辑。图片审查使用 [Bash 脚本](scripts/vision.sh)，agy 和 Grok 还可使用 [Node 适配器](scripts/vision.mjs)。直接从源码运行时，脚本使用系统的 `mktemp`、`rmdir` 管理临时目录。

文本模式只返回唯一且成功的最终 JSON 结果。Antigravity 的答复在 `result.response`，Grok Build 在 `result`，OpenCode 在 `answer`。未知事件、重复键、转义键名、超过 64 层的嵌套、无效结果或 CLI 非零退出都会报错，不返回中间内容。oc 已在 macOS 的 OpenCode 2.6.4 上实测工作区、双图、WAV 转写和 MP4 审查。

离线测试覆盖 macOS Bash 3.2、Linux Bash 5.2 和 5.3，包括 96 KiB 多字节输入、长答复、并发与取消、超时和卸载恢复。图片编辑已在 macOS 上用 agy 1.6.5 和 Grok Build 1.0.116 实测。以下命令无需安装或登录任何 CLI。

```sh
bash tests/run.sh
bash tests/oc.sh                  # oc 独立安装、Go 模型分流、工作区、媒体、事件和超时
bash tests/workspace.sh           # agy 默认工作区、临时副本、指定目录、按次授权和超时清理
bash tests/generate.sh            # 空 PATH 下模拟两家生图、文件校验、超时和清理
bash tests/edit.sh                # 两家改图、原图摘要、工具参数、会话校验和临时副本清理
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
