set -g tide_git_bg_color 268bd2
set -g tide_git_bg_color_unstable C4A000
set -g tide_git_bg_color_urgent CC0000
set -g tide_git_branch_color 000000
set -g tide_git_color_branch 000000
set -g tide_git_color_conflicted 000000
set -g tide_git_color_dirty 000000
set -g tide_git_color_operation 000000
set -g tide_git_color_staged 000000
set -g tide_git_color_stash 000000
set -g tide_git_color_untracked 000000
set -g tide_git_color_upstream 000000
set -g tide_git_conflicted_color 000000
set -g tide_git_dirty_color 000000
set -g tide_git_icon 
set -g tide_git_operation_color 000000
set -g tide_git_staged_color 000000
set -g tide_git_stash_color 000000
set -g tide_git_untracked_color 000000
set -g tide_git_upstream_color 000000
set -g tide_pwd_bg_color 444444
set -g tide_context_always_display true
function _tide_item_context
    if set -q SSH_TTY
        set -fx tide_context_color $tide_context_color_ssh
    else if test "$EUID" = 0
        set -fx tide_context_color $tide_context_color_root
    else if test "$tide_context_always_display" = true
        set -fx tide_context_color $tide_context_color_default
    else
        return
    end

    string match -qr "^@(?<h>(\.?[^\.]*){0,$tide_context_hostname_parts})" @$hostname
    _tide_print_item context $h
end
# ----------------------------------------------
set -g tide_dotnet_bg_color dfd8f7
set -g tide_dotnet_color 505050
# set -g tide_dotnet_bg_color 600186
# set -g tide_dotnet_color 000000
set -g tide_dotnet_icon \ue70c
# set -g tide_left_prompt_frame_enabled true
# set -g tide_left_prompt_frame_enabled false
# set -g tide_left_prompt_items git newline character
# set -g tide_left_prompt_prefix \ue0b6
# set -g tide_left_prompt_separator_diff_color \ue0bc
# set -g tide_left_prompt_separator_same_color \ue0b1
# set -g tide_left_prompt_suffix \ue0b0
# set -g tide_node_bg_color 68A063
# set -g tide_node_color 303030
# set -g tide_os_bg_color CED7CF
# set -g tide_os_color 080808
# set -g tide_php_bg_color 75507B
# set -g tide_php_color 000000
# set -g tide_prompt_add_newline_before true
# set -g tide_prompt_min_cols 26
# set -g tide_prompt_pad_items true

# set -g tide_pwd_color_anchors E4E4E4
# set -g tide_pwd_color_dirs a4a4a4
# set -g tide_pwd_color_truncated_dirs BCBCBC
# set -g tide_right_prompt_items status cmd_duration context jobs dotnet node vi_mode time
# set -g tide_right_prompt_items status cmd_duration context jobs node vi_mode time
# set -g tide_right_prompt_prefix \ue0b2
# set -g tide_right_prompt_separator_diff_color \ue0ba
# set -g tide_right_prompt_separator_same_color \ue0b3
# set -g tide_right_prompt_suffix \ue0b4
# set -g tide_rustc_bg_color FF8700
# set -g tide_rustc_color 2E3436
# set -g tide_status_bg_color 2E3436
# set -g tide_status_bg_color_failure CC0000
# set -g tide_status_color 4E9A06
# set -g tide_status_color_failure FFFF00
# set -g tide_time_bg_color D3D7CF
# set -g tide_time_color 000000
# set -g tide_vi_mode_bg_color_default 008000
# set -g tide_vi_mode_bg_color_insert 444444
# set -g tide_vi_mode_bg_color_replace 808000
# set -g tide_vi_mode_bg_color_visual 000080
# set -g tide_vi_mode_color_default 000000
# set -g tide_vi_mode_color_replace 000000
# set -g tide_vi_mode_color_visual 000000
# set -g tide_vi_mode_icon_default DEFAULT
# set -g tide_vi_mode_icon_replace REPLACE
# set -g tide_vi_mode_icon_visual VISUAL
# set -g tide_virtual_env_bg_color 444444

# set -g tide_character_bg_color normal
# set -g tide_character_color $_tide_color_green
# set -g tide_character_color_failure FF0000
# set -g tide_character_icon '❯'
# set -g tide_character_vi_icon_default '❮'
# set -g tide_character_vi_icon_replace '▶'
# set -g tide_character_vi_icon_visual V
# set -g tide_chruby_bg_color CC342D
# set -g tide_chruby_color white
# set -g tide_cmd_duration_bg_color C4A000
# set -g tide_cmd_duration_color 000000
# set -g tide_context_bg_color 444444