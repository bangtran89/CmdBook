#!/usr/bin/env bash
# Install cmdbook for the current user:  bash install.sh
set -e

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
dest="$HOME/.cmdbook"
mkdir -p "$dest"

# Copy the script (and fix Windows line endings, in case it came from Windows).
if [ "$here/cmdbook.sh" != "$dest/cmdbook.sh" ]; then
    cp "$here/cmdbook.sh" "$dest/cmdbook.sh"
fi
sed -i 's/\r$//' "$dest/cmdbook.sh"

# Bring along a commands.txt that sits next to this installer, if any.
touch "$dest/commands.txt"
if [ -f "$here/commands.txt" ] && [ "$here/commands.txt" != "$dest/commands.txt" ]; then
    sed 's/\r$//' "$here/commands.txt" | while IFS= read -r line || [ -n "$line" ]; do
        [ -n "$line" ] && ! grep -qxF -- "$line" "$dest/commands.txt" && printf '%s\n' "$line" >> "$dest/commands.txt"
    done
    echo "Merged commands.txt into $dest/commands.txt"
fi

# Load it from ~/.bashrc (only once).
line='[ -f ~/.cmdbook/cmdbook.sh ] && source ~/.cmdbook/cmdbook.sh'
if ! grep -qxF "$line" "$HOME/.bashrc" 2>/dev/null; then
    printf '\n# cmdbook: save tagged commands, Alt+K to pick them\n%s\n' "$line" >> "$HOME/.bashrc"
fi

echo "cmdbook installed in $dest"
echo "Now run:   source ~/.bashrc     (or open a new terminal)"
echo "Then try:  cmdbook help"
