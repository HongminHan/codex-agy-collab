#!/bin/bash
# Grok Build accepts raw UTF-8 on stdin with -p and no prompt argument.
set -euo pipefail
readonly provider=grok service='Grok Build'

prepare_request() {
    message=$prompt
    if "$generate"; then
        grok_tool=image_gen
        if "$edit"; then grok_tool=image_edit; fi
        # One new session. The second turn lets the model report the tool result.
        args=(--verbatim --output-format stream-json --max-turns 3
              --no-memory --no-subagents --disable-web-search --tools "$grok_tool"
              --permission-mode dontAsk --allow "$grok_tool" --sandbox enabled -p)
        return 0
    fi
    args=(--verbatim --output-format stream-json --max-turns 1
          --no-memory --no-subagents --disable-web-search --tools ''
          --permission-mode dontAsk --deny Bash --deny Edit --deny Read --deny Grep
          --deny MCPTool --deny WebFetch --deny WebSearch --sandbox enabled
          --system-prompt-override "$intro" -p)
}

capture_field() {
    case "$1:$2" in
        'root:"type"') event=$token ;;
        'root:"subtype"') status=$token ;;
        'root:"is_error"') is_error=$token ;;
        'root:"result"') response=$token ;;
    esac
}

accept_event() {
    case $event in
        '"system"') [[ $status == '"init"' ]] ;;
        '"user"'|'"thinking"'|'"assistant"') return 0 ;;
        '"result"')
            [[ $status == '"success"' && $is_error == false &&
               $response == '"'* && ! $response =~ $blank ]] || return 1
            # Return only the verified answer, omitting intermediate events
            # and local session details. The value is already JSON-quoted.
            printf -v result '{"type":"result","subtype":"success","is_error":false,"result":%s}' "$response" ;;
        *) return 1 ;;
    esac
}

# The installer copies the runtime alongside this script. A checkout shares it.
script_dir=${BASH_SOURCE[0]%/*}
[[ $script_dir != "$0" ]] || script_dir=.
if [[ -f $script_dir/consult-common.sh ]]; then
    source "$script_dir/consult-common.sh"
elif [[ ! -e $script_dir/../LICENSE && -f $script_dir/../../../install.sh ]]; then
    source "$script_dir/../../../scripts/consult-common.sh"
else
    printf '缺少调用脚本，请重新安装 %s。\n' "$provider" >&2
    exit 1
fi
