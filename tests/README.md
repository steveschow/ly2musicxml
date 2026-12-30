# Tests of the exporter

In this folder, run

    make test

It runs all tests with both versions of the exporter, `../src/python/` and
`../src/scheme/`, reports each failure with the name of the test and the
differences, and ends with "All tests pass" when there are none.  It also checks
that the exported files are valid MusicXML 4.0.

## What you need

- LilyPond 2.24 to 2.26; 2.26 runs all of the tests
- Python 3.9 or later, for the Python version
- Ghostscript and `xmllint`, which is part of libxml2
- the official MusicXML 4.0 schema

The first `make test` downloads the schema from
<https://github.com/w3c/musicxml> to `schema/`, so it needs `curl` and the
network; later runs do not.

## Choices

Run only some of the tests.  These print nothing when they pass:

    make test TESTS="whole/notes scores/song"

Use another LilyPond.  Tests that need a newer one are left out:

    make test LILYPOND=/path/to/lilypond

Use a copy of the schema that you already have:

    make test SCHEMA=/path/to/schema

Test only one version, or an exporter in another folder.  This compares only the
number of warnings, not their words:

    make test SOURCE=/path/to/exporter

## Several versions of LilyPond

The exporter uses parts of LilyPond that can change from one version to the
next.  Run all tests with an older and a newer version after every change to the
exporter, and whenever a new LilyPond comes out:

1. Download the versions from <https://lilypond.org/download.html>, and unpack
   each one in a folder of its own.  They need no installation.
2. Name the `lilypond` program of each, in its `bin` folder:

       make test-versions VERSIONS="/path/2.24.4/bin/lilypond \
           /path/2.26.0/bin/lilypond"

It runs the tests with one version after the other, and ends with a list of
which versions passed.  LilyPond 2.24 and 2.26 must pass.  The
exporter does not support newer versions yet.  A failure with one means that
LilyPond has changed something that the exporter uses: the differences show
what it is.

## The tests

| Folder or file   | Test                 | Expected result                       |
|------------------|----------------------|---------------------------------------|
| `whole/`         | small scores (`.ly`) | their files (`.xml`), and warnings    |
|                  |                      | (`.txt`) if there are any             |
| `scores/`        | a longer score       | the same notes and length as LilyPond |
| `ly2musicxml.ly` | the command          | the MusicXML file, and no PDF         |
| `speed.ly`       | a long score         | an export time in proportion to its   |
|                  |                      | length                                |

`TEST-SPEC.md` is the reference: it says for each test which music it has and
what the exporter must write.  `make test` fails when a test is missing there.

A file in `whole/` can have several scores.  The first one is compared with
`NAME.xml`, and the next ones with `NAME-2.xml`, `NAME-3.xml` and so on.  In
these files, `LilyPond VERSION` stands for the version that runs the tests.

## Add a test

1. Describe it in `TEST-SPEC.md`: the music, and what must be written.  Work
   this out from the music and from the definition of MusicXML, before you look
   at what the exporter writes.
2. Write a small score for it in `whole/`, with a comment that says what it
   tests.  Its `\version` is the oldest LilyPond that can run it.
3. Run the test.  It shows how the exported file differs from the expected one.
   Check every line of the file before you use it as the expected one.

The definition of MusicXML is at <https://www.w3.org/2021/06/musicxml40/>, and
in the comments of `schema/musicxml.xsd`.
