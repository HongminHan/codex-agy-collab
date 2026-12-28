import { test } from 'node:test'
import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { existsSync, mkdirSync, mkdtempSync, rmSync, symlinkSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = fileURLToPath(new URL('../', import.meta.url))
const png =
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII='
const jpg =
  '/9j/2wBDAAYEBQYFBAYGBQYHBwYIChAKCgkJChQODwwQFxQYGBcUFhYaHSUfGhsjHBYWICwgIyYnKSopGR8tMC0oMCUoKSj/2wBDAQcHBwoIChMKChMoGhYaKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCj/wAARCAABAAEDASIAAhEBAxEB/8QAFQABAQAAAAAAAAAAAAAAAAAAAAj/xAAUEAEAAAAAAAAAAAAAAAAAAAAA/8QAFAEBAAAAAAAAAAAAAAAAAAAAAP/EABQRAQAAAAAAAAAAAAAAAAAAAAD/2gAMAwEAAhEDEQA/AKpAB//Z'

// A deliberately small ACP server. Exercise the transport without a real account.
const fake = `#!/usr/bin/env node
const assert = require('node:assert/strict')
const fs = require('node:fs')
const mode = process.env.SCENARIO
fs.writeFileSync(process.env.TRACE, 'started')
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
    // With no desktop runtime, PATH must provide a working Node.js 20+.
    const dry = [bin, ...args, '--dry-run']
    const linux = { OSTYPE: 'linux-gnu' }
    assert.deepEqual(parse(run(dry, undefined, 'ok', linux)), preview)
    const isolated = { PATH: dir }
    reject(run(dry, undefined, 'ok', { ...linux, ...isolated }))
    const probe = join(dir, 'node')
    writeFileSync(probe, '#!/bin/bash\necho used > "$TRACE"\necho v18.0.0\n', { mode: 0o700 })
    const old = run(dry, undefined, 'ok', { ...linux, ...isolated })
    reject(old)
    assert.match(old.stderr, /Node\.js 20\+/)
    assert.ok(existsSync(trace))
    rmSync(trace)
    // When installed, exercise the real desktop binary with an unusable node on PATH.
    const desktop = '/Applications/ChatGPT.app/Contents/Resources/node'
    if (process.platform === 'darwin' && existsSync(desktop)) {
      const version = spawnSync(desktop, ['--version'], { encoding: 'utf8' })
      if (version.status === 0 && parseInt(version.stdout.slice(1), 10) >= 20) {
        assert.deepEqual(parse(run(dry, undefined, 'ok', isolated)), preview)
        assert.equal(existsSync(trace), false)
      }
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
    for (const file of ['link.png', 'plain.jpg', 'large.jpg'])
      reject(run([bin, 'visual', '--image', file]))
    reject(run([bin, 'visual']))
    reject(run([bin, 'visual', ...Array(17).fill(['--image', name]).flat()]))
    reject(run([bin, ...args], 'password=exampletestingvalue'))
    assert.equal(existsSync(trace), false)
    for (const entry of [src, bin]) {
      const result = parse(run([entry, ...args]))
      assert.equal(result.answer, 'F01 F02')
      assert.equal(result.stopReason, 'end_turn')
      assert.equal(result.provider, app)
      assert.deepEqual(result.images, preview.images)
    }
    for (const mode of ['no-image', 'tool', 'permission', 'partial', 'blank', 'timeout']) {
      reject(run([bin, ...args, '--timeout', mode === 'timeout' ? '1' : '4'], undefined, mode))
    }
    assert.equal(run([...installer, '--uninstall']).status, 0)
    assert.equal(existsSync(bin), false)
  })
