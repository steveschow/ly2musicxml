# The report

`report.scm` runs inside LilyPond and writes what LilyPond knows about a score.
This document explains it for people who know little Scheme.  `ARCHITECTURE.md`
explains the rest of the exporter.  It works with LilyPond 2.24 to 2.26.  The
code is in `src/python/`, and paths of files start there.

- [The one rule](#the-one-rule)
- [Enough Scheme for the tables](#enough-scheme-for-the-tables)
- [What happens in a run](#what-happens-in-a-run)
- [The lines](#the-lines)
- [The values](#the-values)
- [The tables](#the-tables)
- [Why it is done this way](#why-it-is-done-this-way)
- [A new version of LilyPond](#a-new-version-of-lilypond)

All samples are from runs with LilyPond 2.26.0.  `...` stands for what is left
out.  Long lines are broken here; in the report, each line is a complete JSON
object.

The word **object** has two meanings here: a JSON object, and a graphical object
of LilyPond, such as a notehead.  Without "JSON" it is always the second.
`ARCHITECTURE.md` explains the other words of LilyPond: book, context, event and
moment.

## The one rule

The report only reports.  `report.scm` does not know what a fact is for, and it
does not know MusicXML.  Every decision is made in Python.  When the rules of
the exporter change, Python changes.  When LilyPond changes, or when Python
needs another fact, the tables in `report.scm` change.

A few things must be done here, because only LilyPond can do them:

- run a markup command that the score defines, to see what it prints;
- read the short forms of chord diagrams;
- turn the name of a color into numbers;
- calculate the properties of an object.

## Enough Scheme for the tables

- `(f a b)` calls the function `f` with `a` and `b`.
- `;` starts a comment.  `define` gives a name to a value or a function.
- `#t` and `#f` are true and false.  `'()` is the empty list, which LilyPond
  also uses for "not set".
- `Staff` without a quote is a variable.  A quote makes data of what follows:
  `'Staff` is a **symbol**, which is a name, and `'(Staff Voice)` is a list of
  two symbols.  Inside a quoted list no more quotes are needed.
- `'(name . value)` is a **pair**.  A list of pairs is an **alist**, which is a
  small dictionary.
- A backquote is a quote with holes: `` `(a ,b) `` is a list of the symbol `a`
  and the *value* of `b`.  `,@` puts all elements of a list in its place:
  `` `(a ,@b) `` with `b` as `(1 2)` is `(a 1 2)`.
- `(lambda (x) ...)` is a function without a name.  `(cut f <> 1)` is a short
  form of `(lambda (x) (f x 1))`: the `<>` is the hole for the argument.
- `(let ((x 1)) ...)` gives `x` a value inside the parentheses.
- `map` calls a function for each element of a list, and returns the results.
- A name that ends in `!` changes something.  One that ends in `?` answers yes
  or no.

`object-properties` uses these to give many objects the same row:

```scheme
,@(map (cut list <> '(color) '() side)
       '(Script MultiMeasureRestScript CaesuraScript BreathingSign
         StringNumber BendAfter OttavaBracket))
```

This makes one row for each name, such as `(Script (color) () (y-parent))`.
To give another object the same row, add its name to the list.

After a change, run a small score.  Two kinds of mistakes look different:

- An error in Scheme stops LilyPond.  The message first names
  `musicxml.ily`, which loads the file.  Then comes the error: "Unbound
  variable" with the name, or, for a wrong parenthesis, a line of `report.scm`.
  This line can be far after the mistake: when a parenthesis is missing, it is
  the end of the file.  An editor that shows which parentheses belong together
  helps.
- A misspelled name of a property or an object gives **no** message.  The
  property is only missing in the report.  So always look for the new property
  in the report (see "Keep the report" in `ARCHITECTURE.md`).

## What happens in a run

### Start

A score includes `musicxml.ily`.  When the exporter is not there yet,
this file

1. loads `report.scm`;
2. makes the properties `musicxmlInstrument` and `musicxmlSound` known to
   LilyPond, which a score can set for a staff;
3. defines the options, such as `musicxmlBeams`, with their defaults;
4. calls `watch-books!`;
5. adds the engraver `make-reporter` to each kind of score.

`watch-books!` puts functions of our own in the place of three functions of
LilyPond (`replace-function!`).  For the two that process a book, the new
function is made by `exporting-book`.  It calls the original one, and then
exports.  The third one makes the scores inside texts.  It is replaced so that
these scores can be told from the others (`marking-text`).

LilyPond keeps the replaced functions for all files on its command line, but
`report.scm` is loaded again for each file.  `replace-function!` therefore keeps
the original with the new function, so that functions of ours are not put
around each other.

### The engraver

An engraver is an object that LilyPond calls while it goes through the music.
`make-reporter`, at the end of the file, returns one for the context `Score`.
Its parts, in the order in which LilyPond calls them:

- `initialize`, once before the music: writes `score`, and starts to watch for
  new contexts.
- Our listeners, for each new context and each event: write `context`, `set` and
  `event`.
- `process-music`, at each moment after the events: notes which contexts start a
  bar.
- `acknowledgers`, for each new object: keep the object, its context and the
  time.
- `end-acknowledgers`, when an object ends: keep the time.
- `stop-translation-timestep`, at the end of each moment: writes `set` for what
  has changed, and `step`.
- `finalize`, once after the music: writes all objects and `end`.

A **listener** is a function that LilyPond calls when an event of a class comes
to a context.  `welcome!` adds one for each class in `event-classes` to each new
context.

After `finalize`, LilyPond breaks the music into systems and pages.  Then it
calls the function in the `\paper` variable `page-post-process`.  There
`watch-pages!` has put one that writes the line `pages`.  When the score has
such a function of its own, that one is called first.  This step comes also when
LilyPond writes no PDF (`-dno-print-pages`).

### The end of a book

When LilyPond has written the pages, `finish-book!` writes the line `book` and
the lines `prints`.  `export-report!` puts these before the lines of the scores,
saves all as `name.musicxml-report`, starts Python, and deletes the file.  When
LilyPond fails in a book, the scores that are complete by then are still
exported.

`run-exporter` reads what Python prints, prints the warnings, and counts the
files.

## The lines

Each line is a JSON object.  Its key `line` says what it is.  The lines come in
this order:

```
book
prints ...
score, then context, set, event, step ..., then object ..., then end
score ...                               (for each other score)
pages ...                               (for each score that has pages)
```

Contexts, events and objects have numbers.  Each score starts again from 1 and
has one count for all three.  The line of an event comes before the lines that
refer to it.  The line of an object can come later than a reference to it.
The context around the score has a number, but no line.

### book

The fields of `\header`, and which scores there are.  `parts` has the parts of
the book (`\bookpart`), in the same form.

```json
{"line":"book","content":{"header":{"title":"Title",
 "composer":{"$markup":{"command":"italic-markup","types":["markup"],
 "arguments":["Someone"]}}},"parts":[],
 "scores":[{"header":{"piece":"One"},"length":{"$moment":[2,0]},
 "kinds":["layout"]}]}}
```

- `length`: that of the music.  LilyPond does not process a score without
  length.
- `kinds`: the kinds of the output blocks, such as `layout` and `midi`.  An
  empty list means that there is none.

Python needs these to find the titles of each score (`headers_of` in
`facts.py`).

### prints

The markups that a command of the score prints.  Its `number` stands as `prints`
in the markup itself.  Here the score defines a command `\loud`:

```json
{"line":"prints","number":0,
 "markups":[{"$markup":{"command":"line-markup","types":["markup-list"],
 "arguments":[[{"$markup":{"command":"bold-markup","types":["markup"],
 "arguments":["x"]}}]]}}]}
```

### score

The start of a score, with what holds for all of it.

```json
{"line":"score","version":"2.26.0","type":"Score","text":false,
 "options":{"musicxmlBeams":["all","all"],"musicxmlStems":["written","written"],
 ...},"drums":[{"$pair":["acousticbassdrum",{"$pitch":[6,0,-3]}]},...],
 "programs":[...],"bar-lines":[...]}
```

- `type`: the kind of score, such as `ChordGridScore`.
- `text`: whether the score is inside a text.
- `options`: for each option its value and its default.
- `drums`, `programs`, `bar-lines`: tables of LilyPond.  They have the MIDI
  pitch of each drum, the number of each MIDI instrument, and what each bar line
  is at the end and at the start of a system.

### context

A new context.

```json
{"line":"context","number":{"$context":6},"type":"Voice","types":["Voice"],
 "id":"1","parent":{"$context":3},"time":{"$moment":[{"$fraction":[1,4]},0]}}
```

- `type`: its name.  A score can define contexts of its own, so this can be any
  name.
- `types`: those names in `context-types` that LilyPond accepts for it.  For a
  context of the score's own, this tells what it is.
- `id`: the name that the score gives it, as in `\new Voice = "1"`.  LilyPond
  also writes `\new` here for some contexts without a name.
- `parent`: the context around it.

### set

Properties of a context that have changed.  Only those that differ from the last
report are there.  A property that is no longer set has the value `[]`.

```json
{"line":"set","context":{"$context":3},"time":{"$moment":[1,0]},
 "values":{"instrumentName":"Oboe"}}
```

There are three moments at which such a line is written:

- when a context is new: its staff, and what the score says about its place
  above or below another line;
- before an event: what the context has then (`event-context-properties` and
  `event-definitions`);
- at the end of a moment: what the staves have (`staff-properties` and
  `staff-definitions`), what the contexts around them have (`group-properties`),
  and the staff of each other context.

`staff` is no property of LilyPond.  It is the staff in which the context is
now.  It changes when a voice goes to another staff.  A name with a dot, such as
`StaffSymbol.line-count`, is what the context sets for an object.

### event

An event that a context gets.

```json
{"line":"event","number":{"$event":6},"context":[],"time":[],
 "classes":["fingering-event"],"values":{"length":{"$moment":[0,0]},"digit":1}}
{"line":"event","number":{"$event":5},"context":{"$context":4},
 "time":{"$moment":[0,0]},"classes":["note-event","melodic-event",
 "rhythmic-event"],"values":{"articulations":[{"$event":6}],
 "length":{"$moment":[{"$fraction":[1,4]},0]},"duration":{"$duration":[2,0,1]},
 "pitch":{"$pitch":[0,{"$fraction":[1,2]},0]}}}
```

- `classes`: the first one is its own class, the others are more general.
- `values`: all its properties, except those in `silent-event-properties`.
- `context` and `time` are `[]` for an event that was found inside another one
  or as the cause of an object.  Here, event 6 is the fingering in `<cis'-1>`.
  It comes before the note, because it was found while the line of the note was
  being made.

### step

The end of a moment: how LilyPond counts the bars.

```json
{"line":"step","time":{"$moment":[{"$fraction":[1,4]},0]},
 "timings":[{"context":{"$context":1},"starts":false,"currentBarNumber":1,
 "measurePosition":{"$moment":[{"$fraction":[1,4]},0]},
 "measureLength":{"$fraction":[1,2]},"timing":true}]}
```

- `timings`: one for each context that counts bars.  Usually only the score
  does.  When staves have time signatures of their own, each of them can.
- `starts`: whether a bar starts now.
- `timing`: false in a passage without time (`\cadenzaOn`).

### object

An object, reported after the music.

```json
{"line":"object","number":{"$object":49},"name":"Hairpin",
 "context":{"$context":4},"time":{"$moment":[{"$fraction":[1,4]},0]},
 "end":{"$moment":[{"$fraction":[5,12]},0]},"event":{"$event":9},
 "set":{"stencil":{"$procedure":"ly:hairpin::print"}},
 "values":{"grow-direction":1,"circled-tip":false,"y-parent":{"$object":50}}}
```

- `time`: when LilyPond made it.
- `end`: when LilyPond said that it ended.  It is `[]` for most objects without
  a length, and also for some that have one, such as `HorizontalBracket`.
- `event`: the event that caused it, or `[]`.
- `set`: properties as they are set.  A value can be a function; its name is
  then reported, and it is not called.
- `values`: properties that have been calculated, and the other objects to which
  this one leads.

[object-properties](#object-properties) says which properties are in `set` and
in `values`.

An object that LilyPond has removed has no line, but others can still lead to
it.  In Python its `live` is then false.

### end

The end of the music, with the size of the staff and of the page.

```json
{"line":"end","time":{"$moment":[2,0]},"scale":{"$real":"1.7572990175729903"},
 "paper":{"output-scale":{"$real":"1.7572990175729903"},
 "paper-width":{"$real":"119.5015748031496"},...}}
```

`scale` is the space between two lines of the staff, in millimeters.  The
lengths in `paper` are in units of its own `output-scale`.

### pages

What LilyPond knows when it has arranged the pages of a score.

```json
{"line":"pages","score":0,"systems":[{"$moment":[0,0]}],
 "pages":[{"$moment":[0,0]}],
 "heights":[[{"$pair":[{"$object":21},-1776]},
 {"$pair":[{"$object":37},-9467]}]]}
```

- `score`: the place of the score in the report, from 0.  The numbers of objects
  are those of that score.
- `systems`, `pages`: the times at which they start.
- `heights`: for each system a list of pairs, each with an object and its height
  above the origin of the system, in thousandths of the space between two staff
  lines.  The objects are those in `placed-objects`, and each `StaffSymbol`, the
  lines of a staff.  For an object this is the height of its reference point,
  and for a staff that of its top line.  Here the staff is object 21, and the
  dynamic below it object 37.  An object that goes on in another system is there
  again.

### error

Something in a score that could not be reported.  It takes the place of the line
that failed.  `time` and `context` say where it is.  They are `[]` when that is
not known.

```json
{"line":"error","kind":"object","name":"NoteHead",
 "time":{"$moment":[1,0]},"context":{"$context":3},
 "text":"Wrong type argument in position 1 (expecting pair): 5"}
```

## The values

`write-value` writes any value of LilyPond.

| In the report   | Is                                      |
|-----------------|-----------------------------------------|
| `true`, `false` | true and false                          |
| `5`             | a whole number                          |
| `"text"`        | a string, a symbol or a character       |
| `[1, 2]`        | a list; `[]` also stands for "not set"  |
| `{"name": ...}` | several things with names               |

Everything that JSON does not have is a JSON object with one key, which starts
with `$`:

- `{"$fraction":[1,4]}`: an exact fraction.
- `{"$real":"1.7572990175729903"}`: any other number, as text.  It can be
  `+inf.0`.
- `{"$moment":[{"$fraction":[1,4]},0]}`: a time or a length, and its grace time.
- `{"$pitch":[0,{"$fraction":[1,2]},0]}`: the step from C, the alteration in
  whole tones, and the octave.  Octave 0 starts at the middle C; `facts.py` adds
  4, so that it is octave 4 in Python.
- `{"$duration":[3,0,{"$fraction":[2,3]}]}`: a note value: its base-2 logarithm
  (2 is a quarter note, 3 an eighth), the number of dots, and a factor.  This
  one is an eighth note in a triplet.
- `{"$pair":[4,4]}`: a pair that is not a list.
- `{"$context":4}`, `{"$event":5}`, `{"$object":14}`: the number of a context,
  an event or an object.
- `{"$markup":{"command":"bold-markup","types":["markup"],"arguments":["x"]}}`:
  a markup command.  `types` says for each argument whether it is a `markup`, a
  `markup-list` or `other`.
- `{"$music":{"name":"BeamEvent","span-direction":1}}`: music inside a text, as
  in `\rhythm`.
- `{"$table":[["snare",[],false,1],...]}`: a hash table, as its entries.  Their
  order is not fixed.
- `{"$procedure":"ly:slur::print"}`: a function.  The name is empty when it has
  none.
- `{"$other":"#(#f #t #t)"}`: anything else, as LilyPond prints it.

A `$markup` can have more keys: `prints` for a command of the score, and
`placements` and `details` for the short forms of chord diagrams.

**Lists and pairs.**  In Scheme a pair whose second part is a list *is* a list:
`(a . (b c))` and `(a b c)` are the same.  The report cannot tell them apart.
Here is the same property at three stems, with the beams to the left and to the
right:

```json
"beaming":[false,0]
"beaming":[[0],0]
"beaming":{"$pair":[[0],false]}
```

They are the pairs `(#f . (0))`, `((0) . (0))` and `((0) . #f)`.  Python code
that expects a pair must allow for both forms.  `entries` and `lookup` in
`facts.py` do that for alists.

To add a new `$` form, add a case to `special-form` in `report.scm`, before the
more general ones.  There the key has no `$`.  Then add a function to
`_Loader.makers` in `facts.py`, where it has one.

## The tables

The tables are at the top of `report.scm`.

- `options`: the options and their defaults.  Also add the values of a new one
  to `options.py`.
- `header-fields`: the fields of `\header` that are reported.  Write a new one
  in `writing/score.py`.
- `event-classes`: the events to listen to.  For a new one, add a function or a
  warning in `reading/events.py`.  Some classes
  [must not be there](#why-it-is-done-this-way).
- `context-types`: the names that `types` of a context can have.  Also add a new
  one to `CONTEXT_KINDS` in `reading/state.py`.
- `event-context-properties`: properties of a context at each event.  Python
  reads them with `context.get(...)`.
- `staff-properties`: properties of a staff at the end of each moment.  Python
  reads them in the same way.  A setting, such as a clef, also has a row in
  `reading/settings.py`.
- `group-properties`: the same for the contexts around staves.
- `staff-definitions`, `event-definitions`, `line-definitions`: properties that
  a context sets for its objects, as with `\override`.  Python reads them with
  `context.get("Object.property")`.
- `set-properties`: properties of every object, as they are set.  Python reads
  them with `item.settings`.
- `placed-objects`: the objects beside a staff whose heights are reported.
  Python uses the height only when the item has the property `object`; see
  "Heights" in `ARCHITECTURE.md`.
- `object-properties`: more properties, for each kind of object.

### object-properties

A row has the name of the object and up to three lists:

```scheme
(TupletBracket (color) (bracket-visibility) ,side)
```

1. `(color)`: properties that LilyPond may **calculate** now.  In Python they
   are in `item.get(...)`.
2. `(bracket-visibility)`: properties **as they are set**.  In Python they are
   in `item.settings`.
3. `,side`, which is `(y-parent)`: **other objects** to which it leads.  In
   Python use `item.related(...)`.  The names `left` and `right` are the ends of
   a line, `x-parent` and `y-parent` are the parents.  Any other name is a
   property that holds an object or several.

Empty lists at the end of a row can be left out.  An object without a row is
reported too, with the properties in `set-properties`.

Which list is right for a property?

- One that holds an object belongs in the third list.
- For any other, look up the object in LilyPond's Internals Reference.  When it
  lists no function for the property, use the first list.
- When it lists a function, this can need the layout of the page, which does not
  exist yet.  Then use the second list.  Use the first one only when you are
  sure that the function needs only the music, as for the text of a mark.
  LilyPond can crash otherwise.

### An example

Suppose that Python needs the property `staff-padding` of all texts.  That is
one word more in the list `text` at the start of `object-properties`, which the
rows for texts share:

```scheme
(text '(color text font-series font-shape staff-padding))
```

The objects for which the property is set then have it in the report, such as
this `Fingering`:

```json
"values":{"text":"1","staff-padding":{"$real":"0.5"},...}
```

In Python it is `item.get("staff-padding")`.

## Why it is done this way

**The report does not listen to marks inside a note.**  LilyPond keeps a mark
such as `\harmonic` in the property `articulations` of the note.  When anything
listens to its class, LilyPond sends the mark as an event of its own instead,
and the note loses it.  For `c''4\harmonic` the report has now:

```json
... "classes":["note-event",...],"values":{"articulations":[{"$event":6}],...
```

With `harmonic-event` in `event-classes`, `articulations` is gone, and with it
the harmonic in the MusicXML file and in the PDF.  So do not add such a class,
or a general class that includes it, such as `music-event`.  (LilyPond itself
listens to `fingering-event`: a fingering on a single note always comes alone.
It is found as the cause of its object.)

**Calculated values are not stored.**  The usual function `ly:grob-property`
calculates a property and stores the result in the object.  LilyPond would then
use this result later, although it was calculated before the music was broken
into lines, and the PDF could change.  `calculated` therefore calls the function
of the property itself, and stores nothing.  Do not use `ly:grob-property` in
this file.  The one exception is `top-line`: it runs when the pages are
arranged, and nothing can change any more.

**Heights are read after the layout.**  Before that, LilyPond does not know
them.  `system-heights` asks each object for its place in its system.  At a line
break LilyPond makes copies of an object, one for each system, which have no
line in the report.  `ly:grob-original` leads from a copy to the object that has
one.  A place that the score shifts with `extra-offset` is not in the height:
LilyPond applies that only when it draws.

**Some properties are never calculated.**  Whether a bracket is printed, or on
which side a mark stands, can depend on the layout, which does not exist yet.
LilyPond can even crash, for example at the direction of a stem under a beam
between two staves (`stem-direction`).

**Objects are reported at the end, contexts during the music.**  LilyPond can
change or remove an object after it has made it, so its final state is known
only after the music.  With contexts it is the other way around: they end during
the music, for example the voices of `<< ... \\ ... >>`.  A context that has
ended has lost its parents, and LilyPond can crash when it is asked for
something.  So `alive?` comes before every question to a context that may have
ended.  The time always comes from the score (`now`).

**A number is stored before the line is written.**  An event can lead back to
itself.  `number-of` keeps its number first, so that the second visit finds it.

**Commands of the score run at the end.**  To see what a markup command prints,
it must be run.  But a command can count how often it is called, and the PDF
would then change.  `postpone!` keeps the call, and `write-waiting!` makes it
when the pages have been written.  While the command runs, `printed-markups`
puts functions of its own in the place of some of LilyPond's.  They note each
markup that is printed, and keep errors and warnings away.

**Types are found by asking.**  LilyPond cannot say from which context
another one is derived.  But it can answer whether a context counts as a
`Staff`, and so on for each name in `context-types`.

**Errors never harm the pages.**  `guarded` turns an error at one event or
object into a line `error`.  `or-warn` turns an error at the end of a score or
book, or in `watch-pages!`, into a warning.  Python runs after the pages have
been written.

**Functions stand at the top level.**  `write-value` and the functions around it
run for every value.  They do not define functions with a name inside: Guile,
LilyPond's Scheme, keeps a table of all of them, which would make long scores
slow.

## A new version of LilyPond

Python knows LilyPond only by the names in the report.  So nearly all problems
with a new version come from a name that has changed or is new.

1. **Run the tests** with the old and the new version:

   ```sh
   cd tests
   make test LILYPOND=/path/to/lilypond
   ```

2. **Compare the names.**  Save this as `names.ly`, and run it with both
   versions, for example `lilypond names.ly | sort -u > names-new.txt`.

   ```lilypond
   \version "2.24.0"
   #(define (print-names kind names)
      (for-each (lambda (name) (format #t "~a ~a\n" kind name)) names))
   #(print-names "object" (map car all-grob-descriptions))
   #(print-names "property" all-translation-properties)
   #(print-names "context" (map car (ly:output-description $defaultlayout)))
   #(for-each (lambda (entry)
                (print-names "class" (or (assq-ref (cdr entry) 'types) '())))
              music-descriptions)
   ```

   Compare the two files with `diff`.  Between 2.26.0 and 2.27.6 it shows, among
   others:

   ```
   > class beam-break-event
   < class pes-or-flexa-event
   > object TempoMark
   < property stanza
   ```

3. **Look at each difference.**
   - A new object that is printed gives the warning "... is not exported".  Give
     it a row in `ROWS`, or add it to `SILENT` in `reading/objects.py`.
   - A new event class gives **no** warning of its own, because nobody listens
     to it.  Add it to `event-classes`, and to a table or to `UNREAD_EVENTS` in
     `reading/events.py`.  First read
     [why some classes must not be there](#why-it-is-done-this-way).
   - A new type of context belongs in `context-types` and `CONTEXT_KINDS`.  A
     new kind of score also belongs in the list at the end of
     `musicxml.ily`.
   - For a name that has gone, search for it in `report.scm` and in `musicxml/`,
     and find the new one in the list of changes of that version.

4. **Compare the reports** of a few scores from both versions.  They are the
   quickest way to see a change in the form of a value.  For example, 2.24 has
   the length of a bar as `{"$moment":[{"$fraction":[1,2]},0]}`, and 2.26 as
   `{"$fraction":[1,2]}`.  Python accepts both (`as_length` in
   `reading/measures.py`).

5. **Check the functions that are not public.**  LilyPond may change these
   without notice.  In `report.scm` they stand after `@@ (lily)`:

   - `get-current-suffix` and `get-current-filename`, in `book-file-name`;
   - `fret-parse-definition-string` and `fret-parse-terse-definition-string`,
     in `diagram-fields`;
   - `instrument-names-alist` and `bar-glyph-alist`, in `write-score-line!`.

   The same holds for the functions that `watch-books!` and `printed-markups`
   replace: `ly:book-process`, `ly:book-process-to-systems`,
   `ly:score-embedded-format`, `interpret-markup`, `interpret-markup-list`,
   `ly:error` and `ly:warning`.

6. **Keep the old version working.**  Ask for the name, and not for the number
   of the version.  Search for `2.24` in `report.scm` to see how it is done, for
   example `timeSignature` in `staff-properties`.
