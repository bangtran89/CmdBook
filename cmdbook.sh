# cmdbook - save the commands you tag with '#', pick them back with a hotkey.
#
#   SAVE   End a command with a '#' comment, then press Enter:
#              docker system prune -a --volumes   # cleanup
#          Start the line with '#' as well to save it WITHOUT running it:
#              #rm -rf build/   # clean build
#
#   OPEN   Alt+K        type to filter, Up/Down to choose, Enter to insert
#   CLOSE  Esc or Alt+K again
#
#   All commands live in one plain text file (default ~/.cmdbook/commands.txt),
#   one command per line. Copy that file to any computer that has cmdbook.
#
#   Load it from ~/.bashrc:   source ~/.cmdbook/cmdbook.sh
#   Then type:  cmdbook help

# Interactive bash only.
[ -n "$BASH_VERSION" ] || return 0 2>/dev/null
case $- in *i*) ;; *) return 0 ;; esac
if (( BASH_VERSINFO[0] < 4 )); then
    echo "cmdbook: needs bash 4 or newer" >&2
    return 0
fi

# ---- Settings (set these in ~/.bashrc BEFORE the 'source' line to change them)
: "${CMDBOOK_FILE:=$HOME/.cmdbook/commands.txt}"   # where commands are saved
: "${CMDBOOK_KEY:=\ek}"                            # hotkey: \ek = Alt+K
: "${CMDBOOK_SAVE:=on}"                            # on/off: save tagged commands

# ---- Saving -----------------------------------------------------------------

# Print the line to save if it ends with a '#' tag; return 1 otherwise.
#   "ls -la # list"      ->  "ls -la   # list"
#   "ls -la #"           ->  "ls -la"
#   "#ls -la # list"     ->  "ls -la   # list"   (saved without running)
__cmdbook_extract() {
    local line=$1 re cmd tag
    [[ $line == *$'\n'* ]] && return 1                       # skip multi-line
    line="${line#"${line%%[![:space:]]*}"}"                  # trim left
    line="${line%"${line##*[![:space:]]}"}"                  # trim right
    if [[ $line == \#* ]]; then                              # "#cmd # tag" form
        line=${line#\#}
        line="${line#"${line%%[![:space:]]*}"}"
    fi
    re='^(.*[^[:space:]])[[:space:]]+#[[:space:]]*([^#]*)$'
    [[ $line =~ $re ]] || return 1
    cmd=${BASH_REMATCH[1]}
    tag=${BASH_REMATCH[2]}
    tag="${tag%"${tag##*[![:space:]]}"}"
    [[ $cmd == \#* ]] && return 1                            # just a comment
    if [[ -n $tag ]]; then
        printf '%s   # %s\n' "$cmd" "$tag"
    else
        printf '%s\n' "$cmd"
    fi
}

# Append one line to the file unless it is already there.
__cmdbook_add() {
    local line=$1
    [[ -n $line ]] || return 1
    if [[ ! -f $CMDBOOK_FILE ]]; then
        mkdir -p -- "$(dirname -- "$CMDBOOK_FILE")" && : > "$CMDBOOK_FILE" || return 1
    fi
    grep -qxF -- "$line" "$CMDBOOK_FILE" && return 2           # already saved
    # Make sure the file ends with a newline before appending.
    if [[ -s $CMDBOOK_FILE && -n $(tail -c1 -- "$CMDBOOK_FILE") ]]; then
        printf '\n' >> "$CMDBOOK_FILE"
    fi
    printf '%s\n' "$line" >> "$CMDBOOK_FILE"
}

# Runs before every prompt: looks at the command you just ran.
__cmdbook_hook() {
    local st=$? h line
    if [[ $CMDBOOK_SAVE == on ]]; then
        h=$(HISTTIMEFORMAT= builtin history 1)
        if [[ $h =~ ^[[:space:]]*([0-9]+)[*]?[[:space:]]+(.*)$ ]]; then
            if [[ ${BASH_REMATCH[1]} != "$__cmdbook_lastnum" ]]; then
                __cmdbook_lastnum=${BASH_REMATCH[1]}
                if line=$(__cmdbook_extract "${BASH_REMATCH[2]}"); then
                    __cmdbook_add "$line" && printf 'cmdbook: saved\n' >&2
                fi
            fi
        fi
    fi
    return $st
}

# ---- Picker -----------------------------------------------------------------

# Read the file into the caller's 'all' array.
__cmdbook_load() {
    all=()
    [[ -f $CMDBOOK_FILE ]] || return 0
    local l
    while IFS= read -r l || [[ -n $l ]]; do
        l=${l%$'\r'}
        [[ -n ${l//[[:space:]]/} ]] && all+=("$l")
    done < "$CMDBOOK_FILE"
}

# Fill the caller's 'items' from 'all': newest first, every word of the
# query must appear (any order, any case).
__cmdbook_filter() {
    items=()
    local -a words
    local i l low w ok
    read -ra words <<< "${query,,}"
    for (( i = ${#all[@]} - 1; i >= 0; i-- )); do
        l=${all[i]}
        low=${l,,}
        ok=1
        for w in "${words[@]}"; do
            [[ $low == *"$w"* ]] || { ok=0; break; }
        done
        (( ok )) && items+=("$l")
    done
    (( sel >= ${#items[@]} )) && sel=$(( ${#items[@]} - 1 ))
    (( sel < 0 )) && sel=0
}

# Remove the first line equal to $1 from the file.
__cmdbook_delete() {
    local target=$1 l gone=0 tmp
    tmp=$(mktemp) || return 1
    while IFS= read -r l || [[ -n $l ]]; do
        if (( ! gone )) && [[ ${l%$'\r'} == "$target" ]]; then
            gone=1
            continue
        fi
        printf '%s\n' "$l"
    done < "$CMDBOOK_FILE" > "$tmp" && cat "$tmp" > "$CMDBOOK_FILE"
    rm -f -- "$tmp"
}

# Draw the screen (uses the caller's variables).
__cmdbook_draw() {
    local rows=24 cols=80 h n=${#items[@]} i line out size
    size=$(stty size 2>/dev/null < /dev/tty) && read -r rows cols <<< "$size"
    h=$(( rows - 2 )); (( h < 1 )) && h=1
    (( sel < top )) && top=$sel
    (( sel >= top + h )) && top=$(( sel - h + 1 ))
    (( top < 0 )) && top=0

    out=$'\e[H'
    out+="> $query"$'\e[K\n'
    if [[ -n $msg ]]; then
        out+=$'\e[33m'"  $msg"$'\e[0m\e[K\n'
    else
        out+=$'\e[2m'"  $n/${#all[@]}   Enter insert | Esc close | Ctrl+D delete | Up/Down move"$'\e[0m\e[K\n'
    fi
    if (( ${#all[@]} == 0 )); then
        out+="  No saved commands yet. End a command with  # label  to save it."$'\e[K\n'
    elif (( n == 0 )); then
        out+="  (no match)"$'\e[K\n'
    fi
    for (( i = top; i < n && i < top + h; i++ )); do
        line=${items[i]}
        line=${line:0:cols-3}
        if (( i == sel )); then
            out+=$'\e[7m'"> $line"$'\e[0m'
        elif [[ $line =~ ^(.*[^[:space:]][[:space:]]+)(#[^#]*)$ ]]; then
            out+="  ${BASH_REMATCH[1]}"$'\e[36m'"${BASH_REMATCH[2]}"$'\e[0m'
        else
            out+="  $line"
        fi
        (( i < top + h - 1 && i < n - 1 )) && out+=$'\e[K\n'
    done
    out+=$'\e[K\e[J'                                  # clear the rest
    out+=$'\e[1;'"$(( ${#query} + 3 ))H"              # cursor after query
    printf '%s' "$out"
}

# Read one key; arrow keys come back as UP / DOWN / PGUP / PGDN.
__cmdbook_key() {
    local k k2 k3 k4
    IFS= read -rsn1 -d '' k < /dev/tty || { key=QUIT; return; }
    if [[ $k == $'\e' ]]; then
        IFS= read -rsn1 -d '' -t 0.05 k2 < /dev/tty
        if [[ $k2 == '[' || $k2 == O ]]; then
            IFS= read -rsn1 -d '' -t 0.05 k3 < /dev/tty
            case $k3 in
                A) key=UP ;;
                B) key=DOWN ;;
                5) IFS= read -rsn1 -d '' -t 0.05 k4 < /dev/tty; key=PGUP ;;
                6) IFS= read -rsn1 -d '' -t 0.05 k4 < /dev/tty; key=PGDN ;;
                *) key=IGNORE ;;
            esac
        else
            key=QUIT                                   # Esc, or Alt+key
        fi
    else
        key=$k
    fi
}

__cmdbook_pick() {
    local -a all=() items=()
    local query="" sel=0 top=0 msg="" confirm=0 key="" result="" old rows=24 page
    old=$(stty -g < /dev/tty)
    stty -echo -icanon -isig < /dev/tty
    printf '\e[?1049h' > /dev/tty                      # alternate screen
    __cmdbook_load
    __cmdbook_filter
    while :; do
        __cmdbook_draw > /dev/tty
        __cmdbook_key
        if (( confirm )); then
            confirm=0
            msg=""
            if [[ $key == [yY] ]]; then
                __cmdbook_delete "${items[sel]}"
                __cmdbook_load
                __cmdbook_filter
                msg="Deleted."
            fi
            continue
        fi
        msg=""
        page=$(stty size 2>/dev/null < /dev/tty | cut -d' ' -f1)
        page=$(( ${page:-24} - 3 ))
        (( page < 1 )) && page=1
        case $key in
            QUIT|$'\x03'|$'\x07') break ;;                        # Esc Ctrl+C Ctrl+G
            $'\n'|$'\r')
                (( ${#items[@]} )) && result=${items[sel]}
                break ;;
            UP|$'\x10')   (( sel > 0 )) && sel=$(( sel - 1 )) ;;   # Up / Ctrl+P
            DOWN|$'\x0e') (( sel < ${#items[@]} - 1 )) && sel=$(( sel + 1 )) ;;  # Down / Ctrl+N
            PGUP) sel=$(( sel - page )); (( sel < 0 )) && sel=0 ;;
            PGDN) sel=$(( sel + page )); (( sel > ${#items[@]} - 1 )) && sel=$(( ${#items[@]} - 1 )); (( sel < 0 )) && sel=0 ;;
            $'\x7f'|$'\b') query=${query%?}; sel=0; __cmdbook_filter ;;  # Backspace
            $'\x15') query=""; sel=0; __cmdbook_filter ;;                # Ctrl+U
            $'\x04')                                                     # Ctrl+D
                if (( ${#items[@]} )); then
                    confirm=1
                    msg="Delete the highlighted command? Press y to confirm, any other key to cancel."
                fi ;;
            IGNORE) ;;
            [[:print:]]) query+=$key; sel=0; __cmdbook_filter ;;
        esac
    done
    printf '\e[?1049l' > /dev/tty
    stty "$old" < /dev/tty
    if [[ -n $result ]]; then
        READLINE_LINE=$result
        READLINE_POINT=${#result}
    fi
}

# ---- The 'cmdbook' command --------------------------------------------------

cmdbook() {
    local line n f added=0
    case ${1:-help} in
        on)   CMDBOOK_SAVE=on;  echo "cmdbook: saving is ON" ;;
        off)  CMDBOOK_SAVE=off; echo "cmdbook: saving is OFF (this terminal only)" ;;
        list) [[ -f $CMDBOOK_FILE ]] && cat -n -- "$CMDBOOK_FILE" ;;
        edit) "${EDITOR:-nano}" "$CMDBOOK_FILE" ;;
        file) echo "$CMDBOOK_FILE" ;;
        add)
            shift
            [[ $# -gt 0 ]] || { echo "usage: cmdbook add 'command   # label'"; return 1; }
            line=$(__cmdbook_extract "$*") || line=$*
            __cmdbook_add "$line"
            case $? in 0) echo "saved: $line" ;; 2) echo "already saved" ;; *) return 1 ;; esac ;;
        import)
            f=$2
            [[ -f $f ]] || { echo "usage: cmdbook import FILE"; return 1; }
            while IFS= read -r line || [[ -n $line ]]; do
                line=${line%$'\r'}
                [[ -n ${line//[[:space:]]/} ]] || continue
                __cmdbook_add "$line" && added=$(( added + 1 ))
            done < "$f"
            echo "cmdbook: imported $added new command(s)" ;;
        status)
            n=$(grep -c . "$CMDBOOK_FILE" 2>/dev/null)
            echo "saving : $CMDBOOK_SAVE"
            echo "file   : $CMDBOOK_FILE"
            echo "saved  : ${n:-0} command(s)"
            echo "hotkey : $CMDBOOK_KEY   (\\e = Alt, \\C- = Ctrl)" ;;
        *)
            cat <<'EOF'
cmdbook - save tagged commands, pick them back with a hotkey

  Save     end a command with  # label  and press Enter
             docker system prune -a --volumes   # cleanup
           start with '#' to save WITHOUT running:
             #rm -rf build/   # clean build
  Open     Alt+K   (type to filter, Up/Down, Enter = put on command line)
  Close    Esc or Alt+K

  cmdbook on | off       turn saving on/off in this terminal
  cmdbook list           show all saved commands
  cmdbook edit           open the file in an editor
  cmdbook add 'cmd # x'  save a command without running it
  cmdbook import FILE    merge commands from another file
  cmdbook file           print the path of the commands file
  cmdbook status         show settings
EOF
            ;;
    esac
}

# ---- Wire it up -------------------------------------------------------------

__cmdbook_lastnum=$(HISTTIMEFORMAT= builtin history 1 | awk '{print $1}')
__cmdbook_lastnum=${__cmdbook_lastnum%\*}

case ";${PROMPT_COMMAND[*]};" in
    *__cmdbook_hook*) ;;
    *) PROMPT_COMMAND="__cmdbook_hook${PROMPT_COMMAND:+; $PROMPT_COMMAND}" ;;
esac

bind -m emacs-standard -x "\"$CMDBOOK_KEY\": __cmdbook_pick" 2>/dev/null
bind -m vi-insert      -x "\"$CMDBOOK_KEY\": __cmdbook_pick" 2>/dev/null
