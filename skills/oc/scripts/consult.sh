#!/bin/bash
# One independent OpenCode Go run. "oc" is the skill name, never the executable.
set -euo pipefail
readonly provider=oc service=OpenCode
readonly oc_default=opencode-go/deepseek-v4.1-flash-fast
readonly oc_media=opencode-go/gemini-4-argon

find_opencode() {
    local candidate
    for candidate in "$HOME/.opencode/bin/opencode" "$HOME/.local/bin/opencode" \
        "$(type -P opencode || :)" "$HOME/Applications/OpenCode.app/Contents/Resources/opencode-cli" \
        /Applications/OpenCode.app/Contents/Resources/opencode-cli; do
        if [[ $candidate == /* && -f $candidate && -x $candidate ]]; then
            cli=$candidate
            return 0
        fi
    done
    return 1
}

select_go_model() {
    local LC_ALL=C
    if [[ -z $model ]]; then
        if [[ -n $media_mode ]]; then model=$oc_media; else model=$oc_default; fi
    fi
    local id=${model#opencode-go/}
    [[ $id =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]*$ ]] || fail '仅支持 opencode-go/模型ID 或 Go 模型短 ID。'
    model=opencode-go/$id
}

# Stage only the validated bytes. The CLI infers MIME types from suffixes.
stage_attachments() {
    local PATH=/usr/bin:/bin:/usr/sbin:/sbin index ext file
    create_scratch
    for index in "${!payload[@]}"; do
        case ${mime[index]} in
            image/jpeg) ext=jpg ;;
            image/png) ext=png ;;
            audio/wav) ext=wav ;;
            audio/mpeg) ext=mp3 ;;
            audio/flac) ext=flac ;;
            audio/mp4) ext=m4a ;;
            video/*) ext=$suffix ;;
            *) fail '未识别的附件类型。' ;;
        esac
        printf -v file 'F%02d.%s' "$((index+1))" "$ext"
        printf '%s' "${payload[index]}" | base64 -d >"$work/$file"
        chmod 400 "$work/$file"
        args+=(--file "$file")
    done
    unset payload
}

prepare_request() {
    local permissions='"*":"deny"' config
    args=(run --standalone --archived --format json --agent build)
    if "$workspace_text"; then
        message=$prompt
        attachment_info="\"mode\":\"$task_mode\",\"workspaceMode\":\"$ws_mode\""
        if [[ $ws_mode != safe ]]; then
            local files='{"*":"allow","*.env":"deny","*.env.*":"deny","*.npmrc":"deny","*.pem":"deny","*.key":"deny","*id_rsa":"deny","*id_ed25519":"deny","*.git/*":"deny"}'
            permissions+=",\"read\":$files,\"list\":\"allow\",\"glob\":\"allow\",\"grep\":\"allow\""
            if [[ $ws_mode == workspace ]]; then
                permissions+=",\"write\":$files,\"edit\":$files"
                if [[ -n $ws_allow ]]; then
                    permissions+=",\"shell\":{\"*\":\"deny\"$ws_allow},\"bash\":{\"*\":\"deny\"$ws_allow}"
                fi
            fi
            permissions+=',"external_directory":"deny"'
        fi
    else
        message=$body
        stage_attachments
    fi
    # Pin auxiliary requests too. Start with a minimal environment, keeping
    # the user's CLI login but dropping inherited provider keys and flags.
    printf -v config '{"enabled_providers":["opencode-go"],"model":"%s","small_model":"%s","share":"disabled","instructions":[],"permission":{%s}}' \
        "$model" "$model" "$permissions"
    args=(-i HOME="$HOME" USER="${USER:-}" LOGNAME="${LOGNAME:-}" TMPDIR="${TMPDIR:-/tmp}"
          PATH=/usr/bin:/bin:/usr/sbin:/sbin LANG=en_US.UTF-8
          OPENCODE_DISABLE_AUTOUPDATE=1 OPENCODE_DISABLE_MODELS_FETCH=1
          OPENCODE_DISABLE_PROJECT_CONFIG=1 OPENCODE_DISABLE_CLAUDE_CODE=1
          OPENCODE_DISABLE_EXTERNAL_SKILLS=1 OPENCODE_CONFIG_CONTENT="$config"
          "$cli" "${args[@]}")
    cli=/usr/bin/env
}

capture_field() {
    case "$1:$2" in
        'root:"type"') event=$token ;;
        'root:"sessionID"') ev_session=$token ;;
        'root:"error"') is_error=true ;;
        'root:"part"') child=part ;;
        'part:"sessionID"') part_session=$token ;;
        'part:"type"') part_type=$token ;;
        'part:"text"') response=$token ;;
        'part:"reason"') status=$token ;;
        'part:"tool"') tool_name=$token ;;
        'part:"state"') child=state ;;
        'state:"status"') tool_state=$token ;;
        'state:"input"') child=input ;;
        'input:"command"') tool_args=$token ;;
    esac
}

authorized_tool() {
    [[ $workspace_text == true && $ws_mode != safe && $tool_state == '"completed"' ]] || return 1
    case $tool_name in
        '"read"'|'"list"'|'"glob"'|'"grep"') return 0 ;;
        '"edit"'|'"write"') [[ $ws_mode == workspace ]] ;;
        '"shell"'|'"bash"')
            [[ $ws_mode == workspace && $tool_args == '"'* && $ws_allow == *",$tool_args:\"allow\""* ]] ;;
        *) return 1 ;;
    esac
}

# A tool step may have its own text. Publish only the final, tool-free step.
accept_event() {
    if [[ $event == '"error"' || -n $is_error ]]; then
        printf 'OpenCode 返回错误。请检查 Go 登录、%s 的可用性和套餐额度。\n' "$model" >&2
        return 1
    fi
    [[ $ev_session == '"'* && ! $ev_session =~ $blank &&
       $part_session == "$ev_session" && ( -z $session || $session == "$ev_session" ) ]] || return 1
    session=$ev_session
    case "$event:$part_type" in
        '"step_start":"step-start"')
            [[ $phase == start ]] || return 1
            phase=text fragments= ;;
        '"text":"text"')
            [[ $phase != start && $response == '"'* ]] || return 1
            fragments+=${response:1:${#response}-2}
            (( ${#fragments} <= 131072 )) || return 1 ;;
        '"tool_use":"tool"')
            [[ $phase != start ]] && authorized_tool || return 1
            phase=tool ;;
        '"step_finish":"step-finish"')
            if [[ $phase == tool && $status == '"tool-calls"' ]]; then
                phase=start
                return 0
            fi
            [[ $phase == text && $status == '"stop"' && ! \"$fragments\" =~ $blank ]] || return 1
            printf -v result '{"provider":"oc","model":"%s",%s,"stopReason":"stop","answer":"%s"}' \
                "$model" "$attachment_info" "$fragments" ;;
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
