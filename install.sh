#!/bin/sh
# ==========================================================================
# Installs or updates the exporter:
#
#     ./install.sh [--scheme | --both] FOLDER
#
# This installs the Python version, the experimental Scheme version with
# --scheme, or both.
#
# FOLDER is in LilyPond's include path, such as ~/Library/lilypond.  The
# exporter goes in the folder musicxml in it.  An older copy there is replaced.
# ==========================================================================

# Prints a message and stops.  $1: the message.
stop() {
    echo "install.sh: $1" >&2
    exit 1
}

version=python
case "${1:-}" in
    --scheme) version=scheme; shift ;;
    --both) version=both; shift ;;
esac

case "${1:-}" in
    "" | -*)
        echo "Usage: ./install.sh [--scheme | --both] FOLDER"
        echo "Installs the exporter in FOLDER/musicxml, or updates it there."
        exit 2
        ;;
esac

source=$(cd "$(dirname "$0")/src" && pwd -P) || exit 1
mkdir -p "$1" || exit 1
library=$(cd "$1" && pwd) || exit 1
target=$library/musicxml
new=$library/musicxml.new

# Only a folder that has the exporter may be replaced.
if test -L "$target"; then
    stop "$target is a link; nothing is changed"
elif test -e "$target" && ! test -f "$target/musicxml.ily"; then
    stop "$target is something else; nothing is changed"
elif test -e "$new"; then
    stop "$new is in the way; nothing is changed"
fi

# Copies the files of the chosen version to the new folder.  The Scheme version
# also needs musicxml.ily, which starts it when the Python version is not there.
copy_files() {
    cp -R "$source/bin" "$source/python/musicxml.ily" "$new/" || return 1
    if test "$version" != scheme; then
        cp -R "$source"/python/* "$new/" || return 1
    fi
    if test "$version" != python; then
        cp -R "$source"/scheme/* "$new/" || return 1
    fi
}

# The old copy goes only when the new one is complete.
mkdir "$new" || exit 1
if ! copy_files; then
    rm -rf "$new"
    stop "the files cannot be copied; nothing is changed"
fi
find "$new" \( -name __pycache__ -o -name .DS_Store \) -prune \
    -exec rm -rf {} +
rm -rf "$target" && mv "$new" "$target" || exit 1
echo "The exporter is installed in $target"

case ":$PATH:" in
    *":$target/bin:"*) ;;
    *)
        echo "To use the command ly2musicxml, add this line to the settings of"
        echo "your shell:"
        echo
        echo "    export PATH=\"$target/bin:\$PATH\""
        ;;
esac
