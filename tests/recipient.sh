#!/bin/bash
# Run from an extracted ZIP. No Node.js, real CLI, account or network needed.
set -euo pipefail
unset CDPATH
root=$(cd -P -- "$(dirname -- "$0")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/recipient.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
cd -P -- "$work"
home="$PWD/new user"
mkdir -p "$home/.local/bin" "$home/.grok/bin" temp

install() {
    env -i HOME="$home" PATH='' /bin/bash "$root/install.sh" "$@"
}
consult() {
    # Intentionally no PATH entries, app hints, inherited Node or custom CODEX_HOME.
    env -i HOME="$home" TMPDIR="$PWD/temp" PATH='' OSTYPE=linux-gnu \
        /bin/bash "$home/.codex/skills/$app/scripts/consult.sh" "$@"
}

{
    IFS= read -r png
    IFS= read -r jpg
} <"$root/tests/images.b64"
printf '%s' "$png" | base64 -d >"private name.png"
printf '%s' "$jpg" | base64 -d >"另一张.jpg"
images=(--image 'private name.png' --image "$PWD/另一张.jpg")

# This server uses only Bash builtins. The fixture bytes are public test data.
cat >mock <<'MOCK'
#!/bin/bash
set -eu
app=${0##*/}
printf x >>"$HOME/calls"
shopt -s nullglob dotglob
items=(*)
(( ${#items[@]} == 0 )) || exit 10
[[ $* == *--sandbox* ]] || exit 11
IFS= read -r line
if [[ $line != *'"method":"initialize"'* ]]; then
    if [[ $app == grok ]]; then
        while IFS= read -r more; do line+=$more; done
    fi
    [[ $line == *'离线文本'* ]] || exit 12
    if [[ $app == agy ]]; then
        echo '{"event":"result","result":{"status":"SUCCESS","response":"text ok"}}'
    else
        echo '{"type":"result","subtype":"success","is_error":false,"result":"text ok"}'
    fi
    exit 0
fi
echo '{"jsonrpc":"2.0","id":1,"result":{"protocolVersion":1,"agentCapabilities":{"promptCapabilities":{"image":true}}}}'
IFS= read -r line
[[ $line == *'"session/new"'* && $line == *'"mcpServers":[]'* ]] || exit 13
echo '{"jsonrpc":"2.0","id":2,"result":{"sessionId":"unique"}}'
IFS= read -r line
[[ $line == *'"session/prompt"'* && $line == *'"sessionId":"unique"'* ]] || exit 14
[[ $line == *F01*'image/png'*F02*'image/jpeg'* && $line != *'private name'* && $line != *'另一张'* ]] || exit 15
echo '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"unique","update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":"看图 \"F01\""}}}}'
echo '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"unique","update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":" 与 F02"}}}}'
echo '{"jsonrpc":"2.0","id":3,"result":{"stopReason":"end_turn"}}'
MOCK

install
[[ ! -e $home/.codex/skills/grok ]] || exit 1
for app in agy grok; do
    if [[ $app == grok ]]; then install grok; fi
    if consult doctor >info 2>err; then exit 1; fi
    [[ $(cat err) == *未找到* ]] || exit 1
    consult ask --dry-run <<<'离线文本' >text
    consult review --dry-run <<<'离线文本' >review
    consult visual --dry-run "${images[@]}" <<<'请审图' >preview
    [[ $(cat preview) == *'"preview":true'*F01*F02* ]] || exit 1
    if [[ $app == agy ]]; then cli=$home/.local/bin/agy; else cli=$home/.grok/bin/grok; fi
    cp mock "$cli"
    chmod +x "$cli"
    : >"$home/calls"
    consult doctor >info
    [[ $(cat info) == *'Bash + '* ]] || exit 1
    consult visual --dry-run "${images[@]}" <<<'请审图' >again
    cmp preview again
    [[ ! -s $home/calls ]] || exit 1
    for mode in ask review; do
        consult "$mode" --timeout 5 <<<'离线文本' >answer
        [[ $(cat answer) == *'text ok'* ]] || exit 1
    done
    consult visual "${images[@]}" --timeout 5 <<<'请审图' >answer
    [[ $(cat answer) == *'"stopReason":"end_turn"'*'看图 \"F01\" 与 F02'* ]] || exit 1
    [[ $(cat "$home/calls") == xxx ]] || exit 1
    [[ -z $(ls -A temp) ]] || exit 1
    printf 'ok - %s first use with empty PATH, offline previews, text and multi-image ACP\n' "$app"
done
install --uninstall
install grok --uninstall
