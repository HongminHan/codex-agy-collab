#!/bin/bash
# Offline ACP tests. No real account, user media, decoder or auxiliary runtime.
set -euo pipefail
unset CDPATH
root=$(cd -P -- "$(dirname -- "$0")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/agy-media.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
cd -P -- "$work"
home="$PWD/test home"
mkdir -p "$home/.local/bin" temp
mkfifo "$home/block"
install_skill() { env -i HOME="$home" PATH='' /bin/bash "$root/install.sh" "$@"; }
run() {
    env -i HOME="$home" TMPDIR="$PWD/temp" PATH='' CODEX_AGY_NODE=/does/not/exist \
        TEST_CASE="$scenario" /bin/bash "$entry" "$@"
}
fail() { printf 'media test failed at %s (%s)\n' "${BASH_LINENO[0]}" "$scenario" >&2; exit 1; }
reject() {
    if run "$@" >out 2>err; then fail; fi
    [[ ! -s out && -s err ]] || fail
}
clean() {
    [[ ! -s $skill/.empty.claim && ! -s $skill/.empty-2.claim && -z $(ls -A temp) ]] || fail
}

# Tiny PCM WAV and ISO BMFF transport fixture. No decoder is needed.
wav='私密 voice.WAV'
mp4='私密 clip.Mp4'
printf 'RIFF\054\000\000\000WAVEfmt \020\000\000\000\001\000\001\000\100\037\000\000\200\076\000\000\002\000\020\000data\010\000\000\000\000\000\001\000\000\000\377\377' >"$wav"
printf '\000\000\000\030ftypisom\000\000\002\000isommp41\000\000\000\010mdat' >"$mp4"
wavhash=cdbfbd9554dd305f9e8198b15b024223913bad8a49d363745586e28bf0de1797
mp4hash=224dc1959674edd3ff151639649f3faa0a2da48805ada1992c4b1f7ffd10390a
wavdata=$(base64 <"$wav" | tr -d '\r\n')
mp4data=$(base64 <"$mp4" | tr -d '\r\n')
scenario=ok
install_skill
skill="$home/.codex/skills/agy"
installed=$skill/scripts/consult.sh
entry=$installed
cmp "$root/skills/agy/scripts/media.sh" "$skill/scripts/media.sh"
run transcribe --audio "$wav" --dry-run </dev/null >preview
info=$(cat preview)
[[ $info == *'"preview":true'*'逐字转写'*'"mode":"transcribe"'*'"mimeType":"audio/wav","bytes":52'*"$wavhash"* ]] || fail
[[ $info != *私密* && $info != *"$wavdata"* ]] || fail
run video --video "$mp4" --dry-run <<<'请检查字幕' >preview
info=$(cat preview)
[[ $info == *'请检查字幕'*'video/mp4'*"$mp4hash"* && $info != *私密* && $info != *"$mp4data"* ]] || fail
reject transcribe --audio "$wav" </dev/null
printf 'ok - offline previews, fixed SHA-256, no paths or base64, CLI absent\n'

cli="$home/.local/bin/agy"
cat >"$cli" <<'MOCK'
#!/bin/bash
set -eu
printf x >>"$HOME/calls"
shopt -s nullglob dotglob
entries=(*)
(( ${#entries[@]} == 0 )) || exit 10
[[ $* == *'read_file(*)'*'write_file(*)'*'command(*)'*'mcp(*)'*'acp --sandbox --disable-telemetry --include-default-customizations=false'* ]] || exit 11
[[ $* != *私密* && $* != *'用中文回答'* ]] || exit 12
IFS= read -r line
[[ $line == *'"initialize"'*'"readTextFile":false,"writeTextFile":false'*'"terminal":false'* ]] || exit 13
a=true v=true
case $TEST_CASE in
    no_audio) a=false ;;
    no_video) v=false ;;
esac
printf '{"jsonrpc":"2.0","id":1,"result":{"protocolVersion":1,"agentCapabilities":{"promptCapabilities":{"audio":%s,"embeddedContext":%s,"image":false}}}}\n' "$a" "$v"
IFS= read -r line
[[ $line == *'"session/new"'*'"mcpServers":[]'* ]] || exit 14
echo '{"jsonrpc":"2.0","id":2,"result":{"sessionId":"test"}}'
IFS= read -r line
printf '%s\n' "$line" >"$HOME/request"
[[ $line == *'"session/prompt"'*'"sessionId":"test"'*'"type":"text"'* ]] || exit 15
[[ $line != *私密* && $line != *"$HOME"* ]] || exit 16
echo '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"elsewhere","update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":"not this session"}}}}'
echo '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"test","update":{"sessionUpdate":"agent_thought_chunk","content":{"type":"text","text":"internal"}}}}'
echo '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"test","update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":" "}}}}'
case $TEST_CASE in
    timeout) IFS= read -r -t 10 line <>"$HOME/block"; exit 1 ;;
    tool) echo '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"test","update":{"sessionUpdate":"tool_call"}}}' ;;
    permission) echo '{"jsonrpc":"2.0","id":99,"method":"session/request_permission"}' ;;
    malformed) echo '{"jsonrpc":"2.0","id":3,"id":3,"result":{"stopReason":"end_turn"}}' ;;
    rpc_error) echo '{"jsonrpc":"2.0","id":3,"error":{"code":-1}}' ;;
    eof) exit 1 ;;
esac
if [[ $TEST_CASE != blank ]]; then
    echo '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"test","update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":"第一句\n"}}}}'
    echo '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"test","update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":"\"第二句\""}}}}'
fi
if [[ $TEST_CASE == partial ]]; then
    echo '{"jsonrpc":"2.0","id":3,"result":{"stopReason":"max_tokens"}}'
else
    echo '{"jsonrpc":"2.0","id":3,"result":{"stopReason":"end_turn"}}'
fi
MOCK
chmod +x "$cli"
cp "$cli" "$home/.local/bin/grok"
env -i HOME="$home" PATH='' CODEX_AGY_NODE=system /bin/bash "$entry" doctor >info
[[ $(cat info) == *'音频、转写和视频审查'* ]] || fail
install_skill grok
entry="$home/.codex/skills/grok/scripts/consult.sh"
[[ ! -e $home/.codex/skills/grok/scripts/media.sh ]] || fail
[[ $(run --help) != *transcribe* ]] || fail
reject audio --audio "$wav" <<<listen
reject video --video "$mp4" <<<watch
reject transcribe --audio "$wav" </dev/null
install_skill grok --uninstall
entry=$installed
reject video --dry-run <<<review
reject audio --video "$mp4" <<<listen
reject transcribe --audio "$wav" --video "$mp4" </dev/null
reject video --video "$mp4" --video "$mp4" <<<watch
reject audio --audio "$wav" --model test <<<listen
reject visual --audio "$wav" <<<review
reject video --image "$mp4" <<<review
reject transcribe --audio "$wav" --sha256 bad </dev/null
reject audio --audio "$wav" <<<'password=DUMMY_FOR_TEST_ONLY'
reject video --video "$mp4" --timeout 0 <<<watch
reject audio --audio missing.wav </dev/null
ln -s "$wav" link.wav
reject transcribe --audio link.wav </dev/null
reject audio --audio "$home/block" <<<listen
cp "$mp4" wrong.wav
reject audio --audio wrong.wav <<<listen
cp wrong.wav 'bogus.wav:524946460000000057415645'
reject audio --audio 'bogus.wav:524946460000000057415645' <<<listen
cp "$wav" wrong.mp4
reject video --video wrong.mp4 <<<review
# These short headers exercise format selection only, not codec support.
check_header() {
    printf '%b%040d' "$3" 0 >"sample.$2"
    run "$1" "--$1" "sample.$2" --dry-run </dev/null >preview
    [[ $(cat preview) == *"\"mimeType\":\"$4\""* ]] || fail
}
check_header audio mp3 'ID3\004' audio/mpeg
check_header audio mp3 '\0377\0373' audio/mpeg
check_header audio flac 'fLaC' audio/flac
check_header audio m4a '\0000\0000\0000\0030ftypM4A ' audio/mp4
check_header video mov '\0000\0000\0000\0030ftypqt  ' video/quicktime
check_header video webm '\0032\0105\0337\0243' video/webm
check_header video avi 'RIFFxxxxAVI ' video/x-msvideo
cp sample.m4a not-video.mp4
reject video --video not-video.mp4 </dev/null
cp "$wav" changed.wav
printf x >>changed.wav
reject transcribe --audio changed.wav --sha256 "$wavhash" </dev/null
[[ $(cat err) == *SHA-256* ]] || fail
{ cat "$mp4"; head -c 12582880 /dev/zero; } >limit.mp4
run video --dry-run --video limit.mp4 </dev/null >preview
[[ $(cat preview) == *'"bytes":12582912'* ]] || fail
printf x >>limit.mp4
reject video --video limit.mp4 <<<watch
[[ ! -e $home/calls ]] || fail
printf 'ok - agy only, validation, changed files and 12 MiB boundary before CLI startup\n'

for entry in "$root/skills/agy/scripts/consult.sh" "$installed"; do
    : >"$home/calls"
    run audio --timeout 6 --audio "$PWD/$wav" --sha256 "$wavhash" <<<'评估 "背景声"' >out
    request=$(cat "$home/request")
    [[ $request == *'评估 \"背景声\"'*'"type":"audio","mimeType":"audio/wav","data":"'"$wavdata"'"'* ]] || fail
    [[ $(cat out) == *'"provider":"agy","stopReason":"end_turn","mode":"audio"'*"$wavhash"*'"answer":" 第一句\n\"第二句\""'* ]] || fail
    run transcribe --audio "$wav" </dev/null >out
    [[ $(cat "$home/request") == *'逐字转写'*"$wavdata"* && $(cat out) == *'"mode":"transcribe"'* ]] || fail
    run video --video "$mp4" --sha256 "$mp4hash" --timeout 6 <<<'看转场' >out
    request=$(cat "$home/request")
    [[ $request == *'看转场'*'"type":"resource","resource":{"uri":"file:///clip.mp4","mimeType":"video/mp4","blob":"'"$mp4data"'"'* ]] || fail
    [[ $(cat out) == *'"mode":"video"'*"$mp4hash"* && $(cat out) != *internal* ]] || fail
    run transcribe --video "$mp4" </dev/null >out
    [[ $(cat "$home/request") == *'逐字转写'*'"type":"resource"'*"$mp4data"* ]] || fail
    [[ $(cat "$home/calls") == xxxx ]] || fail
    clean
done
printf 'ok - installed and checkout ACP, raw audio and video bytes, both transcription inputs, session isolation\n'

for scenario in no_audio no_video permission tool malformed rpc_error blank partial eof timeout; do
    : >"$home/calls"
    : >"$home/request"
    if [[ $scenario == no_audio ]]; then
        reject audio --audio "$wav" <<<listen
    else
        reject video --timeout 2 --video "$mp4" <<<watch
    fi
    [[ $(cat "$home/calls") == x ]] || fail
    case $scenario in
        no_*) [[ ! -s $home/request && $(cat err) == *'未发送附件'* ]] || fail ;;
        timeout) [[ $(cat err) == *超时* ]] || fail ;;
        *) [[ -s $home/request ]] || fail ;;
    esac
    clean
done
install_skill --uninstall
printf 'ok - no send on missing capability, no tools, no partial answers, timeout cleanup, no retries\n'
