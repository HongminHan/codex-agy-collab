#!/bin/bash
# Offline install of one skill. Never merge into an existing directory.
set -euo pipefail
unset CDPATH
root=$(cd -P -- "$(dirname -- "$0")" && pwd)
source_dir=$root/skills/agy
skills=${CODEX_HOME:-$HOME/.codex}/skills
target=$skills/agy
files=(SKILL.md agents/openai.yaml scripts/consult.sh LICENSE)
sources=("$source_dir/SKILL.md" "$source_dir/agents/openai.yaml" "$source_dir/scripts/consult.sh" "$root/LICENSE")

fail() { printf '%s\n' "$*" >&2; exit 1; }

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
    [[ ${#entries[@]} == 7 ]] || return 1
    for i in "${!files[@]}"; do
        file=$target/${files[i]}
        [[ -f $file && ! -L $file ]] && cmp -s "$file" "${sources[i]}" || return 1
    done
}

usage='用法：bash install.sh [--uninstall]'
[[ $# -le 1 ]] || fail "$usage"
case ${1-} in
    '') uninstall=false ;;
    --uninstall) uninstall=true ;;
    --help|-h) printf '%s\n' "$usage"; exit 0 ;;
    *) fail "$usage" ;;
esac

if [[ -e $target || -L $target ]]; then
    matches || fail "已保留不同版本、源码或含额外文件的目录，请先核对并移出备份：$target"
    if "$uninstall"; then
        for name in "${files[@]}"; do rm -- "$target/$name"; done
        rmdir -- "$target/agents" "$target/scripts" "$target/empty" "$target"
        printf '已卸载 agy：%s\n' "$target"
    else
        printf '已安装相同版本：%s\n' "$target"
    fi
    exit 0
fi
if "$uninstall"; then
    printf '未安装 agy：%s\n' "$target"
    exit 0
fi

mkdir -p -- "$skills"
stage=$(mktemp -d "$skills/.install-agy.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
mkdir "$stage/agents" "$stage/scripts" "$stage/empty"
for i in "${!files[@]}"; do
    cp "${sources[i]}" "$stage/${files[i]}"
done
mv "$stage" "$target"
trap - EXIT
printf '已安装 agy：%s\n在 Codex 中输入 $agy 即可使用。\n' "$target"
