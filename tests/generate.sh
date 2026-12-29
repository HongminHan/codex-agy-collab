#!/bin/bash
# Offline, including installation into a new home and CLI startup with no PATH.
set -euo pipefail
unset CDPATH
root=$(cd -P -- "$(dirname -- "$0")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/image-tests.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
cd -P -- "$work"
home="$PWD/new user"
mkdir -p "$home/.local/bin" "$home/.grok/bin" temp "output 目录"
{
    IFS= read -r png
    IFS= read -r jpg
} <"$root/tests/images.b64"
printf '%s' "$png" | base64 -d >"$home/fixture.png"
printf '%s' "$jpg" | base64 -d >"$home/fixture.jpg"

install_skill() {
    env -i HOME="$home" PATH='' /bin/bash "$root/install.sh" "$@"
}
consult() {
    env -i HOME="$home" PATH='' TMPDIR="$PWD/temp" CODEX_AGY_NODE=/absent \
        MODE="${mode:-normal}" /bin/bash "$script" "$@"
}
fail() { printf 'FAIL %s / %s at line %s\n' "$app" "$mode" "${BASH_LINENO[0]}" >&2; exit 1; }
reject() {
    if consult "$@" >out 2>err; then fail; fi
    [[ ! -s out && -s err ]] || fail
}

cat >mock <<'MOCK'
#!/bin/bash
set -eu
app=${0##*/}
printf x >>"$HOME/calls"
printf '%s\n' "$@" >"$HOME/args"
shopt -s nullglob dotglob
items=(*)
(( ${#items[@]} == 0 )) || exit 11
PATH=/usr/bin:/bin
cat >"$HOME/request"
id=01234567-abcd-4321-9876-123456789abc
if [[ $app == agy ]]; then
    dir=$HOME/.gemini/antigravity-cli/brain/$id
    echo "{\"event\":\"init\",\"conversation_id\":\"$id\",\"init\":{}}"
    echo '{"event":"step_update","step_update":{"step_type":"agent_response","state":"DONE"}}'
    tool=image-generator
    if [[ $MODE == other ]]; then tool=other; fi
    step="{\"event\":\"step_update\",\"step_update\":{\"step_type\":\"subagent\",\"tool_name\":\"invoke_subagent\",\"state\":\"DONE\",\"subagent_info\":{\"subagents\":[{\"type_name\":\"$tool\"}]}}}"
else
    dir=$HOME/.grok/sessions/%2Fempty/$id/images
    echo "{\"type\":\"system\",\"subtype\":\"init\",\"session_id\":\"$id\"}"
    echo '{"type":"thinking","text":"private"}'
    tool=image_gen
    if [[ $MODE == other ]]; then tool=Bash; fi
    step="{\"type\":\"tool_call\",\"subtype\":\"started\",\"call_id\":\"i\",\"tool_call\":{\"function\":{\"name\":\"$tool\"}}}"
    step+=$'\n'
    step+="{\"type\":\"tool_call\",\"subtype\":\"completed\",\"call_id\":\"i\",\"tool_call\":{\"function\":{\"name\":\"$tool\",\"result\":{\"success\":{}}}}}"
fi
if [[ $MODE == timeout ]]; then exec sleep 12; fi
mkdir -p "$dir"
case $MODE in
    missing) ;;
    stale) cp "$HOME/fixture.jpg" "$dir/1.jpg"; touch -t 200001010000 "$dir/1.jpg" ;;
    link) ln -s "$HOME/fixture.jpg" "$dir/1.jpg" ;;
    hardlink) ln "$HOME/fixture.jpg" "$dir/1.jpg" ;;
    parent) rmdir "$dir"; ln -s "$HOME/elsewhere" "$dir" ;;
    multiple) cp "$HOME/fixture.jpg" "$dir/1.jpg"; cp "$HOME/fixture.png" "$dir/2.png" ;;
    invalid) printf '%080d' 0 >"$dir/1.jpg" ;;
    oversize) head -c 16777217 /dev/zero >"$dir/1.jpg" ;;
    png) cp "$HOME/fixture.png" "$dir/test image.png" ;;
    *) cp "$HOME/fixture.jpg" "$dir/1.jpg" ;;
esac
if [[ $MODE == race ]]; then printf keep >"$HOME/../output 目录/race.jpg"; fi
if [[ $MODE != no_tool ]]; then printf '%s\n' "$step"; fi
if [[ $MODE == twice ]]; then printf '%s\n' "$step"; fi
if [[ $MODE == mismatch ]]; then id=11111111-1111-1111-1111-111111111111; fi
# The reply intentionally claims a different file. Never follow it.
if [[ $app == agy ]]; then
    final="{\"event\":\"result\",\"result\":{\"conversation_id\":\"$id\",\"status\":\"SUCCESS\",\"response\":\"$HOME/fixture.png\"}}"
else
    final="{\"type\":\"result\",\"subtype\":\"success\",\"session_id\":\"$id\",\"is_error\":false,\"result\":\"$HOME/fixture.png\"}"
fi
echo "$final"
if [[ $MODE == duplicate ]]; then echo "$final"; fi
if [[ $MODE == nonzero ]]; then exit 2; fi
MOCK

prompt=$'画一只橙色的狐狸\n"你好" $(exit 1)'
for app in agy grok; do
    mode=normal
    install_skill "$app"
    skill="$home/.codex/skills/$app"
    script=$skill/scripts/consult.sh
    cmp "$root/scripts/generate.sh" "$skill/scripts/generate.sh"
    dest='output 目录/private name "1".jpg'
    for aspect in auto 1:1 3:2 2:3 16:9 9:16; do
        consult generate --dry-run --aspect "$aspect" --output "$dest" <<<"$prompt" >out
        [[ $(cat out) == *'"preview":true'*"$aspect"*'private name'*'狐狸'* ]] || fail
    done
    [[ ! -e $dest ]] || fail
    if [[ $app == agy ]]; then cli=$home/.local/bin/agy; else cli=$home/.grok/bin/grok; fi
    cp mock "$cli"
    chmod +x "$cli"
    : >"$home/calls"
    reject generate <<<"$prompt"
    reject generate --output "$dest" --aspect 4:3 <<<"$prompt"
    reject generate --output "$dest" --aspect auto --aspect 1:1 <<<"$prompt"
    reject generate --output "$dest" --output different.jpg <<<"$prompt"
    reject generate --output absent/new.jpg <<<"$prompt"
    reject generate --output a.svg <<<"$prompt"
    reject generate --output "$skill/empty/a.jpg" <<<"$prompt"
    reject generate --output "$dest" --image foo.png <<<"$prompt"
    reject generate --output "$dest" --model bad <<<"$prompt"
    reject generate --output "$dest" --timeout 0 <<<"$prompt"
    reject generate --output "$dest" <<<'password=DUMMY_FOR_TEST_ONLY'
    reject generate --output "$dest" <<<''
    reject ask --output "$dest" <<<"$prompt"
    reject review --aspect 1:1 <<<"$prompt"
    reject visual --output "$dest" <<<"$prompt"
    ln -s /does-not-exist broken.jpg
    reject generate --output broken.jpg <<<"$prompt"
    rm broken.jpg
    [[ ! -s $home/calls ]] || fail

    consult generate --output "$dest" --aspect 3:2 --timeout 6 <<<"$prompt" >out
    cmp "$dest" "$home/fixture.jpg"
    [[ $(cat out) == *"\"provider\":\"$app\""*'private name \"1\".jpg'*'"mimeType":"image/jpeg"'*'"aspect":"3:2"'* ]] || fail
    reject generate --output "$dest" <<<"$prompt"
    cmp "$dest" "$home/fixture.jpg"
    rm "$dest"
    args=$(cat "$home/args")
    request=$(cat "$home/request")
    [[ $(cat "$home/calls") == x && $args != *狐狸* && $args == *--sandbox* && $args != *skip-permissions* ]] || fail
    [[ $request == *'3:2'*'狐狸'*'$(exit 1)'* && $request != *'private name'* ]] || fail
    if [[ $app == agy ]]; then
        [[ $args == *'read_file(*)'*'write_file(*)'*'command(*)'*'mcp(*)'* && $args == *'--input-format'*'stream-json'* ]] || fail
        [[ $request == *image-generator* && $request != *$'\n'* ]] || fail
    else
        [[ $args == *$'--tools\nimage_gen\n'* && $args == *$'--allow\nimage_gen\n'* && $args == *dontAsk* ]] || fail
        [[ $args == *--no-memory*--no-subagents*--disable-web-search* && $request == *image_gen* ]] || fail
    fi
    printf 'ok - %s preview, validation, isolation, native tools and verified JPEG\n' "$app"

    sessions=$home/.gemini/antigravity-cli/brain
    if [[ $app == grok ]]; then sessions=$home/.grok/sessions; fi
    rm -rf "$sessions"
    mode=png
    consult generate --output "$PWD/out.PNG" <<<"$prompt" >out
    cmp out.PNG "$home/fixture.png"
    [[ $(cat out) == *'"mimeType":"image/png"'*'"aspect":"auto"'* ]] || fail
    rm out.PNG
    mkdir "$home/elsewhere"
    cp "$home/fixture.jpg" "$home/elsewhere/test.jpg"
    for mode in missing stale link hardlink parent multiple invalid oversize png no_tool other twice mismatch duplicate nonzero race timeout; do
        rm -rf "$sessions"
        : >"$home/calls"
        target="output 目录/$mode.jpg"
        reject generate --output "$target" --timeout 2 <<<"$prompt"
        [[ $(cat "$home/calls") == x && ! -s $skill/.empty.claim ]] || fail
        if [[ $mode == race ]]; then
            [[ $(cat "$target") == keep ]] || fail
            rm "$target"
        else
            [[ ! -e $target && ! -L $target ]] || fail
        fi
        [[ -z $(ls -A "output 目录") && -z $(ls -A temp) ]] || fail
    done
    [[ $(cat err) == *超时* ]] || fail
    # The checkout shares the helper rather than using the installed copy.
    script=$root/skills/$app/scripts/consult.sh
    mode=normal
    rm -rf "$sessions"
    consult generate --output "$dest" <<<"$prompt" >out
    cmp "$dest" "$home/fixture.jpg"
    [[ -z $(ls -A temp) ]] || fail
    rm "$dest"
    rm -rf "$home/elsewhere"
    install_skill "$app" --uninstall
    printf 'ok - %s PNG, untrusted paths, stale and missing images, protocol errors, no clobber, timeout and cleanup\n' "$app"
done
