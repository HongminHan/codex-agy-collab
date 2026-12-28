#!/bin/bash
# Offline install of one skill. Never merge into an existing directory.
set -euo pipefail
unset CDPATH
umask 077
root=$(cd -P -- "$(dirname -- "$0")" && pwd)
fail() { printf '%s\n' "$*" >&2; exit 1; }
usage='用法：bash install.sh [agy|grok] [--uninstall]'
name=
uninstall=false
for arg in "$@"; do
    case $arg in
        agy|grok) [[ -z $name ]] || fail "$usage"; name=$arg ;;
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
files=(SKILL.md agents/openai.yaml scripts/consult.sh scripts/consult-common.sh scripts/vision.mjs LICENSE)
sources=("$source_dir/SKILL.md" "$source_dir/agents/openai.yaml" "$source_dir/scripts/consult.sh"
         "$root/scripts/consult-common.sh" "$root/scripts/vision.mjs" "$root/LICENSE")

matches() {
    [[ -d $target && ! -L $target && ! $target -ef $source_dir ]] || return 1
    local dir i file
    for dir in agents scripts empty; do
        [[ -d $target/$dir && ! -L $target/$dir ]] || return 1
    done
    # Include hidden files, even if GLOBIGNORE was set by the caller.
    unset GLOBIGNORE
    shopt -s nullglob dotglob
    local entries=("$target"/* "$target"/agents/* "$target"/scripts/* "$target"/empty/*)
    (( ${#entries[@]} == ${#files[@]} + 3 )) || return 1
    for i in "${!files[@]}"; do
        file=$target/${files[i]}
        [[ -f $file && ! -L $file ]] && cmp -s "$file" "${sources[i]}" || return 1
    done
}

if "$uninstall" && [[ ! -d $skills ]]; then
    printf '未安装 %s：%s\n' "$name" "$target"
    exit 0
fi

# Serialize inspection, publication and removal. Only clean up our own paths.
mkdir -p -- "$skills"
lock=$skills/.install-$name.lock
creating=false
cleanup() {
    if "$creating" && [[ -d $target && ! -L $target && ! -e $target/SKILL.md ]]; then
        rm -f -- "$target/.SKILL.tmp" "$target/LICENSE"
        if [[ ! -L $target/agents ]]; then rm -f -- "$target/agents/openai.yaml"; fi
        if [[ ! -L $target/scripts ]]; then
            rm -f -- "$target/scripts/consult.sh" "$target/scripts/consult-common.sh" "$target/scripts/vision.mjs"
        fi
        rmdir -- "$target/agents" "$target/scripts" "$target/empty" "$target" 2>/dev/null || :
    fi
    rmdir -- "$lock"
}
mkdir -- "$lock" 2>/dev/null || fail "无法取得安装锁，请检查是否有其他安装或卸载任务：$lock"
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

if [[ -e $target || -L $target ]]; then
    matches || fail "已保留不同版本、源码或含额外文件的目录，请先核对并移出备份：$target"
    if "$uninstall"; then
        for file in "${files[@]}"; do rm -- "$target/$file"; done
        rmdir -- "$target/agents" "$target/scripts" "$target/empty" "$target"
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
mkdir -- "$target/agents" "$target/scripts" "$target/empty"
for ((i=1; i<${#files[@]}; i++)); do
    cp -- "${sources[i]}" "$target/${files[i]}"
done
cp -- "${sources[0]}" "$target/.SKILL.tmp"
mv -- "$target/.SKILL.tmp" "$target/SKILL.md"
creating=false
printf '已安装 %s：%s\n在 Codex 中输入 $%s 即可使用。\n' "$name" "$target" "$name"
