# cmdbook

A small fzf-style command book for Bash. It saves **only** the commands you tag
with `#`, and opens a searchable list with **Alt+K**.
It needs nothing except Bash 4+, so it works on almost any Linux machine.

## Install

```bash
cd cmdbook          # the folder with cmdbook.sh and install.sh
bash install.sh
source ~/.bashrc
```

## Use

**Save a command:** end it with `#` and a label, then press Enter.
```bash
docker system prune -a --volumes   # cleanup
```
You will see `cmdbook: saved`. A plain `#` with no label works too.

**Save without running:** start the line with `#` as well. Bash treats the whole
line as a comment, so nothing runs.
```bash
#rm -rf build/   # clean build
```

**Pick a command:** press **Alt+K**.

| Key | Action |
|---|---|
| type text | filter (words in any order, any case; labels are searched too) |
| Up / Down, Ctrl+P / Ctrl+N | move |
| PgUp / PgDn | move a page |
| Enter | put the command on the command line (press Enter again to run) |
| Ctrl+D, then y | delete the highlighted command from the file |
| Ctrl+U | clear the filter |
| Esc or Alt+K | close |

**Other commands:**
```
cmdbook on | off       turn saving on/off in this terminal
cmdbook list           show all saved commands
cmdbook edit           open the file in an editor
cmdbook add 'cmd # x'  save a command without running it
cmdbook import FILE    merge commands from another file
cmdbook file           print the path of the commands file
cmdbook status         show settings
```

## The commands file

Everything is in one plain text file, one command per line:
```
~/.cmdbook/commands.txt
```
To move your commands to another computer:
1. Copy this `cmdbook` folder, and put your `commands.txt` inside it.
2. On the new computer run `bash install.sh`. It installs cmdbook and merges
   `commands.txt` into that machine's list without making duplicates.

Or, on a machine that already has cmdbook: `cmdbook import commands.txt`.

## Settings

Put these in `~/.bashrc` **before** the `source ~/.cmdbook/cmdbook.sh` line:
```bash
CMDBOOK_KEY='\ej'                          # use Alt+J instead of Alt+K
CMDBOOK_FILE=~/Dropbox/commands.txt        # keep the file in a synced folder
CMDBOOK_SAVE=off                           # start with saving turned off
```
Key codes: `\e` = Alt, `\C-` = Ctrl (for example `'\C-o'` is Ctrl+O).

## Notes

- A `#` only counts as a tag when it has a space before it, so `echo $#` or a
  URL with `#anchor` is not saved.
- Commands that start with a space are not saved if your `HISTCONTROL` contains
  `ignorespace` or `ignoreboth`. That is useful for commands that hold passwords.
- Multi-line commands are not saved.
- If Alt+K does nothing, your terminal may use Alt for its menus. Turn that off
  in the terminal's settings, or choose another key with `CMDBOOK_KEY`.
