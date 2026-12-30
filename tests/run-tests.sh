# ==========================================================================
# Runs all tests, or those named as arguments (such as whole/notes), and
# reports each failure with the name of the test.  Used by the Makefile.
#
# Each test runs for every exporter in MUSICXML_SOURCES, a list of folders.
# ==========================================================================

out=$(mktemp -d "${TMPDIR:-/tmp}/musicxml-test.XXXXXX")
trap 'rm -rf "$out"' EXIT
failures=0

# Reports the failure of a test.  $1: the test; $2: what is wrong.
fail() {
    echo "FAIL $1: $2"
    failures=$((failures + 1))
}

# Prints the messages of the exporter in a log, without file and line.  What
# Python or Scheme says of an error in the exporter is left out, because their
# words differ.  $1: the log.
warnings() {
    sed -n 's/^.*warning: musicxml: /warning: /p' "$1" \
        | sed 's/\(an error in the exporter[^:]*\):.*/\1/'
}

# Prints MusicXML in a uniform layout, with the attributes in a fixed order.
# $1: the file.
uniform() {
    grep '^<!DOCTYPE' "$1"
    sed '/^<!DOCTYPE/d' "$1" > "$out/wrapped"
    xmllint --nonet --c14n "$out/wrapped" | xmllint --noblanks --format -
}

# Checks a file with the schema.  $1: the test; $2: the file.
valid() {
    XML_CATALOG_FILES="$SCHEMA/catalog.xml" xmllint --nonet --noout \
        --schema "$SCHEMA/musicxml.xsd" "$2" 2> "$out/schema.log" \
        || { fail "$1" "not valid MusicXML"; head -5 "$out/schema.log"; }
}

# Whether a file has heights of directions, not only of titles.  $1: the file.
has_heights() {
    grep 'default-y=' "$1" | grep -qv '<credit-words'
}

# Compares a MusicXML file with the expected one, and checks it with the
# schema.  Heights that depend on the layout count only when the expected file
# has heights.  $1: the test; $2: the file; $3: the expected file.
compare_xml() {
    valid "$1" "$2"
    version=$("$LILYPOND" --version | sed -n '1s/^GNU LilyPond //p')
    version=${version%% *}
    sed "s/LilyPond VERSION/LilyPond $version/" "$3" > "$out/expected.xml"
    uniform "$out/expected.xml" > "$out/expected"
    uniform "$2" > "$out/actual"
    if ! has_heights "$out/expected"; then
        sed -i.bak '/<credit-words/!s/ default-y="[^"]*"//' "$out/actual"
    fi
    diff -u "$out/expected" "$out/actual" > "$out/diff" \
        || { fail "$1" "wrong MusicXML"; cat "$out/diff"; }
}

# Reports what Scheme itself warns of, such as names that clash.  $1: the test.
scheme_warnings() {
    grep '^WARNING' "$out/log" > "$out/scheme-warnings" \
        && { fail "$1" "a warning of Scheme"; cat "$out/scheme-warnings"; }
}

# Prints the file that starts one version of the exporter.  $1: its folder.
main_file() {
    echo "$1"/musicxml*.ily
}

# Prints the pages of a score that LilyPond makes without the exporter, for
# same_pdf: an empty file takes the place of musicxml.ily.  $1: the test.
pages_without() {
    mkdir -p "$out/empty" "$out/pages"
    : > "$out/empty/musicxml.ily"
    "$LILYPOND" -l ERROR -I "$out/empty" -o "$out/empty/score" "$1.ly" \
        2> /dev/null
    pages without "$out/empty/score.pdf"
}

# Makes a picture of each page.  $1: a name for them; $2: the PDF.
pages() {
    rm -f "$out/pages/$1"-*.png
    "$GS" -q -dNOPAUSE -dBATCH -sDEVICE=pnggray -r100 \
        -sOutputFile="$out/pages/$1-%d.png" "$2"
}

# Compares the pages of a PDF with those without the exporter.
# $1: the test; $2: the PDF.
same_pdf() {
    pages with "$2"
    for page in "$out"/pages/with-*.png "$out"/pages/without-*.png; do
        cmp -s "$out/pages/with-${page##*-}" "$out/pages/without-${page##*-}" \
            || fail "$1" "the PDF differs on page ${page##*-}"
    done
}

# A score; compares its files and warnings, and looks for the PDF.
# $1: the test.
whole() {
    pages_without "$1"
    for source in $MUSICXML_SOURCES; do
        whole_with "$1" "$source"
    done
}

# The same for one exporter.  $1: the test; $2: the folder of the exporter.
whole_with() {
    label="$1 ($(basename "$2"))"
    name=${1#whole/}
    folder="$out/$(basename "$2")/$name"
    mkdir -p "$folder"

    # The scores include musicxml.ily, which here leads to the exporter.
    include="$out/include/$(basename "$2")"
    mkdir -p "$include"
    echo "\\include \"$(main_file "$2")\"" > "$include/musicxml.ily"
    "$LILYPOND" -l WARN -I "$include" -o "$folder/$name" "$1.ly" \
        2> "$out/log" \
        || { fail "$label" "LilyPond failed"; cat "$out/log"; return; }
    if test -f "$folder/$name.pdf"; then
        same_pdf "$label" "$folder/$name.pdf"
    else
        fail "$label" "no PDF"
    fi

    scheme_warnings "$label"
    warnings "$out/log" > "$out/actual"
    test -f "$1.txt" && expected="$1.txt" || expected=/dev/null
    diff -u "$expected" "$out/actual" > "$out/diff" \
        || same_count "$expected" "$out/actual" \
        || { fail "$label" "wrong warnings"; cat "$out/diff" "$out/log"; }

    for file in "$1.xml" "$1"-[0-9].xml; do
        test -f "$file" || continue
        exported=$(basename "$file" .xml).musicxml
        if test -f "$folder/$exported"; then
            compare_xml "$label" "$folder/$exported" "$file"
        else
            fail "$label" "$exported is missing"
        fi
    done
    for file in "$folder"/*.musicxml; do
        test -f "$file" || continue
        test -f "whole/$(basename "$file" .musicxml).xml" \
            || fail "$label" "unexpected file $(basename "$file")"
    done
}

# Whether two files have the same number of lines, when COUNT_WARNINGS is set:
# another exporter may use other words.  $1, $2: the files.
same_count() {
    test -n "${COUNT_WARNINGS:-}" && test $(wc -l < "$1") = $(wc -l < "$2")
}

# A longer score with common notation; checks the file with the schema, and
# compares the length of the notes and of the parts with LilyPond's own count.
# $1: the test.
scores() {
    "$LILYPOND" -l ERROR -dno-print-pages -dinclude-settings=count-notes.ily \
        -o "$out/score-test" "$1.ly" > "$out/expected" 2> "$out/log" \
        || { fail "$1" "LilyPond failed"; cat "$out/log"; return; }
    for source in $MUSICXML_SOURCES; do
        scores_with "$1" "$source"
    done
}

# The same for one exporter.  $1: the test; $2: the folder of the exporter.
scores_with() {
    label="$1 ($(basename "$2"))"
    score="$out/score-$(basename "$2")"
    "$LILYPOND" -l WARN -dno-print-pages \
        -dinclude-settings="$(main_file "$2")" -o "$score" "$1.ly" \
        2> "$out/log" \
        || { fail "$label" "LilyPond failed"; cat "$out/log"; return; }
    scheme_warnings "$label"
    valid "$label" "$score.musicxml"

    units='(4 * //divisions)'
    notes="sum(//note[pitch]/duration) div $units"
    time="sum(//note[not(chord)]/duration) + sum(//forward/duration)"
    length="($time - sum(//backup/duration)) div $units div count(//part)"
    printf 'notes %s score %s\n' \
        "$(xmllint --xpath "$notes" "$score.musicxml")" \
        "$(xmllint --xpath "$length" "$score.musicxml")" > "$out/actual"
    awk 'NR == FNR { notes = $2; score = $4; next }
         { a = notes - $2; b = score - $4
           exit !(a * a < 1e-9 && b * b < 1e-9) }' \
        "$out/expected" "$out/actual" \
        || { fail "$label" "notes or time differ from LilyPond's count"
             cat "$out/expected" "$out/actual"; }
}

# Compares the export time of a score with that of one of double length.  Only
# the time that the exporter adds to LilyPond's own counts: that of the
# processor, with that of the programs that LilyPond starts.
speed() {
    mkdir -p "$out/empty"
    : > "$out/empty/musicxml.ily"
    for source in $MUSICXML_SOURCES; do
        for bars in 100 200; do
            for kind in with without; do
                test $kind = with && folder=$source || folder=$out/empty
                BARS=$bars speed_run "$folder" "$out/speed-$kind-$bars" &
            done
        done
        wait
        times=$(cat "$out"/speed-with-100 "$out"/speed-without-100 \
            "$out"/speed-with-200 "$out"/speed-without-200 | tr '\n' ' ')
        echo "$times" | awk 'NF != 4 || $1 <= $2 { exit 1 }
                             ($3 - $4) / ($1 - $2) > 2.5 { exit 1 }' \
            || fail "speed ($(basename "$source"))" "too slow: $times"
    done
}

# Writes the shortest processor time of three runs of speed.ly to a file.
# $1: the folder of the exporter; $2: the file.
speed_run() {
    for run in 1 2 3; do
        { time -p "$LILYPOND" -l ERROR -dno-print-pages \
            -dinclude-settings="$(main_file "$1")" -o "$2.score" speed.ly \
            > /dev/null 2>&1; } 2>&1 \
            | awk '$1 != "real" { sum += $2 } END { print sum }'
    done | sort -n | head -1 > "$2"
}

# Exports a score with the command ly2musicxml and each exporter, installed in
# one folder as the README says.  The command is called through links from a
# folder with a space in its name.
ly2musicxml() {
    for source in $MUSICXML_SOURCES; do
        label="ly2musicxml ($(basename "$source"))"
        folder="$out/a folder/$(basename "$source")"
        mkdir -p "$folder/parts" "$folder/bin"
        cp ly2musicxml.ly "$folder/score.ly"
        echo "part = { g'1 }" > "$folder/parts/ly2musicxml-part.ily"
        cp -R "$source" "$folder/installed"
        cp -R ../src/python/musicxml.ily ../src/bin "$folder/installed/"
        ln -s ../installed/bin/ly2musicxml "$folder/bin/first"
        ln -s first "$folder/bin/second"

        (cd "$folder" && bin/second -l WARN -I parts -o result score.ly) \
            > "$out/actual" 2>&1 || fail "$label" "LilyPond failed"
        test -s "$out/actual" \
            && { fail "$label" "messages"; cat "$out/actual"; }
        valid "$label" "$folder/result.musicxml"
        test "$(grep -c '<step>G</step>' "$folder/result.musicxml")" = 1 \
            || fail "$label" "wrong MusicXML"
        test ! -e "$folder/result.pdf" || fail "$label" "a PDF"

        # Two files in one run, without -o: LilyPond 2.24 gives the second of
        # two files another name when that is a folder.
        cp "$folder/score.ly" "$folder/other.ly"
        (cd "$folder" && bin/first -l WARN -I parts score.ly other.ly) \
            > "$out/actual" 2>&1 || fail "$label" "LilyPond failed"
        for name in score other; do
            cmp "$folder/$name.musicxml" "$folder/result.musicxml" \
                || fail "$label" "wrong MusicXML of several files"
        done

        "$folder/bin/second" "$folder/none.ly" > /dev/null 2>&1 \
            && fail "$label" "no exit status"
        "$folder/bin/second" --help | grep -q '^Usage' \
            || fail "$label" "no help"
    done
}

# Every test must be described in TEST-SPEC.md, and every test described there
# must exist.
described() {
    for test in whole/*.ly scores/*.ly; do
        basename "$test" .ly
    done | sort > "$out/tests"
    sed -n 's/^| `\([a-z0-9-]*\)` .*/\1/p' TEST-SPEC.md | sort \
        > "$out/described"
    diff "$out/tests" "$out/described" > "$out/diff" \
        || { fail TEST-SPEC.md "not the same tests"; cat "$out/diff"; }
}

# Whether a score is for a newer LilyPond than this one: its \version says which
# one it needs.  $1: the test.
too_new() {
    needed=$(sed -n '1s/.*version "2\.\([0-9]*\).*/\1/p' "$1.ly")
    test "$needed" -gt "$minor"
}

minor=$("$LILYPOND" --version | sed -n '1s/^GNU LilyPond 2\.\([0-9]*\).*/\1/p')

# Runs the tests named as arguments.
if test $# != 0; then
    for test in "$@"; do
        test=${test%.*}
        if too_new "$test"; then
            echo "Left out, for a newer LilyPond: $test"
        else
            ${test%/*} "$test"
        fi
    done
    test $failures = 0
    exit
fi

# Runs all tests, eight at a time.  Each one prints its report in one piece.
described
set -- whole/*.ly scores/*.ly
printf '%s\n' "$@" | xargs -P 8 -I{} sh -c '
    report=$(sh run-tests.sh "$1" 2>&1)
    status=$?
    test -z "$report" || echo "$report"
    test $status = 0
' run {} || failures=$((failures + 1))
ly2musicxml
speed

if test $failures = 0; then
    echo "All tests pass, of $# without those left out."
else
    echo "There are failures."
    exit 1
fi
