# LilyPond to MusicXML

This is an add-on for LilyPond that exports your scores to MusicXML, the common
format for exchanging music between notation programs.

With it, you can open a LilyPond score in another notation program, play it
there with better sounds, or share it with people who do not use LilyPond.

## Requirements

- **LilyPond** 2.24 to 2.26.  Newer versions are not supported yet.
- **Python** 3.9 or later.  The experimental Scheme version does not need it.

The output is MusicXML 4.0.  The tests check every exported file with the
official MusicXML 4.0 schema.

## Install

1. The exporter is installed somewhere in LilyPond's include path, for example
   in `~/Library/lilypond`:

       lilypond -I ~/Library/lilypond score.ly

2. Install the exporter there:

       ./install.sh ~/Library/lilypond

   On Windows, use `install.bat`.  It has not been tested yet.

   The result looks like this:

       ~/Library/lilypond/
       └── musicxml/
           ├── bin/
           │   ├── ly2musicxml
           │   └── ly2musicxml.bat
           ├── export.py
           ├── musicxml/
           ├── musicxml.ily
           └── report.scm

3. Add the folder `musicxml/bin` to your `PATH`, so that the command
   `ly2musicxml` is found.  Put this line in the settings of your shell, such as
   `~/.zshrc` or `~/.bashrc`, and open a new terminal:

       export PATH="$HOME/Library/lilypond/musicxml/bin:$PATH"

   On Windows, add the folder to `Path` in the environment variables.

To check that it works, export a score:

    ly2musicxml score.ly

The Python version runs the `python3` that is in your `PATH`, or the one that
the environment variable `PYTHON` names.

## Usage

There are three ways to export a score.

### 1. The command `ly2musicxml`

This is the simplest way to get a MusicXML file whenever you want one:

    ly2musicxml score.ly

It writes `score.musicxml` beside the score, and no PDF.  Nothing needs to be
added to the score.

Any LilyPond options can be added, for example:

    ly2musicxml -I ~/Library/lilypond -o export/score score.ly

It runs the `lilypond` that is in your `PATH`, or the one that the environment
variable `LILYPOND` names.  `ly2musicxml -h` shows a short help.

Note: on Windows, use `ly2musicxml.bat`.  It has not been tested yet.

### 2. Generating XML from the LilyPond command

To get both the PDF and the MusicXML, without a change to the score:

    lilypond -I ~/Library/lilypond \
        -dinclude-settings=musicxml/musicxml.ily score.ly

To get only the MusicXML, add `-dno-print-pages`, which leaves out the PDF.
This is effectively the same as running `ly2musicxml`:

    lilypond -I ~/Library/lilypond \
        -dinclude-settings=musicxml/musicxml.ily \
        -dno-print-pages score.ly

### 3. In the score

It can be convenient to generate the MusicXML every time.  When the score
includes the exporter, every normal compile also writes the MusicXML.

Put this line near the top of the score:

    \include "musicxml/musicxml.ily"

Every compile then writes the MusicXML, in addition to whatever else you ask of
LilyPond, such as the PDF:

    lilypond -I ~/Library/lilypond score.ly

The MusicXML is then always up to date, so you can open it in another program at
any time, for example to play the score.  This also works when an editor runs
LilyPond for you.

## Input and Output

### Several scores in one file

If the file has several `\score` blocks, the second one is written to
`score-2.musicxml`, the third to `score-3.musicxml`, and so on.

### What the score needs

A `\layout` block, or none at all: LilyPond adds one by default.  A
`\score` with only a `\midi` block writes no MusicXML.

### Layout options

By default the file has the music, the beams, and the stem directions that the
score sets itself.  To change that, set an option near the top of the score,
after the `\include` line if there is one:

    musicxmlLineBreaks = #'written

| Option               | Controls              | Default     |
|----------------------|-----------------------|-------------|
| `musicxmlBeams`      | beams                 | `#'all`     |
| `musicxmlStems`      | stem directions       | `#'written` |
| `musicxmlLineBreaks` | line breaks           | `#'none`    |
| `musicxmlPageBreaks` | page breaks           | `#'none`    |
| `musicxmlPageSize`   | page size and margins | `##f`       |
| `musicxmlStaffSize`  | staff size            | `##f`       |

The first four can be `#'none`, `#'written` (only what the score sets itself,
such as `\break`) or `#'all` (also what LilyPond has chosen).  The last two are
`##t` or `##f`.

### Warnings

If the score has something that cannot be written to MusicXML, LilyPond prints
a warning such as

    warning: musicxml: a graphic in a text is not exported

Everything else is still written.

If the exporter itself fails, the warning says so, with the bar and the part if
they are known:

    warning: musicxml: a Slur is not exported, because of an error in the
    exporter at bar 12 of "Violin I": ...

Your music is then not the cause.  Please report such an error.

To hide all warnings, those of LilyPond too, use LilyPond's option `-l ERROR`:

    ly2musicxml -l ERROR score.ly

## Instrument names

If you plan to open the MusicXML in another program, such as Dorico, for
automatic playback, make sure to name the instruments appropriately.  See
[INSTRUMENT-NAMES.md](docs/INSTRUMENT-NAMES.md).

## Experimental Scheme

An experimental Scheme version is also provided.  It does not require Python: it
runs entirely in Scheme, within LilyPond, during the compile.  It is neither
faster nor slower than the Python version.

### Install the Scheme version

1. Install it in the same folder in LilyPond's include path (see "Install").  To
   install only the Scheme version:

       ./install.sh --scheme ~/Library/lilypond

   To install both versions:

       ./install.sh --both ~/Library/lilypond

   On Windows, use `install.bat` with the same options.

   With both, the result looks like this:

       ~/Library/lilypond/
       └── musicxml/
           ├── bin/
           │   ├── ly2musicxml
           │   └── ly2musicxml.bat
           ├── export.py
           ├── musicxml/
           ├── musicxml-scheme.ily
           ├── musicxml.ily
           ├── report.scm
           └── scm/

2. Add the folder `musicxml/bin` to your `PATH`, as for the Python version.

3. Choose which file to use, in the score or with `-dinclude-settings`:

   - `musicxml/musicxml.ily` uses the Python version when it is installed, and
     otherwise the Scheme version.  The command `ly2musicxml` does the same.
   - `musicxml/musicxml-scheme.ily` always uses the Scheme version:

         \include "musicxml/musicxml-scheme.ily"

## Other documents

- `docs/INSTRUMENT-NAMES.md`: how to name instruments so that other programs
  recognize them and choose the right sounds.
- `src/docs/ARCHITECTURE.md`: how the Python code works, for whoever wants to
  read or change it.
- `src/docs/REPORT.md`: how the Scheme script of the Python version gets the
  music out of LilyPond.
- `src/docs/TRANSLATION.md`: how the Scheme version is made from the Python
  code, and where the two differ.

## Tests

There are over 100 tests, with over 200 input scores, which can be run as a
regression test.  It runs both the Python and the Scheme version, and can test
them automatically against both LilyPond 2.24 and 2.26.  All tests must pass.

The exported files are also checked with the official MusicXML schema.  Further
tests check the `ly2musicxml` command and the speed.

`tests/TEST-SPEC.md` is the reference.  It says for each test which music it has
and what the exporter must write.

The number of tests will grow over time.  Music can combine notation in more
ways than any set of tests covers, so when a score shows a new case, a test for
it is added together with the correction.

A change to the exporter must pass all of these tests, so that it does not break
what already works.

Run the tests in the `tests` folder.  This uses the `lilypond` that is in your
`PATH`:

    make test

To use another LilyPond, name its program:

    make test LILYPOND=/path/2.24.4/bin/lilypond

To test with several versions, one after the other, name them all.  At the end,
it lists which versions passed:

    make test-versions VERSIONS="/path/2.24.4/bin/lilypond \
        /path/2.26.0/bin/lilypond"

`tests/README.md` says what they need and how to run only some of them.

## Credits

The way it collects the music follows the same concept as LilyPond's
`event-listener.ly` by Graham Percival: collecting the music events while
LilyPond compiles the score.  It does not use any of his code.

## License

GNU General Public License, version 3 or later, the same as LilyPond.  See
[LICENSE](LICENSE).
