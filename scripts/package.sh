#!/bin/bash
# Package the working tree, including fixes not yet committed. Only maintainers
# need zip. Never include installed state, credentials or generated artifacts.
set -euo pipefail
unset CDPATH ZIPOPT
root=$(cd -P -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
name=codex-agy-collab
mkdir -p dist
stage=$(mktemp -d "$root/dist/.package.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
files=(.gitignore LICENSE README.md install.sh
       scripts/{consult-common.sh,workspace.sh,media.sh,generate.sh,edit.sh,vision.sh,vision.mjs,package.sh}
       skills/{agy,grok,oc}/{SKILL.md,agents/openai.yaml,scripts/consult.sh}
       tests/{run.sh,oc.sh,workspace.sh,generate.sh,edit.sh,media.sh,recipient.sh,images.b64,vision.test.mjs})
for file in "${files[@]}"; do
    [[ -f $file && ! -L $file ]] || { printf '缺少发布文件或文件是符号链接 %s\n' "$file" >&2; exit 1; }
    mkdir -p "$stage/$name/$(dirname -- "$file")"
    cp "$file" "$stage/$name/$file"
done
(
    cd "$stage"
    zip -Xqr "$name.zip" "$name"
    unzip -qt "$name.zip"
)
mv -f "$stage/$name.zip" "dist/$name.zip"
printf '已生成 %s/dist/%s.zip\n' "$root" "$name"
