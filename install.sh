#!/bin/bash
# Offline install of one skill. Never merge into an existing directory.
set -euo pipefail
unset CDPATH
# Make the installer usable from a GUI host with a minimal search path.
PATH=${PATH:+$PATH:}/usr/bin:/bin
umask 077
root=$(cd -P -- "$(dirname -- "$0")" && pwd)
fail() { printf '%s\n' "$*" >&2; exit 1; }
usage='用法：bash install.sh [agy|grok|oc] [--uninstall]'
name=
uninstall=false
for arg in "$@"; do
    case $arg in
        agy|grok|oc) [[ -z $name ]] || fail "$usage"; name=$arg ;;
        --uninstall) "$uninstall" && fail "$usage"; uninstall=true ;;
        --help|-h) printf '%s\n' "$usage"; exit 0 ;;
        *) fail "$usage" ;;
    esac
done
name=${name:-agy}
source_dir=$root/skills/$name
skills=${CODEX_HOME:-$HOME/.codex}/skills
[[ $skills == /* ]] || skills=$PWD/$skills
target=$skills/$name
files=(SKILL.md agents/openai.yaml scripts/consult.sh scripts/consult-common.sh scripts/vision.sh LICENSE)
sources=("$source_dir/SKILL.md" "$source_dir/agents/openai.yaml" "$source_dir/scripts/consult.sh"
         "$root/scripts/consult-common.sh" "$root/scripts/vision.sh" "$root/LICENSE")
if [[ $name != oc ]]; then
    files+=(scripts/generate.sh scripts/edit.sh scripts/vision.mjs)
    sources+=("$root/scripts/generate.sh" "$root/scripts/edit.sh" "$root/scripts/vision.mjs")
fi
if [[ $name != grok ]]; then
    files+=(scripts/media.sh scripts/workspace.sh)
    sources+=("$root/scripts/media.sh" "$root/scripts/workspace.sh")
fi
dirs=(agents scripts empty empty-2)
claims=(.empty.claim .empty-2.claim)

matches() {
    [[ -d $target && ! -L $target && ! $target -ef $source_dir ]] || return 1
    local dir i file
    for dir in "${dirs[@]}"; do
        [[ -d $target/$dir && ! -L $target/$dir && -r $target/$dir && -x $target/$dir ]] || return 1
    done
    for file in "${claims[@]}"; do
        [[ -f $target/$file && ! -L $target/$file && ! -s $target/$file ]] || return 1
    done
    # Include hidden files, even if GLOBIGNORE was set by the caller.
    unset GLOBIGNORE
    shopt -s nullglob dotglob
    local entries=("$target"/* "$target"/agents/* "$target"/scripts/* "$target"/empty/* "$target"/empty-2/*)
    (( ${#entries[@]} == ${#files[@]} + ${#dirs[@]} + ${#claims[@]} )) || return 1
    for i in "${!files[@]}"; do
        file=$target/${files[i]}
        [[ -f $file && ! -L $file ]] && cmp -s "$file" "${sources[i]}" || return 1
    done
}

# Detach first. Interruptions or failed cleanup must not leave a partial
# skill at the discovery path. Never recursively remove unrecognized data.
uninstall_skill() {
    local dir file target=$target
    for dir in "$target" "$target/agents" "$target/scripts"; do
        [[ -w $dir && -x $dir ]] || fail "目录不可写，保留原安装：$dir"
    done
    retired=$(mktemp -d "$skills/.uninstall-$name.XXXXXXXX")
    mv -- "$target" "$retired/$name"
    target=$retired/$name
    matches || fail '移出后内容已变化，停止清理。'
    for file in "${files[@]}" "${claims[@]}"; do rm -f -- "$target/$file"; done
    for dir in "${dirs[@]}"; do rmdir -- "$target/$dir"; done
    rmdir -- "$target" "$retired"
    retired=
}

if "$uninstall" && [[ ! -d $skills ]]; then
    printf '未安装 %s：%s\n' "$name" "$target"
    exit 0
fi

# Serialize inspection, publication and removal. Only clean up our own paths.
mkdir -p -- "$skills"
lock=$skills/.install-$name.lock
creating=false
retired=
cleanup() {
    if [[ -n $retired && -d $retired ]]; then
        printf '卸载清理未完成，请核对残留目录：%s\n' "$retired" >&2
    fi
    if "$creating" && [[ -d $target && ! -L $target && ! -e $target/SKILL.md ]]; then
        rm -f -- "$target/.SKILL.tmp" "$target/LICENSE"
        if [[ ! -L $target/agents ]]; then rm -f -- "$target/agents/openai.yaml"; fi
        if [[ ! -L $target/scripts ]]; then
            for file in "${files[@]}"; do
                if [[ $file == scripts/* ]]; then rm -f -- "$target/$file"; fi
            done
        fi
        rm -f -- "$target/.empty.claim" "$target/.empty-2.claim"
        rmdir -- "$target/agents" "$target/scripts" "$target/empty" "$target/empty-2" "$target" 2>/dev/null || :
    fi
    rmdir -- "$lock"
}
mkdir -- "$lock" 2>/dev/null || fail "无法取得安装锁，请检查是否有其他安装或卸载任务：$lock"
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

if [[ -e $target || -L $target ]]; then
    matches || fail "已保留使用中、版本不同或内容有变化的目录，请在调用结束后核对：$target"
    if "$uninstall"; then
        uninstall_skill
        printf '已卸载 %s：%s\n' "$name" "$target"
    else
        printf '已安装相同版本：%s\n' "$target"
    fi
    exit 0
fi
if "$uninstall"; then
    printf '未安装 %s：%s\n' "$name" "$target"
    exit 0
fi

# Reserve the destination, then publish the discovery entry point last.
mkdir -- "$target" || fail "目标已被占用，安装中止：$target"
creating=true
for dir in "${dirs[@]}"; do mkdir -- "$target/$dir"; done
for file in "${claims[@]}"; do : >"$target/$file"; done
for ((i=1; i<${#files[@]}; i++)); do
    cp -- "${sources[i]}" "$target/${files[i]}"
done
cp -- "${sources[0]}" "$target/.SKILL.tmp"
mv -- "$target/.SKILL.tmp" "$target/SKILL.md"
creating=false
printf '已安装 %s：%s\n在 Codex 中输入 $%s 即可使用。\n' "$name" "$target" "$name"
printf '在技能目录中运行 bash scripts/consult.sh doctor 可离线检查环境。\n'
