# The Scheme version and how it is made

The folder `src/scheme/` has the exporter as pure Scheme, which runs inside
LilyPond and needs no Python.  It is a translation: the Python code in
`src/python/` is where rules are changed, and the Scheme code follows.  Both
must write the same files, byte for byte, with LilyPond 2.24 to 2.26.

Read `ARCHITECTURE.md` first.  Its stages, its model and its names
hold here too.  This document has what is different, so that each translation is
made in the same way.

The Scheme version is experimental, and may be dropped later.

## Files

In `src/scheme/`, `scm/` has one module for each Python module, in the same
folders.  The name has hyphens for underscores: `reading/line_objects.py` is
`scm/reading/line-objects.scm`, the module `(scm reading line-objects)`.
Functions mostly keep their order in the file, too.  The exceptions:

| Scheme | Python |
|---|---|
| `musicxml-scheme.ily` | `musicxml.ily` |
| `scm/report.scm` | `report.scm`, which writes JSON there |
| `scm/facts.scm` | `facts.py`, without the reading of JSON |
| `scm/export.scm` | `export.py`, without the command line |
| `scm/tools.scm` | none: what Python has itself |

The commands in `src/bin/` serve both versions.

## What is different in the design

**No report file.**  In the Python version `report.scm` writes what LilyPond
knows as JSON, and starts Python.  Here it makes the same facts as records of
`facts.scm`, and calls `export-scores` directly.  It still decides nothing: it
only reports.  Three things follow:

- A change in `src/python/report.scm` must be made in `scm/report.scm` too.
  Most of the two files is the same.  Different is only what builds the facts.
- An event or object of the report is one record wherever it is mentioned, so
  no numbers are needed to find it.
- `watch-pages!` runs when LilyPond has arranged the pages, after all objects
  have been reported.  In Python it writes a line `pages` of its own, for which
  `continued` keeps the numbers of the objects.  Here it only fills the fields
  `systems`, `pages` and `heights` of the `score-report`, and `continued` is not
  needed.

**Lists grow from the end.**  Python appends to a list; that is slow in Scheme.
A list that grows is built with `cons`, so its last thing comes first.  It is
put in its right order once, when nothing is added any more: in `seal-voice!`
and in `reading/finish.scm`, or with `reverse` at the end of a loop.  The
comments say which lists have the last one first.

**Loops with state are named `let`s.**  Several variables that a Python loop
changes become the arguments of the loop.

**Small classes are procedures.**  A Python class that keeps some state and
has one task becomes a procedure that returns a procedure:

| Scheme | Python |
|---|---|
| `make-warner` | `Warnings` |
| `make-measure-reader` | `MeasureReader` |
| `make-numberer` in `writing/spans.scm` | `SpanNumbers` |
| `make-numberer` in `reading/lines.scm` | `LineNumbers` |
| `make-clef-finder` | `Clefs` |
| `height-setter` | `Heights` |

A class that does one piece of work and is then thrown away, such as
`ItemSharing` or `SignFinder`, becomes one procedure, `share-items` or
`find-signs`.  Its fields are the variables of that procedure, and its methods
are procedures inside it.

The other classes become records, and their methods procedures that get the
record first.

**A list is not changed in place.**  `stack` in `arranging/places.py` changes
the order inside the list of entries.  `stacked` in Scheme returns a new list
instead.

## Rules

### Names

- Functions: as in Python, with hyphens.  A name ends with `!` when it changes
  what it gets, and with `?` when it answers a question: `is_at_piece` is
  `at-piece?`.
- Constants: small letters, `marks` for `MARKS`.

### Values

| Python | Scheme |
|---|---|
| `None`, and what is not set | `#f` |
| `True`, `False` | `#t`, `#f` |
| `Fraction` | an exact number |
| a word that code compares: a kind, a type, a side, a style | a symbol |
| a text that is written, and a name from the score | a string |
| a named tuple or data class | a record, with `define-object` |
| `Now` | a pair of time and grace time; `now<?`, `now=?` |
| a tuple | a list |
| a dict that does not change | an alist |
| a dict that changes | a hash table |
| a list in which one searches by number | a vector |
| `replace(object, field=...)` | `set-fields` |

Take care with these:

- **`""` and `0` are false in Python and true in Scheme.**  For `if text:`
  write what is meant: `(and text (not (string-null? text)))`.
- **Tables.**  Python finds keys by their value, but objects without `__eq__`
  by identity.  Use `hash-ref` for the first and `hashq-ref` for the second.  A
  record that can lead back to itself must never be a key for `hash-ref`:
  Guile would compare it for ever.
- **The order of a table** is that of adding in Python, and none in Scheme.
  Where the order matters, keep a list beside it.
- **`map` has no fixed order** in Scheme.  Where the procedure changes
  something, such as a number that counts, use `map-in-order` or `for-each`.
- **Sorting** must keep equal things in their order: `stable-sort`, or
  `keyed-sort` for `sorted(..., key=...)`.
- **Regular expressions** know only ASCII in some locales.  Search in what
  `->ascii` returns.  Letters are `[A-Za-z]`; there is no `\w` or `\b`.

### Items

| Python | Scheme |
|---|---|
| `make_item(kind, now, name=value)` | `(build-item kind now 'name value)` |
| `item["name"]` | `(item-ref item 'name)` |
| `item.but(name=value)` | `(item-with item 'name value)` |

A property that is `#f` does not exist.  `items-of`, `items-without` and
`find-item` are as in Python.

### Helpers for what Python has itself

They are in `scm/tools.scm`:

| Python | Scheme |
|---|---|
| `enumerate`, with a list as the result | `enumerate` |
| `groupby` | `runs` |
| `bisect_left`, `bisect_right` | `lower-index`, `upper-index` |
| a `defaultdict(list)` | `collect!`, `collected` |
| the same by identity | `collectq!`, `collectedq` |

### Elements

An element is a list as in SXML, `(note (@ (color "#FF0000")) (chord))`, and
not a call of a function.  A part of it that can be missing is an `(and ...)`,
because `#f` is left out, and a list of elements can stand wherever one can.
`writing/xml.scm` explains it.

### Errors

`attempt` does what `Warnings.attempt` does in Python: an error leaves out one
thing, with a warning.  `try-at` is `State.attempt`, and `try` is the same
without a place in the score.  `with-place` adds the place to an error in a
measure.  Set the environment variable `MUSICXML_DEBUG` to see where an error
is.  Then nothing catches it.

### Style

LilyPond's own rules for Scheme hold: the indentation of Emacs, at most 79
columns, whole words, and named inner procedures where a Python function has
steps.  A comment says what the Python docstring says, with the names of the
arguments as they are in Scheme.

## Loading

Guile loads a module once, but LilyPond forgets all modules after each file on
its command line.  So `musicxml-scheme.ily` puts them back before the next file.
It does this in an expression of its own: Guile looks up `(@ (scm report) ...)`
when it reads an expression, before anything in it is done.

## How to translate a change

1. Change the Python code, and let its tests pass.
2. Find the same procedure here, and change it in the same way.  When only
   the Python code gets simpler by something that Scheme does not have, keep
   what the procedure returns, not how it does it.
3. A new property that LilyPond must report goes into both files with the name
   `report.scm`.  So does a new object whose height is reported.
4. Export the same scores with both versions, and compare the files and the
   warnings.  They must be equal.  In the folder `tests` of the repository,
   `make test` runs all tests with both.

   The tests cover only a part.  Compare also some large scores.
5. Test more than one file on one command line, and the oldest LilyPond for
   which the exporter is made.

To translate everything again, go through the modules in the order in which
they need each other: `tools`, `model`, `beams`, `options`, `warnings`,
`facts`, `report`; then the stages `reading`, `arranging` and `writing`; then
`export`.  An error often is a name that is not imported, and Scheme finds it
only when that line runs.  So export scores with every kind of notation.
