#!/bin/bash
# Offline agy text permissions. No real account, CLI, project or PATH.
set -euo pipefail
unset CDPATH
root=$(cd -P -- "$(dirname -- "$0")/.." && pwd)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/workspace-tests.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
cd -P -- "$tmp"
home="$PWD/test home"
mkdir -p "$home/.local/bin" temp 'sample dir' 'own project'
install_skill() { env -i HOME="$home" PATH='' /bin/bash "$root/install.sh" "$@"; }
install_skill
skill=$home/.codex/skills/agy
entry=$skill/scripts/consult.sh
cmp "$root/scripts/workspace.sh" "$skill/scripts/workspace.sh"
fail() { printf 'FAIL workspace line %s\n' "${BASH_LINENO[0]}" >&2; exit 1; }
consult() {
    env -i HOME="$home" PATH='' TMPDIR="$PWD/temp" SCENARIO="${scenario:-normal}" \
        /bin/bash "$entry" "$@" <<<'请根据材料验证假设。'
}
reject() {
    if consult "$@" >out 2>err; then fail; fi
    [[ ! -s out && -s err ]] || fail
}
clean() {
    [[ ! -s $skill/.empty.claim && ! -s $skill/.empty-2.claim &&
       -z $(ls -A temp) && -z $(ls -A "$skill/empty") && -z $(ls -A "$skill/empty-2") ]] || fail
}

file='sample dir/例子.txt'
printf 'only the selected input\nno final newline' >"$file"
cp "$file" "$home/before"
printf 'password=DUMMY_TEST_ONLY\n' >secrets.txt
printf 'no\n' >.env
printf 'a\0b' >binary
ln -s "$file" link
ln -s 'sample dir' alias
consult ask --dry-run --file "$file" >preview
consult ask --mode workspace --dry-run --file "./$file" >explicit
cmp preview explicit
[[ $(cat preview) == *workspace*临时*"$file"* && $(cat preview) != *"$PWD"* ]] || fail
consult review --workspace 'own project' --dry-run >preview
[[ $(cat preview) == *"$PWD/own project"*'保留'* ]] || fail
[[ -z $(ls -A 'own project') ]] || fail
clean

cat >"$home/.local/bin/agy" <<'MOCK'
#!/bin/bash
set -eu
PATH=/usr/bin:/bin
printf x >>"$HOME/calls"
printf '%s\n' "$@" >"$HOME/args"
printf '%s\n' "$PWD" >"$HOME/cwd"
IFS= read -r msg
printf '%s\n' "$msg" >"$HOME/request"
[[ $* == *'--sandbox --settings '* && $* != *'--dangerously-skip-permissions'* ]] || exit 1
case $SCENARIO in
    scratch|timeout|error)
        [[ $PWD == */tmp/codex-agy-work.* ]] || exit 2
        shopt -s nullglob dotglob
        items=(*)
        [[ ${#items[@]} == 1 && ${items[0]} == 'sample dir' ]] || exit 3
        cmp "$HOME/before" 'sample dir/例子.txt' >/dev/null || exit 4
        printf changed >'sample dir/例子.txt'
        printf output >new
        if [[ $SCENARIO == timeout ]]; then /bin/sleep 10; fi
        if [[ $SCENARIO == error ]]; then exit 5; fi ;;
    persist) printf result >new ;;
    safe) [[ $PWD == "$HOME/.codex/skills/agy/empty" ]] || exit 6 ;;
esac
echo '{"event":"init","init":{}}'
echo '{"event":"step_update","step_update":{"tool_name":"read_file","state":"DONE"}}'
echo '{"event":"result","result":{"status":"SUCCESS","response":"ok"}}'
MOCK
chmod +x "$home/.local/bin/agy"
: >"$home/calls"
reject ask --mode auto
reject ask --mode safe --mode workspace
reject review --mode safe --workspace 'own project'
reject review --mode safe --allow-domain docs.example.com
reject ask --mode safe --file "$file"
reject ask --mode research --allow-command 'make test'
reject ask --workspace 'own project' --file "$file"
reject ask --workspace 'own project' --workspace 'sample dir'
for dir in / /tmp "$home" "$skill" "$skill/empty" alias missing; do reject ask --workspace "$dir"; done
for bad in .env ../outside "$PWD/$file" 'sample dir/../secrets.txt' 'alias/例子.txt' link binary secrets.txt missing; do
    reject review --file "$bad"
done
reject ask --allow-command 'bash x; exec y'
reject ask --allow-command 'make .*'
reject ask --allow-command 'echo $(exit 1)'
reject ask --allow-domain '*.example.com'
reject ask --allow-domain 'example.com/dir'
reject ask --allow-mcp 'tools/*'
reject ask --allow-mcp 'tool/call)"'
reject edit --mode workspace
reject generate --allow-command 'make test'
reject visual --workspace 'own project'
reject audio --file "$file"
entry=$root/skills/grok/scripts/consult.sh
reject ask --mode workspace
reject review --workspace 'own project'
entry=$skill/scripts/consult.sh
[[ ! -s $home/calls ]] || fail
printf 'ok - previews, input restrictions and agy-only mode flags before launch\n'

scenario=scratch
consult review --file "$file" --allow-command 'bash tests/run.sh' --allow-command 'go test ./...' \
    --allow-domain docs.example.com --allow-mcp docs/lookup >out
args=$(cat "$home/args")
request=$(cat "$home/request")
[[ $args == *'"agentMode":"accept-edits"'*'"toolPermission":"request-review"'* &&
   $args == *'"command(regex:^bash tests/run[.]sh$)","command(regex:^go test [.]/[.][.][.]$)"'* &&
   $args == *'"read_url(docs.example.com)","mcp(docs/lookup)"'* &&
   $args == *'"deny":["unsandboxed(*)","execute_url(*)"]'* ]] || fail
[[ $args != *"$file"* && $request == *"$file"*'bash tests/run.sh'*'docs.example.com'*'docs/lookup'* &&
   $request != *'禁止使用工具'* && $request != *"$PWD"* ]] || fail
[[ ! -e $(cat "$home/cwd") && ! -e new ]] || fail
cmp "$file" "$home/before"
clean
printf 'ok - exact command rules, domain, MCP and disposable copies with untouched source\n'

scenario=persist
consult ask --workspace 'own project' >out
[[ $(cat "$home/cwd") -ef 'own project' && $(cat 'own project/new') == result ]] || fail
[[ $(cat "$home/args") == *'"command(*)","read_url(*)","mcp(*)"'* ]] || fail
scenario=normal
consult review --mode research --workspace 'own project' --allow-domain docs.example.com >out
args=$(cat "$home/args")
[[ $args == *'"agentMode":""'*'read_url(docs.example.com)'*'"write_file(*)"'*'"command(*)"'* &&
   $args != *'read_file(*)'* && $args != *'read_url(*)'* ]] || fail
[[ $(cat "$home/request") == *'只读研究'* ]] || fail
scenario=safe
consult ask --mode safe >out
[[ $(cat "$home/args") == *'"toolPermission":"strict"'*'read_file(*)'*'write_file(*)'*'command(*)'* ]] || fail
[[ $(cat "$home/request") == *禁止使用工具* ]] || fail
clean
printf 'ok - explicit writable directory, read-only research and legacy safe mode\n'

entry=$root/skills/agy/scripts/consult.sh
for scenario in error timeout; do
    : >"$home/calls"
    reject ask --file "$file" --timeout 2
    [[ ! -e $(cat "$home/cwd") && $(cat "$home/calls") == x ]] || fail
    cmp "$file" "$home/before"
    clean
done
[[ $(cat err) == *超时* ]] || fail
install_skill --uninstall
printf 'ok - checkout failure and timeout clear private workspaces without resending\n'
