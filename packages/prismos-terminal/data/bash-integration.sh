# Prism OS Terminal starts bash with this file in place of ~/.bashrc. Bash
# still reads /etc/bash.bashrc first, and ~/.bashrc is read from here, so
# the shell is set up as it always is. On top of that it marks where each
# prompt ends and each command starts, so Terminal knows when the line
# being typed can be edited, and binds the key Terminal sends to delete a
# selected part of that line.

if [ -f ~/.bashrc ]; then
    . ~/.bashrc
fi

if [[ $- == *i* && -n ${PRISMOS_TERMINAL_EDIT_FILE-} ]]; then
    # Prints how many columns a piece of the line takes on screen. Plain
    # ASCII is one column a character; anything else asks wc, which knows
    # the wide characters (CJK, emoji) that take two.
    __prismos_terminal_width() {
        if [[ $1 == *[![:ascii:]]* ]]; then
            __prismos_terminal_columns=$(printf '%s' "$1" | wc -L)
        else
            __prismos_terminal_columns=${#1}
        fi
    }

    # Terminal writes three lines to the edit file before sending the key:
    # what was pressed (delete, backspace or type), how many screen cells
    # the selection starts after the cursor (negative when before it), and
    # the selected text. The text is only taken out when it is really in
    # the line at that place, so a selection in the prompt or in earlier
    # output never changes anything.
    __prismos_terminal_edit() {
        local file=$PRISMOS_TERMINAL_EDIT_FILE kind= cells= text=
        [[ -s $file ]] || return 0
        {
            IFS= read -r kind
            IFS= read -r cells
            IFS= read -r -d '' text
        } < "$file" || :
        : > "$file"
        [[ $cells =~ ^-?[0-9]+$ ]] || return 0

        local line=$READLINE_LINE point=$READLINE_POINT
        local from=0 rest= found=-1 at=0 want=
        # A selection dragged past the end of the line takes in blank cells
        # the line does not have.
        local trimmed=${text%"${text##*[! ]}"}
        for want in "$text" "$trimmed"; do
            [[ -n $want ]] || continue
            from=0
            while :; do
                rest=${line:from}
                [[ $rest == *"$want"* ]] || break
                at=${rest%%"$want"*}
                at=$((from + ${#at}))
                from=$((at + 1))
                # Blanks were only left off for a selection that runs on
                # past the end of the line.
                [[ $want == "$text" ]] || ((at + ${#want} == ${#line})) || continue
                if ((at >= point)); then
                    __prismos_terminal_width "${line:point:at-point}"
                    ((__prismos_terminal_columns == cells)) && found=$at
                else
                    __prismos_terminal_width "${line:at:point-at}"
                    ((__prismos_terminal_columns == -cells)) && found=$at
                fi
                ((found >= 0)) && break
            done
            ((found >= 0)) && break
        done

        if ((found >= 0)); then
            READLINE_LINE=${line:0:found}${line:found+${#want}}
            READLINE_POINT=$found
            return 0
        fi
        # Not in the line being typed: the key does what it always does.
        case $kind in
        delete)
            ((point < ${#line})) && READLINE_LINE=${line:0:point}${line:point+1}
            ;;
        backspace)
            if ((point > 0)); then
                READLINE_LINE=${line:0:point-1}${line:point}
                READLINE_POINT=$((point - 1))
            fi
            ;;
        esac
        return 0
    }

    __prismos_terminal_prompt() {
        local end='\[\e]133;B;prismos\a\]' start='\e]133;C\a'
        [[ ${PS1-} == *"$end" ]] || PS1=${PS1-}$end
        [[ ${PS0-} == "$start"* ]] || PS0=$start${PS0-}
    }

    if [[ $(declare -p PROMPT_COMMAND 2>/dev/null) == "declare -a"* ]]; then
        PROMPT_COMMAND+=(__prismos_terminal_prompt)
    else
        PROMPT_COMMAND=${PROMPT_COMMAND:+$PROMPT_COMMAND$'\n'}__prismos_terminal_prompt
    fi

    for __prismos_terminal_map in emacs vi-insert vi-command; do
        bind -m "$__prismos_terminal_map" -x '"\e[59999~": __prismos_terminal_edit' 2>/dev/null
    done
    unset __prismos_terminal_map
fi
