// ACP v1, one explicit image set and one turn. No repository or client tools.
import { spawn } from 'node:child_process'
import { createHash } from 'node:crypto'
import { constants, openSync, closeSync, fstatSync, readFileSync, readdirSync } from 'node:fs'
import { createInterface } from 'node:readline'

function check(ok, msg) {
  if (!ok) throw Error(msg)
}

async function prepare() {
  const [app, seconds, cli, ...paths] = process.argv.slice(2)
  const preview = cli === '--dry-run'
  const isAgy = app === 'agy'
  const timeout = Number(seconds)
  const work = process.cwd()
  check(Number(process.versions.node.split('.')[0]) >= 20, '视觉审查需要 Node.js 20+')
  check(
    (isAgy || app === 'grok') &&
      (preview || cli?.startsWith('/')) &&
      Number.isInteger(timeout) &&
      timeout >= 1 &&
      timeout <= 86400 &&
      paths.length >= 1 &&
      paths.length <= 16,
    '请通过 consult.sh visual 调用',
  )
  const text = readFileSync(0, 'utf8').trim()
  check(text, '需要非空文本')
  const prompt = [{ type: 'text', text }],
    images = []
  let sum = 0
  for (const path of paths) {
    const fd = openSync(path, constants.O_RDONLY | constants.O_NOFOLLOW | constants.O_NONBLOCK)
    let data
    try {
      const stat = fstatSync(fd)
      check(stat.isFile() && stat.size <= 4 * 1024 * 1024, '仅接受至多 4 MiB 的本地普通图片文件')
      data = readFileSync(fd)
      check(data.length === stat.size, '读取期间文件大小发生变化')
    } finally {
      closeSync(fd)
    }
    sum += data.length
    check(sum <= 12 * 1024 * 1024, '图片总量超过 12 MiB，请分组')
    const png =
      data.subarray(0, 8).toString('hex') === '89504e470d0a1a0a' &&
      data.subarray(12, 16).toString() === 'IHDR' &&
      data.subarray(-8, -4).toString() === 'IEND'
    const jpeg =
      data.length > 20 &&
      data.readUInt16BE() === 0xffd8 &&
      data.readUInt16BE(data.length - 2) === 0xffd9
    check(png || jpeg, '仅接受 PNG 或 JPEG 截图')
    const mimeType = png ? 'image/png' : 'image/jpeg'
    const id = 'F' + String(images.length + 1).padStart(2, '0')
    images.push({
      id,
      mimeType,
      bytes: data.length,
      sha256: createHash('sha256').update(data).digest('hex'),
    })
    if (!preview)
      prompt.push(
        { type: 'text', text: '\n' + id + '\n' },
        { type: 'image', mimeType, data: data.toString('base64') },
      )
  }
  if (preview) return { provider: app, preview: true, text, images }
  check(!readdirSync(work).length, '隔离目录非空或不可用')
  const settings =
    '{"agentMode":"","toolPermission":"strict","permissions":{"deny":["read_file(*)","write_file(*)","command(*)","unsandboxed(*)","read_url(*)","execute_url(*)","mcp(*)"]}}'
  const flags = isAgy
    ? [
        '--settings',
        settings,
        'acp',
        '--sandbox',
        '--disable-telemetry',
        '--include-default-customizations=false',
      ]
    : [
        '--no-memory',
        '--no-subagents',
        '--disable-web-search',
        '--tools',
        '',
        '--permission-mode',
        'dontAsk',
        '--sandbox',
        'enabled',
        'agent',
        '--no-leader',
        'stdio',
      ]
  const child = spawn(cli, flags, { cwd: work, detached: true, stdio: ['pipe', 'pipe', 'pipe'] })
  // Never relay diagnostic logs, thought chunks, provider IDs or echoed image data.
  child.stderr.resume()
  const lines = createInterface({ input: child.stdout, crlfDelay: Infinity })
  const pending = new Map()
  let closed = false,
    serial = 0,
    sessionId,
    output = '',
    failure
  function signalGroup(signal) {
    // The leader can exit before a descendant closes its inherited streams.
    if (!closed && child.pid) {
      try {
        process.kill(-child.pid, signal)
      } catch {}
    }
  }
  function cancel(err) {
    if (failure) return
    failure = err
    for (const req of pending.values()) req.reject(err)
    pending.clear()
    signalGroup('SIGTERM')
  }
  process.once('SIGHUP', () => cancel(Error('连接中断')))
  process.once('SIGTERM', () => cancel(Error('已终止')))
  process.once('SIGINT', () => cancel(Error('已取消')))
  const timer = setTimeout(() => cancel(Error('超时，可能已使用额度，未重发')), timeout * 1000)
  child.on('error', (e) => cancel(Error('启动失败 ' + e.code)))
  child.on('close', (code) => {
    closed = true
    cancel(Error('CLI 提前退出 ' + code))
  })
  child.stdin.on('error', (e) => cancel(Error('传输失败 ' + e.code)))
  function rpc(method, params) {
    if (failure) throw failure
    return new Promise((resolve, reject) => {
      const id = ++serial
      pending.set(id, { resolve, reject, method })
      child.stdin.write(JSON.stringify({ jsonrpc: '2.0', id, method, params }) + '\n')
    })
  }
  lines.on('line', (line) => {
    try {
      const x = JSON.parse(line)
      check(x.jsonrpc === '2.0', '协议不符')
      if (x.method) {
        check(x.id == null, '拒绝外部工具或权限请求')
        if (x.method !== 'session/update' || x.params?.sessionId !== sessionId) return
        const u = x.params.update
        check(!u.sessionUpdate.startsWith('tool_call'), '检测到工具请求，终止审查')
        if (u.sessionUpdate === 'agent_message_chunk' && u.content?.type === 'text') {
          check(
            typeof u.content.text === 'string' && output.length + u.content.text.length <= 131072,
            '响应异常',
          )
          output += u.content.text
        }
        return
      }
      const req = pending.get(x.id)
      check(req, '未知响应')
      if (x.error) throw Error(req.method + ' 失败 ' + x.error.code)
      check(x.result, '协议响应不完整')
      pending.delete(x.id)
      req.resolve(x.result)
    } catch (e) {
      cancel(e instanceof SyntaxError ? Error('协议返回非 JSON') : e)
    }
  })
  try {
    const info = await rpc('initialize', {
      protocolVersion: 1,
      clientCapabilities: { fs: { readTextFile: false, writeTextFile: false }, terminal: false },
    })
    check(
      info.protocolVersion === 1 && info.agentCapabilities?.promptCapabilities?.image === true,
      '当前 CLI 未声明图片输入',
    )
    const s = await rpc('session/new', { cwd: work, mcpServers: [] })
    sessionId = s.sessionId
    check(typeof sessionId === 'string' && sessionId, '无有效会话')
    const result = await rpc('session/prompt', { sessionId, prompt })
    check(
      !failure && result.stopReason === 'end_turn' && output.trim(),
      '无完整回答 ' + result.stopReason,
    )
    return {
      provider: app,
      model:
        s.models?.currentModelId ??
        s.configOptions?.find((o) => o.category === 'model')?.currentValue,
      stopReason: result.stopReason,
      images,
      answer: output.trim(),
    }
  } finally {
    clearTimeout(timer)
    lines.close()
    child.stdin.end()
    if (!failure) cancel(Error('完成'))
    const force = setTimeout(() => {
      signalGroup('SIGKILL')
      child.stdin.destroy()
      child.stdout.destroy()
      child.stderr.destroy()
    }, 2500)
    force.unref()
  }
}
try {
  console.log(JSON.stringify(await prepare()))
} catch (e) {
  console.error(e.message)
  process.exitCode = 1
}
