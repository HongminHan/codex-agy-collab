#!/bin/bash
# Offline integration tests. No real CLI, account or developer home involved.
set -euo pipefail
unset CDPATH CODEX_AGY_CLI CODEX_GROK_CLI
root=$(cd -P -- "$(dirname -- "$0")/.." && pwd)
sandbox=$(mktemp -d "${TMPDIR:-/tmp}/agy-tests.XXXXXXXX")
trap 'rm -rf -- "$sandbox"' EXIT
export HOME="$sandbox/home" CODEX_HOME="$sandbox/测试 Codex Home" TMPDIR="$sandbox/temp"
mkdir -p "$HOME" "$CODEX_HOME/skills/other" "$TMPDIR" "$sandbox/bin"
printf 'keep' >"$CODEX_HOME/config.toml"
printf 'keep' >"$CODEX_HOME/skills/other/SKILL.md"

# Only these utilities can be found through PATH during the tests.
for tool in bash cat chmod cmp cp dirname head ln mkdir mkfifo mktemp mv rm rmdir sed tr; do
    ln -s "$(type -P "$tool")" "$sandbox/bin/$tool"
done
export PATH="$sandbox/bin"
cd "$sandbox"
# Bash 3.2 does not apply errexit to a standalone [[ ... ]] command.
fail() { printf 'Assertion failed on line %s\n' "${BASH_LINENO[0]}" >&2; exit 1; }
install_skill() { bash "$root/install.sh" "$@"; }
dest=$CODEX_HOME/skills/agy
script=$dest/scripts/consult.sh
consult() { bash "$script" "$@"; }
reject() {
    if "$@" >"$sandbox/out" 2>"$sandbox/err"; then
        printf 'Unexpected success: %s\n' "$*" >&2
        exit 1
    fi
    [[ ! -s $sandbox/out && -s $sandbox/err ]] || fail
}

install_skill
install_skill
[[ ! -e $CODEX_HOME/skills/grok && ! -e $CODEX_HOME/skills/oc ]] || fail
reject install_skill bad
reject install_skill ../grok
reject install_skill agy grok
reject install_skill agy oc
reject install_skill --uninstall --uninstall
cmp "$script" "$root/skills/agy/scripts/consult.sh"
cmp "$dest/scripts/consult-common.sh" "$root/scripts/consult-common.sh"
[[ ! -e $HOME/.codex && ! -e $dest/tests && ! -e $dest/install.sh ]] || fail
(unset CODEX_HOME; install_skill; [[ -f $HOME/.codex/skills/agy/SKILL.md ]] || fail; install_skill --uninstall)
printf 'ok - default and custom homes, repeated install\n'

printf 'private' >"$dest/.extra"
reject install_skill
reject install_skill --uninstall
[[ $(cat "$dest/.extra") == private ]] || fail
rm "$dest/.extra"
printf 'edited' >>"$dest/SKILL.md"
reject install_skill --uninstall
reject install_skill
cp "$root/skills/agy/SKILL.md" "$dest/SKILL.md"
mv "$dest" "$sandbox/elsewhere"
ln -s "$sandbox/elsewhere" "$dest"
reject install_skill --uninstall
reject install_skill
[[ -L $dest && -f $script ]] || fail
rm "$dest"
mv "$sandbox/elsewhere" "$dest"
printf 'ok - extra files, edits and symlinks preserved\n'

# Pause the first copy for a deterministic race with another installer.
mkdir "$sandbox/block"
mkfifo "$sandbox/ready" "$sandbox/resume"
export REAL_CP="$sandbox/bin/cp" SYNC="$sandbox"
cat >"$sandbox/block/cp" <<'PAUSE'
#!/bin/bash
if mkdir "$SYNC/once" 2>/dev/null; then
    printf 'copy\n' >"$SYNC/ready"
    IFS= read -r -t 10 _ <>"$SYNC/resume" || exit 1
fi
exec "$REAL_CP" "$@"
PAUSE
chmod +x "$sandbox/block/cp"
(
    export CODEX_HOME="$sandbox/concurrent"
    exec 5<>"$sandbox/ready" 6<>"$sandbox/resume"
    PATH="$sandbox/block:$PATH" install_skill &
    first=$!
    IFS= read -r -t 10 _ <&5 || fail
    [[ ! -f $CODEX_HOME/skills/agy/SKILL.md ]] || fail
    reject install_skill
    reject install_skill --uninstall
    printf 'continue\n' >&6
    wait "$first"
    install_skill --uninstall
    # A failed copy must not leave a locked or partially installed skill.
    printf '#!/bin/bash\nexit 1\n' >"$sandbox/block/cp"
    PATH="$sandbox/block:$PATH" install_skill >/dev/null 2>&1 && exit 1
    [[ ! -e $CODEX_HOME/skills/agy ]] || fail
    install_skill
    install_skill --uninstall
)
printf 'ok - concurrent install and uninstall excluded, failed copy rolled back\n'

# No partial uninstall on an ordinary permissions error. A later failure
# must leave the public path free for a clean reinstall.
(
    export CODEX_HOME="$sandbox/remove"
    dir=$CODEX_HOME/skills/grok
    install_skill grok >/dev/null
    trap 'if [[ -d $dir/scripts ]]; then chmod u+w "$dir/scripts"; fi' EXIT
    chmod u-w "$dir/scripts"
    if [[ ! -w $dir/scripts ]]; then
        reject install_skill grok --uninstall
        cmp "$dir/SKILL.md" "$root/skills/grok/SKILL.md"
        cmp "$dir/agents/openai.yaml" "$root/skills/grok/agents/openai.yaml"
    fi
    chmod u+w "$dir/scripts"
    trap - EXIT
    mkdir "$sandbox/fail-rm"
    printf '#!/bin/bash\nexit 1\n' >"$sandbox/fail-rm/rm"
    chmod +x "$sandbox/fail-rm/rm"
    PATH="$sandbox/fail-rm:$PATH" reject install_skill grok --uninstall
    [[ ! -e $dir && $(cat "$sandbox/err") == *".uninstall-grok."* ]] || fail
    install_skill grok >/dev/null
    chmod 400 "$dir/LICENSE"
    # A non-TTY test cannot elicit the interactive override prompt from rm.
    # Require non-interactive removal of the verified read-only file.
    cat >"$sandbox/fail-rm/rm" <<'REMOVE'
#!/bin/bash
if [[ $* == */LICENSE && $1 != -f ]]; then exit 1; fi
exec "$REAL_RM" "$@"
REMOVE
    REAL_RM="$sandbox/bin/rm" PATH="$sandbox/fail-rm:$PATH" install_skill grok --uninstall >/dev/null
    [[ ! -e $dir ]] || fail
)
printf 'ok - uninstall preflight and recovery after cleanup errors\n'

reject consult ask <<<"missing CLI"
export TRACE="$sandbox/trace"
mkdir "$TRACE"
cat >"$sandbox/bin/agy" <<'FAKE'
#!/bin/bash
set -eu
printf x >>"$TRACE/count"
printf '%s\n' "$@" >"$TRACE/args"
pwd >"$TRACE/cwd"
shopt -s nullglob dotglob
items=(*)
[[ ${#items[@]} == 0 ]] || exit 1
while IFS= read -r line; do printf '%s\n' "$line"; done >"$TRACE/request"
printf '%s\n' '{"event":"init","init":{}}' '{"event":"step_update","step_update":{}}'
while IFS= read -r line; do printf '%s\n' "$line"; done <"$TRACE/reply"
exit "${EXIT_CODE:-0}"
FAKE
chmod +x "$sandbox/bin/agy"
for text in '' '   ' $'ok\xff' $'\xed\xa0\x80' $'\xf4\x90\x80\x80' $'\x1b' $'diff\n--- a/config/.env.local' '-----BEGIN OPENSSH PRIVATE KEY-----' \
            'API_TOKEN=DUMMY_FOR_TEST_ONLY' 'DATABASE_URL=postgres://demo:DUMMY@example.invalid/sample' \
            'diff --git a/.env b/.env.example' 'diff --git a/.env.example b/.env' '--- .env' \
            $'--- a/.env.sample\n+++ b/.env.production' '+++ "b/test dir/.npmrc"' \
            '--- .npmrc' '+++ id_rsa' '--- id_ed25519' '+++ .env.local' \
            'password="a test value"' "secret_key='a test value'" 'api_key="abc;defghijkl"' \
            'password="abc,defghijkl"' 'API_KEY="${VAR}-DUMMY_FOR_TEST"' 'api_key="process.env.KEY"' \
            'Authorization: Bearer abcdefghijklmnop' \
            'bearer AbCdEfGhIjKlMnOp' 'rename from .env' 'rename to src/.env.production' \
            'password="a\"FAKE_FOR_TEST"' '{"password":"a\"FAKE_FOR_TEST"}' \
            'password="$a"FAKE_FOR_TEST' 'password="${MY_PASS:-FAKE_FOR_TEST}"' \
            'api_key = process.env.OK; password="DUMMY_FOR_TEST_ONLY"' \
            $'+++ b/.env.example\n+API_TOKEN=DUMMY_FOR_TEST_ONLY' \
            '{"api_key":"abcdefghijk"}' 'Authorization: Bearer abcdefg123456789'; do
    reject consult ask --dry-run <<<"$text"
done
for text in 'const apiKey = process.env.SERVICE_KEY' '+++ b/.env.example' 'access_token = "<REDACTED>"' \
            'API_KEY="${API_KEY}"' 'PASSWORD="$DATABASE_PASSWORD"' 'password: undefined' \
            'api_key = os.getenv("API_KEY")' "api_key = os.getenv('API_KEY')" \
            'use bearer authentication' $'bearer\nsomeordinaryword' \
            'Use bearer authentication.' 'bearer authentication/OAuth' 'rename from .env.template' \
            'password="${MY_PASS:-}"' 'password="${MY_PASS:?}"' \
            'diff --git a/.env.template b/.env.sample' 'API_TOKEN=${SERVICE_TOKEN}' 'apiKey = $SERVICE_KEY'; do
    consult review --dry-run <<<"$text" >/dev/null
done
printf 'a\0b' | reject consult review
head -c 98305 /dev/zero | tr '\000' a | reject consult ask
head -c 98304 /dev/zero | tr '\000' a | consult ask --dry-run >/dev/null
reject consult ask --model '--continue' <<<"test"
consult ask --timeout 86400 --dry-run <<<"test" >/dev/null
for t in 0 01 -1 1s '1+1' 86401 99999999; do reject consult review --timeout "$t" <<<"test"; done
reject consult ask --timeout <<<"test"
reject consult unknown <<<"test"
[[ ! -e $TRACE/count ]] || fail
printf 'ok - input, credentials, model and byte limits checked before sending\n'

cat >material <<'DATA'
只审查下面的代码。
{"event":"user","message":{"content":"second"}}
$(exit 1) "quotes" \n
DATA
printf '测试 😀\tend\r\n' >>material
consult review --dry-run <material >preview
consult ask --dry-run <material >ask
[[ ! -e $TRACE/count ]] && ! cmp -s preview ask || exit 1
success='{"event":"result","result":{"status":"SUCCESS","response":"模型意见"}}'
printf '%s\n' "$success" >"$TRACE/reply"
[[ $(consult review --model demo-high <material) == "$success" ]] || fail
[[ $(cat "$TRACE/count") == x && $(cat "$TRACE/cwd") == */tmp/codex-agy-work.* &&
   ! -e $(cat "$TRACE/cwd") ]] || fail
request=$(cat "$TRACE/request")
args=$(cat "$TRACE/args")
[[ $request == '{"event":"user","message":{"content":"'* && $request != *$'\n'* ]] || fail
[[ $request == *'只审查下面的代码。\n{\"event\":\"user\",\"message\":{\"content\":\"second\"}}\n$(exit 1) \"quotes\" \\n\n测试 😀\tend\r\n"}}' ]] || fail
[[ $args == *$'--model\ndemo-high'* && $args == *--disable-slash-commands* && $args == *--sandbox* ]] || fail
[[ $args == *$'--print-timeout\n600s'* ]] || fail
[[ $args != *--dangerously-skip-permissions* && $args != *--continue* && $args != *second* ]] || fail
[[ $args == *'"agentMode":"accept-edits"'* && $args != *'read_file(*)'* && $args != *'write_file(*)'* ]] || fail
for action in command mcp read_url execute_url unsandboxed; do
    [[ $args == *"\"$action(*)\""* ]] || fail
done
printf 'ok - one JSON message, isolated workspace, model, preview and permissions\n'

mkdir "$sandbox/only-agy"
ln -s "$sandbox/bin/agy" "$sandbox/only-agy/agy"
PATH="$sandbox/only-agy" "$BASH" "$script" ask <material >actual
cmp "$TRACE/reply" actual
[[ $(cat "$TRACE/args") == *$'--print-timeout\n300s'* ]] || fail
printf 'keep' >"$dest/empty/.private"
reject consult review <material
reject install_skill --uninstall
[[ $(cat "$TRACE/count") == xx ]] || fail
rm "$dest/empty/.private"
printf 'ok - installed helper runs with only agy in PATH, rejects nonempty workspace\n'

# Repeated quotes, control escapes and multibyte characters spanning chunk boundaries.
printf -v pad '%0253d' 0
{
    printf '%s' "$pad"
    for ((i=0; i<1200; i++)); do printf '中文😀"x"\\\r\t\n'; done
} >dense
consult review --timeout 45 <dense >actual
[[ $(cat "$TRACE/args") == *$'--print-timeout\n45s'* ]] || fail
encoded=$(cat "$TRACE/request")
expected=$pad
for ((i=0; i<1200; i++)); do expected+='中文😀\"x\"\\\r\t\n'; done
[[ $encoded == *"$expected"'"}}' ]] || fail
printf 'ok - dense input survives chunking, custom timeout propagated\n'

for valid in '{"result":{"response":"fine","status":"SUCCESS"},"event":"result"}' \
    '{ "event" : "result", "result" : { "extra":{"items":[-0.3e+2,null,false,{}]}, "status":"SUCCESS", "response":"ok" } }' \
    '{"event":"result","result":{"conversation_id":"abc","response":"\"status\":\"ERROR\" }\n\u4e2d","status":"SUCCESS","usage":{"total_tokens":1}}}'; do
    printf '%s\n' "$valid" >"$TRACE/reply"
    [[ $(consult review <material) == "$valid" ]] || fail
done
for bad in '' 'not-json' '[]' '{"event":"result","result":null}' \
    '{"event":"unknown"}'$'\n'"$success" \
    '{"event":"result","result":{"status":"SUCCESS","details":{"response":"nested"}}}' \
    '{"event":"result","result":{"status":"SUCCESS","response":"ok","\u0073tatus":"ERROR"}}' \
    '{"event":"result","result":{"status":"SUCCESS","response":"unfinished}}' \
    '{"event":"result","result":{"status":"SUCCESS","response":"\q"}}' \
    '{"event":"result","result":{"status":"SUCCESS","response":"ok","status":"ERROR"}}' \
    '{"event":"result","result":{"status":"SUCCESS","response":"ok","other":[1,]}}' \
    '{"event":"result","result":{"status":"SUCCESS","response":123}}' \
    '{"event":"result","result":{"status":"SUCCESS","response":"\u0020\t\n"}}' \
    "$success"$'\n''{"event":"step_update","step_update":{}}' \
    '{"event":"result","result":{"status":"ERROR","response":"partial"}}' \
    '{"event":"result","result":{"status":"SUCCESS","response":" "}}' \
    "$success"$'\n'"$success"; do
    printf '%s\n' "$bad" >"$TRACE/reply"
    reject consult review <material
done
printf '%s\n' "$success" >"$TRACE/reply"
EXIT_CODE=1 reject consult ask <material
printf 'ok - no partial output on invalid events or CLI failure\n'

# The Grok skill is optional, uses its own CLI, and never falls back to agy.
gd=$CODEX_HOME/skills/grok
gscript=$gd/scripts/consult.sh
grok_consult() { bash "$gscript" "$@"; }
install_skill grok
install_skill grok
cmp "$gd/scripts/consult-common.sh" "$root/scripts/consult-common.sh"
before=$(cat "$TRACE/count")
reject grok_consult review <material
grok_consult review --dry-run <material >gpreview
reject grok_consult review <<<'xai-DUMMY_FOR_TEST_ONLY'
reject grok_consult ask --model --continue <material
[[ $(cat "$TRACE/count") == "$before" ]] || fail
printf 'keep' >"$gd/.extra"
reject install_skill grok --uninstall
rm "$gd/.extra"
printf 'ok - separate installation and no fallback to agy\n'

mkdir "$sandbox/only-grok"
cat >"$sandbox/only-grok/grok" <<'FAKE'
#!/bin/bash
set -eu
printf x >>"$TRACE/gcount"
printf '%s\n' "$@" >"$TRACE/gargs"
pwd >"$TRACE/gcwd"
while IFS= read -r line; do printf '%s\n' "$line"; done >"$TRACE/grequest"
printf '%s\n' '{"type":"system","subtype":"init"}' '{"type":"user","message":{}}' \
    '{"type":"thinking","text":"private"}' '{"type":"assistant","message":{"content":"draft"}}'
while IFS= read -r line; do printf '%s\n' "$line"; done <"$TRACE/greply"
exit "${EXIT_CODE:-0}"
FAKE
chmod +x "$sandbox/only-grok/grok"
ln -s "$sandbox/only-grok/grok" "$sandbox/bin/grok"
gok='{"type":"result","subtype":"success","is_error":false,"result":"建议\n\"中文\""}'
printf '%s\n' '{"result":"建议\n\"中文\"","is_error":false,"type":"result","subtype":"success","session_id":"private"}' >"$TRACE/greply"
PATH="$sandbox/only-grok" "$BASH" "$gscript" review --model grok-demo <material >actual
[[ $(cat actual) == "$gok" && $(cat "$TRACE/gcwd") -ef $gd/empty ]] || fail
cmp gpreview "$TRACE/grequest"
gargs=$(cat "$TRACE/gargs")
[[ $gargs == *$'--model\ngrok-demo'* && $gargs == *$'--output-format\nstream-json'* ]] || fail
[[ $gargs == *$'--permission-mode\ndontAsk'* && $gargs == *$'--max-turns\n1'* ]] || fail
[[ $gargs == *$'--tools\n\n'* && $gargs == *$'--sandbox\nenabled'* ]] || fail
[[ $gargs != *second* && $gargs != *--always-approve* && $gargs != *--continue* ]] || fail
for flag in -p --verbatim --no-memory --no-subagents --disable-web-search; do
    [[ $'\n'$gargs$'\n' == *$'\n'"$flag"$'\n'* ]] || fail
done
for action in Bash Edit Read Grep MCPTool WebFetch WebSearch; do
    [[ $gargs == *$'--deny\n'"$action"$'\n'* ]] || fail
done
[[ $(cat "$TRACE/gcount") == x ]] || fail
printf 'ok - Grok uses raw stdin, isolated directory, no agy and restricted single-turn flags\n'

for helper in "$script" "$gscript"; do
    for text in 'example://:DUMMY@app.example.invalid/path' 'password="1234567"' \
        'AWS_SECRET_ACCESS_KEY=DUMMY_FOR_TEST_ONLY' $'{"api_key":\n  "DUMMY_FOR_TEST_ONLY"}' \
        $'{"password":\r\n "123"}' 'password=1234567' 'password="getPassword()"'; do
        reject bash "$helper" review <<<"$text"
    done
    for text in 'const password = getPassword();' 'if (password === value) {}' \
        'example://app.example.invalid/path' 'AWS_SECRET_ACCESS_KEY=$MY_KEY'; do
        bash "$helper" review --dry-run <<<"$text" >/dev/null
    done
done
[[ $(cat "$TRACE/count") == "$before" && $(cat "$TRACE/gcount") == x ]] || fail
printf 'ok - both providers block sensitive literals before starting a CLI\n'

for text in 'password := "DUMMY_ONLY"' 'if (api_key := "abc"):' \
    'password="$VAR""example"' 'password="$VAR"-1234' 'password="$VAR"+suffix' \
    'password: "false"' '{"password":"null"}' 'api_key: "string"' \
    'if (password==expected) { api_key := "abc"; }' \
    $'password:\n  api_key: "abc"' $'password:\n  "DUMMY_ONLY"'; do
    reject consult review --dry-run <<<"$text"
done
for text in 'if (password==expected)' 'if (password==="x")' 'if (password == "x")' \
    $'password:\n  type: string' $'Reset password:\nClick here' \
    'def f(password: str):' 'api_key: string' '{"password": null}' 'password: false' \
    'https://host.example.invalid:8443?email=user@example.invalid' \
    'http://localhost:3000#user@host' 'password := getPassword()'; do
    consult review --dry-run <<<"$text" >/dev/null
done
printf 'ok - distinguish assignments and joined secrets from comparisons, schema types and URL queries\n'

(
    export HOME="$sandbox/lookup"
    mkdir -p "$HOME/.local/bin/grok" "$HOME/.grok/bin"
    ln -s "$sandbox/only-grok/grok" "$HOME/.grok/bin/grok"
    PATH="$sandbox/only-agy" "$BASH" "$gscript" ask <material >actual
    [[ $(cat actual) == "$gok" ]] || fail
)
printf 'ok - a searchable directory does not shadow the Grok fallback\n'

for bad in '' "$success" '{"type":"result","subtype":"success","is_error":true,"result":"wrong"}' \
    '{"type":"result","subtype":"error","is_error":false,"result":"wrong"}' \
    '{"type":"result","subtype":"success","result":"missing error flag"}' \
    '{"type":"result","subtype":"success","is_error":false,"result":"\n "}' \
    '{"type":"result","subtype":"success","is_error":false,"result":{"text":"nested"}}' \
    '{"type":"result","subtype":"success","is_error":false,"result":"dup","result":"key"}' \
    '{"type":"tool_call"}'$'\n'"$gok" "$gok"$'\n'"$gok" "$gok"$'\n''{"type":"assistant"}'; do
    printf '%s\n' "$bad" >"$TRACE/greply"
    reject grok_consult review <material
done
printf '%s\n' "$gok" >"$TRACE/greply"
EXIT_CODE=1 reject grok_consult ask <material
[[ $(cat "$TRACE/count") == "$before" ]] || fail
printf 'ok - Grok rejects incomplete, error, tool and cross-provider events\n'

for helper in "$script" "$gscript"; do
    if [[ $helper == "$script" ]]; then
        reply=$TRACE/reply
        prefix='{"event":"result","result":{"status":"SUCCESS","response":"'
        suffix='"}}'
    else
        reply=$TRACE/greply
        prefix='{"type":"result","subtype":"success","is_error":false,"result":"'
        suffix='"}'
    fi
    for blank in '　' '\u3000' ' \n\u00A0\u2009　' ' '; do
        printf '%s%s%s\n' "$prefix" "$blank" "$suffix" >"$reply"
        reject bash "$helper" ask <material
    done
    printf '%s%s%s\n' "$prefix" '　非空\u3000' "$suffix" >"$reply"
    bash "$helper" ask <material >actual
    [[ $(cat actual) == *'　非空\u3000'* ]] || fail
done
printf 'ok - literal and JSON-escaped Unicode whitespace alone is not an answer\n'

# Exercise the byte limit with multibyte text on both sides of the pipe.
(
    chunk=中
    for ((i=0; i<15; i++)); do chunk+=$chunk; done
    printf '%s' "$chunk" >full-size
    printf '{"event":"result","result":{"status":"SUCCESS","response":"%s"}}\n' "$chunk" >"$TRACE/reply"
    printf '{"type":"result","subtype":"success","is_error":false,"result":"%s"}\n' "$chunk" >"$TRACE/greply"
    consult review --timeout 45 <full-size >actual
    [[ $(cat "$TRACE/request") == *"$chunk"'"}}' ]] || fail
    cmp "$TRACE/reply" actual
    grok_consult review --timeout 45 <full-size >actual
    [[ $(cat "$TRACE/grequest") == *"$chunk" ]] || fail
    cmp "$TRACE/greply" actual
)
printf 'ok - both providers preserve 96 KiB UTF-8 input and long responses\n'

# Emit raw bytes directly. A Bash line reader in a mock would lose the NUL.
(
    export HOME="$sandbox/bytes"
    mkdir -p "$HOME/.local/bin"
    for id in agy grok; do
        cli=$HOME/.local/bin/$id
        if [[ $id == agy ]]; then event=$success; else event=$gok; fi
        cat >"$cli" <<'BYTES'
#!/bin/bash
case $MODE in
    middle) printf '%s\000%s\n' "${EVENT:0:8}" "${EVENT:8}" ;;
    tail) printf '%s\000extra\n' "$EVENT" ;;
    boundary) printf '%8192s\000%s\n' '' "$EVENT" ;;
    late) printf '%s\n%8192s\000' "$EVENT" '' ;;
    valid) printf '%8191s\n%s' '' "$EVENT" ;;
esac
BYTES
        chmod +x "$cli"
        helper=$CODEX_HOME/skills/$id/scripts/consult.sh
        for mode in middle tail boundary late; do
            MODE=$mode EVENT=$event reject bash "$helper" ask <material
        done
        MODE=valid EVENT=$event bash "$helper" ask <material >actual
        [[ $(cat actual) == "$event" ]] || fail
    done
)
printf 'ok - reject raw NUL across output chunks without losing an unterminated final line\n'

# Both the CLI and an inherited pipe must be bounded by the same deadline.
cat >"$sandbox/bin/agy" <<'FAKE'
#!/bin/bash
printf x >>"$TRACE/timed"
(IFS= read -r -t 7 <>"$TRACE/fifo") &
if [[ $MODE == wait ]]; then wait; fi
FAKE
mkfifo "$TRACE/fifo"
for mode in wait exit; do
    start=$SECONDS
    MODE=$mode reject consult ask --timeout 1 <material
    [[ $(cat "$sandbox/err") == *超时* && $((SECONDS-start)) -lt 5 ]] || fail
done
[[ $(cat "$TRACE/timed") == xx ]] || fail
cp "$sandbox/bin/agy" "$sandbox/only-grok/grok"
MODE=wait reject grok_consult ask --timeout 1 <material
[[ $(cat "$sandbox/err") == *'Grok Build 超时'* && $(cat "$TRACE/timed") == xxx ]] || fail
printf 'ok - timeout without resubmission\n'

cat >"$sandbox/bin/agy" <<'FAKE'
#!/bin/bash
printf 'diagnostic\n' >&2
printf '%s\n' '{"event":"result","result":{"status":"SUCCESS","response":"ok"}}'
(IFS= read -r -t 8 <>"$TRACE/fifo") >/dev/null &
FAKE
start=$SECONDS
if captured=$(consult ask --timeout 1 <material 2>&1); then fail; fi
[[ $captured == *diagnostic* && $captured == *超时* && $captured != *SUCCESS* ]] || fail
(( SECONDS - start < 5 )) || fail
printf 'ok - the deadline includes descendants holding only stderr\n'

# Hold two calls inside the same installed skill. Never let either observe
# or change the other call's working directory.
cat >"$sandbox/bin/agy" <<'FAKE'
#!/bin/bash
printf '%s\n' "$PWD" >"$TRACE/started"
IFS= read -r -t 8 _ <>"$TRACE/release-$SLOT" || exit 1
printf '%s\n' '{"event":"result","result":{"status":"SUCCESS","response":"模型意见"}}'
FAKE
mkfifo "$TRACE/started" "$TRACE/release-one" "$TRACE/release-two"
exec 5<>"$TRACE/started" 6<>"$TRACE/release-one" 7<>"$TRACE/release-two"
SLOT=one bash "$script" ask <material >one &
first=$!
IFS= read -r -t 5 a <&5 || fail
SLOT=two bash "$script" ask <material >two &
second=$!
IFS= read -r -t 5 b <&5 || fail
[[ -d $a && -d $b && ! $a -ef $b ]] || fail
reject install_skill --uninstall
reject consult ask --timeout 1 <material
[[ $(cat "$sandbox/err") == *忙* ]] || fail
printf 'go\n' >&6
printf 'go\n' >&7
wait "$first"
wait "$second"
[[ $(cat one) == "$success" && $(cat two) == "$success" ]] || fail
exec 5>&- 6>&- 7>&-
install_skill >/dev/null
printf 'ok - concurrent calls reserve distinct directories and prevent removal\n'

printf 'occupied\n' >"$dest/.empty.claim"
printf 'keep\n' >"$dest/empty-2/.private"
reject consult ask --timeout 1 <material
[[ $(cat "$sandbox/err") == *非空* && ! -s $dest/.empty-2.claim ]] || fail
[[ $(cat "$dest/.empty.claim") == occupied ]] || fail
reject install_skill --uninstall
rm "$dest/empty-2/.private"
: >"$dest/.empty.claim"
mv "$dest/.empty.claim" "$sandbox/real-claim"
ln -s "$sandbox/real-claim" "$dest/.empty.claim"
reject consult ask --timeout 1 <material
reject install_skill --uninstall
[[ ! -s $sandbox/real-claim ]] || fail
rm "$dest/.empty.claim"
mv "$sandbox/real-claim" "$dest/.empty.claim"
printf 'ok - preserve foreign claims and refuse symlinks and nonempty fallback workspaces\n'

# Inject loss of the control pipe before the PID handoff in a private copy.
(
    export CODEX_HOME="$sandbox/controller"
    install_skill >/dev/null
    private=$CODEX_HOME/skills/agy/scripts
    mkfifo "$TRACE/handshake" "$TRACE/finished"
    exec 5<>"$TRACE/handshake" 6<>"$TRACE/finished"
    cat >"$sandbox/bin/agy" <<'FAKE'
#!/bin/bash
printf '%s\n' "$$" >"$TRACE/handshake"
IFS= read -r -t 5 _ <>"$TRACE/fifo"
printf 'orphan\n' >"$TRACE/finished"
FAKE
    sed -e '/^watchdog() {$/a\
    return 1' -e '/^    if "\$stopping"; then stop_group KILL/i\
    IFS= read -r -t 4 pid <>"$TRACE/handshake" || exit 1\
    printf "%s\\n" "$pid" >"$TRACE/held-pid"' \
        "$root/scripts/consult-common.sh" >"$private/consult-common.sh"
    start=$SECONDS
    reject bash "$private/consult.sh" ask --timeout 1 <material
    pid=$(cat "$TRACE/held-pid")
    (( SECONDS - start < 4 )) || fail
    if kill -0 "$pid" 2>/dev/null; then
        IFS= read -r -t 1 _ <&6 || :
        if kill -0 "$pid" 2>/dev/null; then fail; fi
    fi
)
printf 'ok - a lost watchdog cannot strand a running CLI at PID handoff\n'

# Cancel only the top-level script. Its CLI must exit before the deadline,
# and direct use from a checkout must remove its temporary workspace.
cat >"$sandbox/bin/agy" <<'FAKE'
#!/bin/bash
printf '%s\n' "$PWD" >"$TRACE/work"
printf '%s\n' "$$" >"$TRACE/ready"
IFS= read -r -t 10 _ <>"$TRACE/fifo"
FAKE
mkfifo "$TRACE/ready"
exec 7<>"$TRACE/ready"
for helper in "$root/skills/agy/scripts/consult.sh" "$script"; do
    bash "$helper" review --timeout 8 <material >out 2>err &
    controller=$!
    IFS= read -r -t 5 cli <&7 || fail
    start=$SECONDS
    kill -TERM "$controller"
    if wait "$controller"; then fail; fi
    [[ $((SECONDS-start)) -lt 5 && ! -s out ]] || fail
    if kill -0 "$cli" 2>/dev/null; then
        IFS= read -r -t 1 _ <&7 || :
        if kill -0 "$cli" 2>/dev/null; then fail; fi
    fi
    [[ ! -d $(cat "$TRACE/work") && ! -s $dest/.empty.claim ]] || fail
done
printf 'ok - cancellation stops the CLI and releases installed and temporary workspaces\n'

install_skill --uninstall
install_skill --uninstall
[[ -f $gscript && ! -e $dest ]] || fail
install_skill grok --uninstall
install_skill grok
[[ -f $gscript && ! -e $dest ]] || fail
grok_consult ask --dry-run <material >/dev/null
install_skill agy
install_skill --uninstall grok
[[ ! -e $gd && -f $script ]] || fail
install_skill --uninstall
[[ ! -e $dest && $(cat "$CODEX_HOME/config.toml") == keep ]] || fail
[[ $(cat "$CODEX_HOME/skills/other/SKILL.md") == keep ]] || fail
printf 'ok - uninstall leaves other skills and config untouched\n'
