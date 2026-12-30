# ==========================================================================
# Runs all tests with each LilyPond named as an argument, one after the other,
# and lists which versions passed.  Used by the Makefile.
# ==========================================================================

results=$(mktemp "${TMPDIR:-/tmp}/musicxml-versions.XXXXXX")
trap 'rm -f "$results"' EXIT
status=0

for LILYPOND in "$@"; do
    export LILYPOND
    version=$("$LILYPOND" --version 2> /dev/null | sed -n '1s/ (.*//p')

    if test -z "$version"; then
        echo "FAILED  $LILYPOND does not run" >> "$results"
        status=1
        continue
    fi

    echo "== $version"
    if sh run-tests.sh; then
        echo "passed  $version" >> "$results"
    else
        echo "FAILED  $version" >> "$results"
        status=1
    fi
    echo
done

cat "$results"
exit $status
