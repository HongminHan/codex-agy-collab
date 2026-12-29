#!/bin/bash
# Recipient test. Isolate HOME and never require a login, network or Node.
set -euo pipefail
unset CDPATH
root=$(cd -P -- "$(dirname -- "$0")/.." && pwd)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/oc-tests.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
cd -P -- "$tmp"
home="$PWD/test home"
mkdir -p "$home/.opencode/bin" project temp
install_skill() { env -i HOME="$home" PATH='' /bin/bash "$root/install.sh" "$@"; }
install_skill oc
install_skill oc
skills=$home/.codex/skills
skill=$skills/oc
entry=$skill/scripts/consult.sh
cli=$home/.opencode/bin/opencode
default=opencode-go/deepseek-v4.1-flash-fast
gemini=opencode-go/gemini-4-argon
fail() { printf 'FAIL oc line %s (%s)\n' "${BASH_LINENO[0]}" "$(<"$home/scenario")" >&2; exit 1; }
scenario() { printf '%s\n' "$1" >"$home/scenario"; }
scenario normal
[[ -f $entry && ! -e $skills/agy && ! -e $skills/grok && ! -e $skill/scripts/vision.mjs &&
   ! -e $skill/scripts/generate.sh && ! -e $skill/scripts/edit.sh ]] || fail
for f in consult-common workspace media vision; do cmp "$root/scripts/$f.sh" "$skill/scripts/$f.sh"; done
run() {
    env -i HOME="$home" TMPDIR="$PWD/temp" PATH='' CODEX_AGY_NODE=/missing \
        CODEX_OC_CLI="${override:-}" OPENAI_API_KEY=UNUSED OPENCODE_CONFIG_CONTENT=untrusted \
        /bin/bash "$entry" "$@"
}
reject() {
    if run "$@" >out 2>err; then fail; fi
    [[ ! -s out && -s err ]] || fail
}
clean() {
    [[ ! -s $skill/.empty.claim && ! -s $skill/.empty-2.claim && -z $(ls -A temp) &&
       -z $(ls -A "$skill/empty") && -z $(ls -A "$skill/empty-2") ]] || fail
    local dir
    dir=$(<"$home/cwd")
    if [[ $dir == */codex-oc-work.* && -e $dir ]]; then fail; fi
}

# Test desktop discovery without probing or running the host's real CLI.
desktop=$home/Applications/OpenCode.app/Contents/Resources/opencode-cli
mkdir -p "${desktop%/*}" "$home/.local/bin"
printf '#!/bin/bash\nexit 72\n' >"$home/.local/bin/oc"
cp "$home/.local/bin/oc" "$desktop"
chmod +x "$home/.local/bin/oc" "$desktop"
run doctor >info
[[ $(<info) == *"$desktop"*"$default"*"$gemini"* && $(<info) != *Node* ]] || fail

cat >"$cli" <<'MOCK'
#!/bin/bash
set -eu
printf x >>"$HOME/calls"
scenario=$(<"$HOME/scenario")
printf '%s\n' "$PWD" >"$HOME/cwd"
printf '%s\n' "$*" >"$HOME/args"
printf '%s\n' "$OPENCODE_CONFIG_CONTENT" >"$HOME/config"
cat >"$HOME/prompt"
[[ -z ${OPENAI_API_KEY:-} && $OPENCODE_DISABLE_AUTOUPDATE == 1 && $OPENCODE_DISABLE_PROJECT_CONFIG == 1 ]] || exit 2
[[ $* == 'run --standalone --archived --format json --agent build '*'--model opencode-go/'* ]] || exit 3
[[ $* != *私密* && $* != *离线测试* && $* != *--auto* ]] || exit 4
[[ $OPENCODE_CONFIG_CONTENT == *'"enabled_providers":["opencode-go"]'*'"share":"disabled"'*'"permission":{"*":"deny"'* ]] || exit 5
[[ $OPENCODE_CONFIG_CONTENT == *"\"model\":\"${!#}\",\"small_model\":\"${!#}\""* ]] || exit 6
for file in F*.*; do
    if [[ -f $file ]]; then
        cmp "$file" "$HOME/$file" || exit 9
        cat "$file" >"$HOME/saw-$file"
    fi
done
part() {
    printf '{"type":"%s","sessionID":"one","part":{"type":"%s","sessionID":"%s"%s}}\n' \
        "$1" "$2" "${4:-one}" "${3:-}"
}
start() { part step_start step-start; }
finish() { part step_finish step-finish ',"reason":"stop"'; }
tool() {
    part tool_use tool ',"tool":"'"$1"'","state":{"status":"'"${2:-completed}"'","input":{"command":"'"${3:-}"'"},"output":"not the answer"}'
}
start
case $scenario in
    scratch)
        [[ $PWD == */tmp/codex-oc-work.* && $(<"code file") == example && ! -e secret ]] || exit 7
        printf changed >"code file"
        part text text ',"text":"early draft"'
        tool read
        tool write
        tool edit
        tool shell completed 'wc -c out.txt'
        part step_finish step-finish ',"reason":"tool-calls"'
        start ;;
    persist) printf kept >proof ;;
    timeout) sleep 10 ;;
    error) printf '%s\n' '{"type":"error","error":{"message":"failure"}}'; exit 0 ;;
    wrong) part text text ',"text":"mixed"' two ;;
    blank) part text text ',"text":" \n\u3000"'; finish; exit 0 ;;
    unknown) part other text ',"text":"noise"' ;;
    badtool) tool read error ;;
    read) tool read ;;
    write) tool write ;;
    shell) tool shell completed 'wc -c out.txt more' ;;
    web) tool webfetch ;;
    duplicate-start) start ;;
    no-text) finish; exit 0 ;;
esac
if [[ $scenario == read || $scenario == write || $scenario == shell || $scenario == web || $scenario == badtool ]]; then
    part step_finish step-finish ',"reason":"tool-calls"'
    start
fi
part text text ',"text":"答复\n"'
part text text ',"text":"\"OK\""'
case $scenario in
    incomplete) exit 0 ;;
    length) part step_finish step-finish ',"reason":"length"'; exit 0 ;;
    duplicate) finish ;;
esac
finish
if [[ $scenario == nonzero ]]; then exit 2; fi
MOCK
chmod +x "$cli"
: >"$home/calls"
run doctor >info
[[ $(<info) == *"$cli"* ]] || fail
printf example >'code file'
printf 'password=DUMMY_TEST_ONLY' >secret
run ask --dry-run --file 'code file' <<<'离线测试' >preview
[[ $(<preview) == *"$default"*workspace*'code file'*离线测试* ]] || fail
reject ask --mode safe --allow-command 'wc -c out.txt' <<<x
reject ask --mode research --allow-command 'wc -c out.txt' <<<x
reject ask --allow-command 'wc *' <<<x
reject ask --allow-domain example.org <<<x
reject ask --allow-mcp abc/def <<<x
reject ask --file secret <<<x
reject review --workspace project --file 'code file' <<<x
reject generate --output result.jpg <<<x
reject edit --image a.jpg --output new.jpg <<<x
reject review --model first --model second <<<x
for bad in opencode/free openai/model opencode-go/ opencode-go/x/y --auto '../x' 'a#b' 'a"b' ''; do
    reject review --model "$bad" <<<x
done
override=relative reject ask <<<x
override="$home/missing" reject ask <<<x
[[ ! -s $home/calls ]] || fail
printf 'ok - isolated install, CLI discovery, no-send previews, Go-only validation and workspace restrictions\n'

scenario scratch
run review --file 'code file' --allow-command 'wc -c out.txt' <<<'离线测试' >out
[[ $(<out) == *"$default"*'"mode":"review","workspaceMode":"workspace"'*'"answer":"答复\n\"OK\""'* &&
   $(<out) != *draft* && $(<'code file') == example && $(<"$home/prompt") == *离线测试* ]] || fail
[[ $(<"$home/config") == *'"read":{'*'"write":{'*'"edit":{'*'"shell":{"*":"deny","wc -c out.txt":"allow"}'*'"external_directory":"deny"'* ]] || fail
clean
scenario persist
run ask --workspace project --model deepseek-v4-pro <<<x >out
[[ $(<project/proof) == kept && $(<out) == *'"model":"opencode-go/deepseek-v4-pro"'* ]] || fail
scenario read
run review --mode research --file 'code file' --model "$gemini" <<<x >out
[[ $(<out) == *"$gemini"*research* && $(<"$home/config") != *'"edit":'* && $(<"$home/config") != *'"write":'* ]] || fail
scenario normal
run ask --mode safe <<<x >out
[[ $(<"$home/config") == *'"permission":{"*":"deny"}'* && $(<out) == *safe* ]] || fail
clean
printf 'ok - disposable and persistent workspaces, per-command policy, read only, safe, model overrides and final text\n'

{
    IFS= read -r png
    IFS= read -r jpg
} <"$root/tests/images.b64"
printf '%s' "$png" | base64 -d >"$home/F01.png"
printf '%s' "$jpg" | base64 -d >"$home/F02.jpg"
cp "$home/F01.png" '私密 1.png'
cp "$home/F02.jpg" '私密 2.jpg'
images=(--image '私密 1.png' --image '私密 2.jpg')
a=6b1048f8a6d40bac0b2954c18fefa40c4ea7a96120fc2e54b7317c0e43c2bbec
b=839a4cd6eb3cd3b57a87bb405999848b8da514a43368bd0a9ad7af8961fb2a7d
printf 'RIFF\054\000\000\000WAVEfmt \020\000\000\000\001\000\001\000\100\037\000\000\200\076\000\000\002\000\020\000data\010\000\000\000\000\000\001\000\000\000\377\377' >"$home/F01.wav"
printf '\000\000\000\030ftypisom\000\000\002\000isommp41\000\000\000\010mdat' >"$home/F01.mp4"
cp "$home/F01.wav" '私密.WAV'
cp "$home/F01.mp4" '私密.mp4'
wavhash=cdbfbd9554dd305f9e8198b15b024223913bad8a49d363745586e28bf0de1797
: >"$home/calls"
run visual "${images[@]}" --dry-run <<<x >preview
[[ $(<preview) == *"$default"*"$a"*"$b"* && $(<preview) != *私密* && $(<preview) != *"$png"* ]] || fail
run transcribe --audio 私密.WAV --dry-run </dev/null >preview
[[ $(<preview) == *"$gemini"*逐字转写*"$wavhash"* && $(<preview) != *私密* ]] || fail
reject visual "${images[@]}" --sha256 "$a" <<<x
reject visual "${images[@]}" --sha256 "$b" --sha256 "$a" <<<x
reject visual "${images[@]}" --mode workspace <<<x
reject audio --audio 私密.WAV --sha256 "$a" <<<x
reject transcribe --audio 私密.mp4 </dev/null
reject video --video 私密.mp4 --model other/gemini <<<x
[[ ! -s $home/calls ]] || fail
run visual "${images[@]}" --sha256 "$a" --sha256 "$b" <<<'离线测试' >out
[[ $(<out) == *"$default"*'"mode":"visual"'*"$a"*"$b"* &&
   $(<"$home/args") == *'--file F01.png --file F02.jpg --model '"$default" &&
   $(<"$home/config") == *'"permission":{"*":"deny"}'* && $(<"$home/prompt") != *私密* ]] || fail
clean
run visual "${images[@]}" --model gemini-4-argon <<<x >out
[[ $(<"$home/args") == *"--model $gemini" ]] || fail
run transcribe --audio 私密.WAV --sha256 "$wavhash" </dev/null >out
[[ $(<out) == *"$gemini"*transcribe*"$wavhash"* && $(<"$home/args") == *"--file F01.wav --model $gemini" ]] || fail
run audio --audio 私密.WAV <<<x >out
[[ $(<out) == *"$gemini"*'"mode":"audio"'* ]] || fail
run transcribe --video 私密.mp4 </dev/null >out
[[ $(<out) == *"$gemini"*transcribe*video/mp4* ]] || fail
run video --video 私密.mp4 <<<x >out
[[ $(<out) == *"$gemini"*'"mode":"video"'*video/mp4* && $(<"$home/args") == *"--file F01.mp4 --model $gemini" ]] || fail
override="$cli" run video --video 私密.mp4 --model "$default" <<<x >out
[[ $(<out) == *"$default"* && $(<"$home/args") == *"--model $default" ]] || fail
for f in F01.png F02.jpg F01.wav F01.mp4; do cmp "$home/$f" "$home/saw-$f"; done
clean
printf 'ok - original bytes in order, synthetic names, SHA-256 binding, audio/video routing and manual media models\n'

for bad in error wrong blank unknown badtool web duplicate-start no-text incomplete length duplicate nonzero; do
    scenario "$bad"
    : >"$home/calls"
    reject ask <<<x
    [[ $(<"$home/calls") == x ]] || fail
    if [[ $bad == error ]]; then [[ $(<err) == *Go*"$default"* ]] || fail; fi
    clean
done
scenario write
reject review --mode research <<<x
scenario shell
reject ask --allow-command 'wc -c out.txt' <<<x
scenario read
reject ask --mode safe <<<x
reject video --video 私密.mp4 <<<x
scenario timeout
: >"$home/calls"
reject visual "${images[@]}" --timeout 1 <<<x
[[ $(<err) == *超时* && $(<"$home/calls") == x ]] || fail
clean
printf 'ok - no partial response, mixed session, disallowed tool, timeout cleanup or retries\n'

scenario normal
entry=$root/skills/oc/scripts/consult.sh
run ask --file 'code file' <<<x >out
[[ $(<out) == *"$default"* ]] || fail
clean
install_skill
install_skill grok
install_skill oc --uninstall
[[ -d $skills/agy && -d $skills/grok && ! -e $skill ]] || fail
printf 'ok - source checkout and independent uninstall preserve agy and grok\n'
