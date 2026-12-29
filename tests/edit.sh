#!/bin/bash
# Offline edit protocol and publication tests, including installed copies.
set -euo pipefail
unset CDPATH
root=$(cd -P -- "$(dirname -- "$0")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/image-edit-tests.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
cd -P -- "$work"
home="$PWD/new user"
mkdir -p "$home/.local/bin" "$home/.grok/bin" temp output
{
    IFS= read -r png
    IFS= read -r jpg
} <"$root/tests/images.b64"
printf '%s' "$png" | base64 -d >"$home/sample.png"
printf '%s' "$jpg" | base64 -d >"$home/sample.jpg"
source_name='私密 "original".png'
cp "$home/sample.png" "$source_name"
ln -s "$source_name" link.png
head -c 4194305 /dev/zero >large.png
head -c 50 "$source_name" >broken.png
png_hash=6b1048f8a6d40bac0b2954c18fefa40c4ea7a96120fc2e54b7317c0e43c2bbec
jpg_hash=839a4cd6eb3cd3b57a87bb405999848b8da514a43368bd0a9ad7af8961fb2a7d
brief=$'只改成红色\n保留 "ABC" $(exit 1)'
dest='output/保密目标 "A".jpg'
args=(edit --image "$source_name" --output "$dest")

install_skill() { env -i HOME="$home" PATH='' /bin/bash "$root/install.sh" "$@"; }
consult() {
    env -i HOME="$home" PATH='' TMPDIR="$PWD/temp" CODEX_AGY_NODE=/absent \
        MODE="$mode" /bin/bash "$entry" "$@"
}
fail() { printf 'FAIL %s / %s at line %s\n' "$app" "$mode" "${BASH_LINENO[0]}" >&2; exit 1; }
reject() {
    if consult "$@" >out 2>err; then fail; fi
    [[ ! -s out && -s err ]] || fail
}
clean() {
    cmp "$home/sample.png" "$source_name"
    [[ -z $(ls -A output) && -z $(ls -A temp) && ! -s $skill/.empty.claim && ! -s $skill/.empty-2.claim ]] || fail
    if [[ $app == grok ]]; then
        [[ ! -e $(cat "$home/cwd") ]] || fail
    fi
}

cat >mock <<'MOCK'
#!/bin/bash
set -eu
PATH=/usr/bin:/bin
app=${0##*/}
printf x >>"$HOME/calls"
printf '%s\n' "$PWD" >"$HOME/cwd"
[[ $* != *私密* && $* != *保密目标* && $* != *红色* && $* != *reference.* ]] || exit 10
shopt -s nullglob dotglob
entries=(*)
id=01234567-abcd-4321-9876-123456789abc
input=png output=jpg
if [[ $MODE == jpeg ]]; then input=jpg output=png; fi
if [[ $app == agy ]]; then
    (( ${#entries[@]} == 0 )) || exit 11
    [[ $* == *'read_file(*)'*'write_file(*)'*'command(*)'*'mcp(*)'*'acp --sandbox --disable-telemetry --include-default-customizations=false'* ]] || exit 12
    IFS= read -r line
    [[ $line == *'"initialize"'*'"readTextFile":false,"writeTextFile":false'*'"terminal":false'* ]] || exit 13
    image=true
    if [[ $MODE == incapable ]]; then image=false; fi
    printf '{"jsonrpc":"2.0","id":1,"result":{"protocolVersion":1,"agentCapabilities":{"promptCapabilities":{"image":%s}}}}\n' "$image"
    IFS= read -r line
    [[ $line == *'"session/new"'*'"mcpServers":[]'* ]] || exit 14
    if [[ $MODE == bad_session ]]; then id='../bad'; fi
    printf '{"jsonrpc":"2.0","id":2,"result":{"sessionId":"%s"}}\n' "$id"
    IFS= read -r line
    printf '%s\n' "$line" >"$HOME/request"
    dir=$HOME/.gemini/antigravity-cli/brain/$id
else
    (( ${#entries[@]} == 1 )) || exit 15
    ref=$PWD/reference.$input
    [[ $PWD == */tmp/codex-grok-edit.* && -f $ref && ! -L $ref ]] || exit 16
    cmp "$ref" "$HOME/sample.$input" >/dev/null
    [[ $(ls -ld "$ref") == -r--------* && $(ls -ld .) == drwx------* ]] || exit 17
    [[ $* == *'--no-memory --no-subagents --disable-web-search --tools image_edit --permission-mode dontAsk --allow image_edit --sandbox enabled -p' && $* != *image_gen* ]] || exit 18
    cat >"$HOME/request"
    [[ $(cat "$HOME/request") == *image_edit*"$ref"* && $(cat "$HOME/request") != *'<REFERENCE>'* ]] || exit 19
    dir=$HOME/.grok/sessions/%2Fempty/$id/images
    printf '{"type":"system","subtype":"init","session_id":"%s"}\n' "$id"
fi
if [[ $MODE == timeout ]]; then exec sleep 12; fi
mkdir -p "$dir"
case $MODE in
    missing) ;;
    unchanged) cp "$HOME/sample.$input" "$dir/result.$input" ;;
    multiple) cp "$HOME/sample.jpg" "$dir/1.jpg"; cp "$HOME/sample.png" "$dir/2.png" ;;
    link) ln -s "$HOME/sample.$output" "$dir/1.$output" ;;
    *) cp "$HOME/sample.$output" "$dir/result.$output" ;;
esac
if [[ $MODE == race ]]; then printf keep >"$HOME/../output/busy.jpg"; fi
if [[ $MODE == mismatch ]]; then id=11111111-1111-1111-1111-111111111111; fi
call=a
if [[ $app == agy ]]; then
    update() {
        printf '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"%s","update":{%s}}}\n' "$id" "$1"
    }
    name=invoke_subagent agent=image-generator status=completed reason=end_turn
    source="/brain/$id/.user_uploaded/uploaded_media_1.$input"
    case $MODE in
        permission) echo '{"jsonrpc":"2.0","id":12,"method":"session/request_permission"}' ;;
        other) name=command ;;
        other_agent) agent=browser ;;
        bad_ref) source=/brain/elsewhere/.user_uploaded/other.png ;;
        failed) status=failed ;;
        partial) reason=cancelled ;;
    esac
    fields="\"name\":\"$name\",\"args\":{\"Prompt\":\"edit $source\",\"TypeName\":\"$agent\"},\"kind\":\"other\",\"title\":\"Run invoke_subagent\""
    start="\"sessionUpdate\":\"tool_call\",\"toolCallId\":\"a\",$fields,\"status\":\"in_progress\""
    if [[ $MODE != no_tool ]]; then
        update "$start"
        if [[ $MODE == twice ]]; then update "$start"; fi
        if [[ $MODE == wrong_id ]]; then call=b; fi
        if [[ $MODE != unfinished ]]; then
            update "\"sessionUpdate\":\"tool_call_update\",\"toolCallId\":\"$call\",$fields,\"status\":\"$status\""
        fi
    fi
    update '"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":"saved /untrusted/path.jpg"}'
    printf '{"jsonrpc":"2.0","id":3,"result":{"stopReason":"%s"}}\n' "$reason"
else
    name=image_edit success='{"type":"ImageEdit"}'
    image="\\\"$ref\\\""
    case $MODE in
        other) name=image_gen ;;
        failed) success=false ;;
        wrong_type) success='{"type":"ImageGen"}' ;;
        bad_ref) image='\"/elsewhere.png\"' ;;
        extra_ref) image+=',\"/elsewhere.png\"' ;;
    esac
    args='"{\"prompt\":\"edit \\\"red\\\"\\nplease\",\"image\":['"$image"'],\"aspect_ratio\":\"3:2\"}"'
    if [[ $MODE == no_args ]]; then args='""'; fi
    step() {
        printf '{"type":"tool_call","subtype":"%s","call_id":"%s","tool_call":{"function":{"name":"%s","arguments":%s%s}}}\n' "$1" "$call" "$name" "$args" "$2"
    }
    if [[ $MODE != no_tool ]]; then
        step started ''
        if [[ $MODE == twice ]]; then step started ''; fi
        if [[ $MODE == wrong_id ]]; then call=b; fi
        if [[ $MODE != unfinished ]]; then step completed ",\"result\":{\"success\":$success}"; fi
    fi
    printf '{"type":"result","subtype":"success","session_id":"%s","is_error":false,"result":"saved /untrusted/path.jpg"}\n' "$id"
    if [[ $MODE == nonzero ]]; then exit 1; fi
fi
MOCK

for app in agy grok; do
    mode=normal
    install_skill "$app"
    skill=$home/.codex/skills/$app
    entry=$skill/scripts/consult.sh
    cmp "$root/scripts/edit.sh" "$skill/scripts/edit.sh"
    consult "${args[@]}" --dry-run <<<"$brief" >preview
    info=$(cat preview)
    [[ $info == *"\"provider\":\"$app\""*'"mode":"edit","preview":true,"input":{"mimeType":"image/png","bytes":68'*"$png_hash"*'保密目标'*'红色'* ]] || fail
    [[ $info != *私密* && $info != *"$png"* && ! -e $dest ]] || fail
    reject "${args[@]}" <<<"$brief"
    if [[ $app == agy ]]; then
        cli=$home/.local/bin/agy
        sessions=$home/.gemini/antigravity-cli/brain
        extra=(incapable bad_session permission partial other_agent)
    else
        cli=$home/.grok/bin/grok
        sessions=$home/.grok/sessions
        extra=(extra_ref no_args wrong_type nonzero)
    fi
    cp mock "$cli"
    chmod +x "$cli"
    : >"$home/calls"
    consult "${args[@]}" --dry-run --sha256 "$png_hash" <<<"$brief" >out
    cmp preview out
    reject edit --output "$dest" <<<"$brief"
    reject edit --image "$source_name" <<<"$brief"
    reject edit --image "$source_name" --output "$source_name" <<<"$brief"
    reject edit --image "$source_name" --output bad.bmp <<<"$brief"
    for invalid in link.png broken.png large.png missing.png; do
        reject edit --image "$invalid" --output "$dest" <<<"$brief"
    done
    reject "${args[@]}" --image "$source_name" <<<"$brief"
    reject "${args[@]}" --output x.png <<<"$brief"
    reject "${args[@]}" --model example <<<"$brief"
    reject "${args[@]}" --aspect 1:1 <<<"$brief"
    reject "${args[@]}" --sha256 bad <<<"$brief"
    reject "${args[@]}" --sha256 "$png_hash" --sha256 "$png_hash" <<<"$brief"
    reject "${args[@]}" --video demo.mp4 <<<"$brief"
    reject "${args[@]}" <<<'password=DUMMY_FOR_TEST_ONLY'
    reject "${args[@]}" </dev/null
    cp "$home/sample.jpg" "$source_name"
    reject "${args[@]}" --sha256 "$png_hash" <<<"$brief"
    [[ $(cat err) == *SHA-256* ]] || fail
    cp "$home/sample.png" "$source_name"
    [[ ! -s $home/calls ]] || fail
    printf 'ok - %s offline edit preview, invalid files, arguments, secrets and changed input\n' "$app"

    consult "${args[@]}" --sha256 "$png_hash" --timeout 5 <<<"$brief" >out
    cmp "$dest" "$home/sample.jpg"
    info=$(cat out)
    request=$(cat "$home/request")
    [[ $info == *'"mode":"edit"'*"$png_hash"*'保密目标'*'"mimeType":"image/jpeg"'* && $info != *untrusted* ]] || fail
    [[ $request != *私密* && $request != *保密目标* && $request != *"$home"* && $request == *红色*'$(exit 1)'* ]] || fail
    if [[ $app == agy ]]; then
        [[ $request == *'"session/prompt"'*image-generator*'"type":"image","mimeType":"image/png","data":"'"$png"'"'*
           && $request != *F01* && $request != *$'\n'* ]] || fail
    else
        [[ $request != *"$png"* && $info != *reference.png* ]] || fail
    fi
    reject "${args[@]}" <<<"$brief"
    [[ $(cat "$home/calls") == x ]] || fail
    rm "$dest"
    clean

    mode=jpeg
    rm -rf "$sessions"
    entry=$root/skills/$app/scripts/consult.sh
    consult edit --image "$home/sample.jpg" --sha256 "$jpg_hash" --output output/new.PNG <<<"$brief" >out
    cmp output/new.PNG "$home/sample.png"
    if [[ $app == agy ]]; then [[ $(cat "$home/request") == *'image/jpeg'*"$jpg"* ]] || fail; fi
    rm output/new.PNG
    clean
    entry=$skill/scripts/consult.sh
    printf 'ok - %s installed and checkout edits, isolated inputs and verified JPEG/PNG\n' "$app"

    for mode in "${extra[@]}" bad_ref missing unchanged multiple link other no_tool twice unfinished failed wrong_id mismatch race timeout; do
        rm -rf "$sessions"
        : >"$home/calls"
        : >"$home/request"
        target=output/busy.jpg
        if [[ $mode == unchanged ]]; then target=output/busy.png; fi
        reject edit --image "$source_name" --output "$target" --timeout 2 <<<"$brief"
        [[ $(cat "$home/calls") == x ]] || fail
        if [[ $mode == incapable || $mode == bad_session ]]; then [[ ! -s $home/request ]] || fail; fi
        if [[ $mode == race ]]; then
            [[ $(cat "$target") == keep ]] || fail
            rm "$target"
        fi
        clean
    done
    [[ $(cat err) == *超时* ]] || fail
    install_skill "$app" --uninstall
    printf 'ok - %s rejects false success, unexpected tools and stale references, no clobber or retry, timeout cleanup\n' "$app"
done
