import { test } from 'node:test'
import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { existsSync, mkdirSync, readFileSync, readdirSync, mkdtempSync, rmSync, symlinkSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = fileURLToPath(new URL('../', import.meta.url))
const [png, jpg] = readFileSync(join(root, 'tests/images.b64'), 'utf8').trim().split(/\r?\n/)

// A deliberately small ACP server. Exercise the transport without a real account.
const fake = `#!${process.execPath}
const assert = require('node:assert/strict')
const fs = require('node:fs')
const mode = process.env.SCENARIO
fs.appendFileSync(process.env.TRACE, 'started\\n')
assert.deepEqual(fs.readdirSync('.'), [])
assert.ok(process.argv.includes('--sandbox'))
assert.ok(process.argv.includes(process.argv[1].endsWith('agy') ? 'acp' : 'stdio'))
const send = fields => console.log(JSON.stringify({jsonrpc:'2.0', ...fields}))
const sessionId='test'
const update=(type,text,sid=sessionId)=>send({method:'session/update',params:{
  sessionId:sid,update:{sessionUpdate:type,content:{type:'text',text}}}})
require('node:readline').createInterface({input:process.stdin}).on('line',line=>{
  const {id,method,params}=JSON.parse(line)
  const reply=result=>send({id,result})
  if(method==='initialize') return reply({protocolVersion:1,agentCapabilities:{promptCapabilities:{image:mode!=='no-image'}}})
  if(method==='session/new') {
    assert.equal(params.cwd,process.cwd())
    assert.deepEqual(params.mcpServers,[])
    return reply({sessionId})
  }
  assert.equal(method,'session/prompt')
  fs.appendFileSync(process.env.TRACE, 'prompt\\n')
  assert.equal(params.sessionId,sessionId)
  const p=params.prompt
  assert.equal(p.length,5)
  assert.ok(p[0].text.includes('独立审图'))
  assert.ok(!line.includes('sensitive-name'))
  assert.equal(p[1].text.trim(),'F01')
  assert.equal(p[2].data,'${png}')
  assert.equal(p[3].text.trim(),'F02')
  assert.equal(p[4].data,'${jpg}')
  if(mode==='timeout') return
  if(mode==='error') return send({id,error:{code:42}})
  if(mode==='malformed') return console.log('not-json')
  if(mode==='empty') return reply({stopReason:'end_turn'})
  if(mode==='permission') return send({id:101,method:'session/request_permission'})
  if(mode==='tool') return update('tool_call','tool')
  update('agent_message_chunk','irrelevant','elsewhere')
  update('agent_thought_chunk','ignore')
  if(mode!=='blank') {
    update('agent_message_chunk','F01 ')
    update('agent_message_chunk','F02')
  }
  reply({stopReason:mode==='partial'?'max_tokens':'end_turn'})
})
`

for (const app of ['agy', 'grok'])
  test(app + ' visual', (t) => {
    const dir = mkdtempSync(join(tmpdir(), 'vision-'))
    t.after(() => rmSync(dir, { recursive: true, force: true }))
    const cfg = join(dir, '测试 home')
    const trace = join(dir, 'trace')
    const env = {
      HOME: dir,
      CODEX_HOME: cfg,
      TRACE: trace,
      TMPDIR: dir,
      PATH: dirname(process.execPath) + ':/bin:/usr/bin',
    }
    const run = (args, input = '独立审图', scenario = 'ok', overrides = {}) => {
      const result = spawnSync('/bin/bash', args, {
        env: { ...env, SCENARIO: scenario, ...overrides },
        cwd: dir,
        input,
        encoding: 'utf8',
        timeout: 8000,
      })
      assert.ifError(result.error)
      return result
    }
    const parse = (result) => {
      assert.equal(result.status, 0, result.stderr)
      return JSON.parse(result.stdout)
    }
    const reject = (result) => {
      assert.notEqual(result.status, 0)
      assert.equal(result.stdout, '')
      assert.ok(result.stderr)
    }
    const src = join(root, 'skills', app, 'scripts/consult.sh')
    const bin = join(cfg, 'skills', app, 'scripts/consult.sh')
    const installer = [join(root, 'install.sh'), app]
    assert.equal(run(installer).status, 0)
    const cli = join(dir, '.local/bin', app)
    mkdirSync(dirname(cli), { recursive: true })
    writeFileSync(cli, fake, { mode: 0o700 })
    const name = 'sensitive-name 1.png'
    writeFileSync(join(dir, name), Buffer.from(png, 'base64'))
    writeFileSync(join(dir, '2.jpg'), Buffer.from(jpg, 'base64'))
    symlinkSync(name, join(dir, 'link.png'))
    writeFileSync(join(dir, 'plain.jpg'), 'not an image')
    writeFileSync(join(dir, 'large.jpg'), Buffer.alloc(4194305))
    const args = ['visual', '--image', name, '--image', join(dir, '2.jpg')]
    const preview = parse(run([src, ...args, '--dry-run']))
    assert.deepEqual(preview, parse(run([bin, ...args, '--dry-run'])))
    const dry = [bin, ...args, '--dry-run']
    const check = [bin, 'doctor']
    const isolated = { PATH: '', OSTYPE: 'linux-gnu' }
    const system = { ...isolated, CODEX_AGY_NODE: 'system' }
    const automatic = { ...isolated, CODEX_MCP_NODE_PATH: process.execPath }
    const doctor = (settings) => {
      const result = run(check, '', 'ok', settings)
      assert.equal(result.status, 0, result.stderr)
      return result.stdout
    }
    assert.match(doctor(automatic), /CODEX_MCP_NODE_PATH/)
    const key = 'CODEX_' + app.toUpperCase() + '_CLI'
    assert.match(doctor({ ...automatic, [key]: cli }), /CLI  /)
    reject(run(check, '', 'ok', { [key]: 'relative/cli' }))
    assert.match(doctor(isolated), /Bash \+ 系统工具/)
    assert.match(doctor({ OSTYPE: 'linux-gnu' }), /\(PATH\)/)
    assert.deepEqual(parse(run(dry, undefined, 'ok', isolated)), preview)
    assert.deepEqual(parse(run(dry, undefined, 'ok', automatic)), preview)
    const probe = join(dir, 'node')
    writeFileSync(probe, '#!/bin/bash\\necho v18.0.0\\n', { mode: 0o700 })
    const old = { ...isolated, PATH: dir }
    assert.match(doctor(old), /Bash \+ 系统工具/)
    assert.deepEqual(parse(run(dry, undefined, 'ok', old)), preview)
    const forced = run(dry, undefined, 'ok', { CODEX_AGY_NODE: probe })
    reject(forced)
    assert.match(forced.stderr, /Node\.js 20\+/)
    const cached = join(dir, '.cache/codex-runtimes/codex-primary-runtime/dependencies/node/bin/node')
    mkdirSync(dirname(cached), { recursive: true })
    symlinkSync(process.execPath, cached)
    assert.match(doctor({ ...isolated, CODEX_MCP_NODE_PATH: probe }), /Codex 缓存/)
    assert.match(doctor(automatic), /CODEX_MCP_NODE_PATH/)
    assert.deepEqual(parse(run(dry, undefined, 'ok', isolated)), preview)
    rmSync(cached)
    const personalApp = join(dir, 'Applications/Codex.app/Contents/Resources/node')
    mkdirSync(dirname(personalApp), { recursive: true })
    symlinkSync(process.execPath, personalApp)
    assert.match(doctor({ PATH: '', OSTYPE: 'darwin' }), /Codex\.app/)
    rmSync(personalApp)
    if (process.platform === 'darwin') {
      assert.deepEqual(parse(run(dry, undefined, 'ok', { PATH: '' })), preview)
    }
    assert.equal(preview.preview, true)
    assert.deepEqual(
      preview.images.map((i) => i.mimeType),
      ['image/png', 'image/jpeg'],
    )
    assert.equal(
      preview.images[0].sha256,
      createHash('sha256').update(Buffer.from(png, 'base64')).digest('hex'),
    )
    assert.ok(!JSON.stringify(preview).includes(name))
    const count = (tag) => existsSync(trace)
      ? readFileSync(trace, 'utf8').split('\n').filter(line => line === tag).length : 0
    const clean = () => {
      for (const name of ['.empty.claim', '.empty-2.claim']) {
        assert.equal(readFileSync(join(cfg, 'skills', app, name), 'utf8'), '')
      }
      assert.ok(!readdirSync(dir).some(name => name.startsWith('codex-')))
    }
    for (const settings of [automatic, system]) {
      const call = (arguments_, scenario, input) => run(arguments_, input, scenario, settings)
      const initial = count('started')
      const many = parse(call([bin, 'visual', '--dry-run', ...Array(16).fill(['--image', name]).flat()]))
      assert.equal(many.images[15].id, 'F16')
      const maxFile = Buffer.alloc(4 * 1024 * 1024)
      maxFile.writeUInt16BE(0xffd8)
      maxFile.writeUInt16BE(0xffd9, maxFile.length - 2)
      writeFileSync(join(dir, 'max.jpg'), maxFile)
      const max = ['--image', 'max.jpg']
      const atLimit = parse(call([bin, 'visual', '--dry-run', ...max, ...max, ...max]))
      assert.equal(atLimit.images[2].sha256, createHash('sha256').update(maxFile).digest('hex'))
      reject(call([bin, 'visual', ...max, ...max, ...max, '--image', name]))
      for (const file of ['link.png', 'plain.jpg', 'large.jpg'])
        reject(call([bin, 'visual', '--image', file]))
      reject(call([bin, 'visual']))
      reject(call([bin, 'visual', ...Array(17).fill(['--image', name]).flat()]))
      reject(call([bin, ...args], 'ok', 'password=exampletestingvalue'))
      assert.equal(count('started'), initial)
      for (const entry of [src, bin]) {
        const result = parse(run([entry, ...args], undefined, 'ok',
          entry === src ? { ...settings, PATH: '/bin:/usr/bin' } : settings))
        assert.equal(result.answer, 'F01 F02')
        assert.equal(result.stopReason, 'end_turn')
        assert.equal(result.provider, app)
        assert.deepEqual(result.images, preview.images)
        clean()
      }
      for (const mode of ['no-image', 'tool', 'permission', 'partial', 'blank', 'empty', 'error', 'malformed', 'timeout']) {
        const started = count('started'), prompts = count('prompt')
        reject(call([bin, ...args, '--timeout', mode === 'timeout' ? '1' : '4'], mode))
        assert.equal(count('started'), started + 1)
        assert.equal(count('prompt'), prompts + (mode === 'no-image' ? 0 : 1))
        clean()
      }
    }
    assert.equal(run([...installer, '--uninstall']).status, 0)
    assert.equal(existsSync(bin), false)
  })
