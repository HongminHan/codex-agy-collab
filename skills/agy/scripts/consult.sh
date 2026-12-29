#!/bin/bash
# Send one JSON message to Antigravity and keep its final event.
set -euo pipefail
readonly provider=agy service=Antigravity
readonly agy_settings='{"agentMode":"","toolPermission":"strict","permissions":{"deny":["read_file(*)","write_file(*)","command(*)","unsandboxed(*)","read_url(*)","execute_url(*)","mcp(*)"]}}'

prepare_request() {
    local quoted settings=$agy_settings
    if "$workspace_text"; then settings=$agy_text_settings; fi
    quote_string "$prompt"
    printf -v message '{"event":"user","message":{"content":%s}}' "$quoted"
    args=(--no-server --disable-slash-commands --sandbox --settings "$settings"
          --input-format stream-json --output-format stream-json --print-timeout "${timeout}s")
}

capture_field() {
    case "$1:$2" in
        'root:"event"') event=$token ;;
        'root:"result"') child=result ;;
        'result:"status"') status=$token ;;
        'result:"response"') response=$token ;;
    esac
}

accept_event() {
    case $event in
        '"init"'|'"step_update"') return 0 ;;
        '"result"')
            [[ $status == '"SUCCESS"' && $response == '"'* && ! $response =~ $blank ]] || return 1
            result=$line ;;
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
