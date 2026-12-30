# How the exporter works

This document explains the code to people who change it.  The part of the
program that runs inside LilyPond has a document of its own, `REPORT.md`.

The code is in `src/python/`, and paths of files start there.  The exporter
works with LilyPond 2.24 to 2.26.

- [Overview](#overview)
- [One bar through the program](#one-bar-through-the-program)
- [The stages](#the-stages)
- [The model](#the-model)
- [Reading](#reading)
- [Arranging](#arranging)
- [Writing](#writing)
- [Errors and warnings](#errors-and-warnings)
- [Where do I change ...](#where-do-i-change-)
- [Example: a new line](#example-a-new-line)
- [Debugging](#debugging)
- [Tests](#tests)

## Overview

The exporter has two programs.  A Scheme file, `report.scm`, runs inside
LilyPond.  It writes down what LilyPond knows about a score, and decides
nothing.  A Python program reads this report and writes the MusicXML file.
The Python program uses only the standard library.

```
score.ly, which includes musicxml.ily
   |
   |  LilyPond, with report.scm
   v
score.musicxml-report      one JSON object on each line
   |
   |  export.py, which calls musicxml/export.py
   v
facts.load                 ScoreReport: contexts, events, objects
   |
reading.read_score         Score: parts, staves, voices, chords, items
   |
arranging.arrange          ArrangedScore: measures with entries in order
   |
writing.score_element      Element: the XML elements
writing.document_text      text
   |
   v
score.musicxml
```

Most of the report is written while LilyPond goes through the music.  The
heights of texts, dynamics and the like come later, when LilyPond has arranged
the pages.

LilyPond starts Python itself, after it has made the pages of a book.  Python
answers with lines that start with `warning ` or `count `.  LilyPond counts the
files and prints the warnings.  The report is deleted after that.

Five words of LilyPond occur everywhere:

- A **book** is everything that goes into one PDF.  It can have several scores.
  Each book has one report, and each score a MusicXML file.
- A **context** is a staff, a voice, a line of lyrics and so on.  It has
  properties that can change during the music.
- An **event** is something in the music: a note, a slur that starts, a `\p`.
  LilyPond sends it to a context.
- An **object** is a graphical object, such as a notehead or a slur.  LilyPond
  calls it a grob.  Most objects have an event that caused them.
- A **moment** is a time at which something happens.

## One bar through the program

This is the file `slur.ly`:

```lilypond
\version "2.24.0"
\include "musicxml.ily"

\score {
  { \time 2/4 c'4( d'8\p) r }
}
```

We follow the slur and the dynamic.  All samples are from a run with LilyPond
2.26.0.  Long lines of the report are broken here; in the file, each JSON object
is on one line.

### 1. The report

LilyPond sends the note C and the start of the slur to the voice.  The voice is
context 4:

```json
{"line":"event","number":{"$event":5},"context":{"$context":4},
 "time":{"$moment":[0,0]},"classes":["note-event","melodic-event",
 "rhythmic-event"],"values":{"length":{"$moment":[{"$fraction":[1,4]},0]},
 "duration":{"$duration":[2,0,1]},"pitch":{"$pitch":[0,0,0]}}}
{"line":"event","number":{"$event":6},"context":{"$context":4},
 "time":{"$moment":[0,0]},"classes":["slur-event","span-event"],
 "values":{"length":{"$moment":[0,0]},"span-direction":-1}}
```

A quarter note later come the note D, the dynamic (event 8) and the end of the
slur.  After the music, the objects are reported.  These are the slur, the two
columns of notes at its ends, the dynamic, and the line of dynamics in which it
stands:

```json
{"line":"object","number":{"$object":14},"name":"Slur","context":{"$context":4},
 "time":{"$moment":[0,0]},"end":{"$moment":[{"$fraction":[3,8]},0]},
 "event":{"$event":6},"set":{"stencil":{"$procedure":"ly:slur::print"},
 "direction":{"$procedure":"ly:slur::calc-direction"}},
 "values":{"left":{"$object":15},"right":{"$object":16},
 "y-parent":{"$object":17}}}
{"line":"object","number":{"$object":15},"name":"NoteColumn",
 "context":{"$context":4},"time":{"$moment":[0,0]},"end":[],
 "event":{"$event":5},"set":{},"values":{"note-heads":[{"$object":13}]}}
{"line":"object","number":{"$object":37},"name":"DynamicText",
 "context":{"$context":4},"time":{"$moment":[{"$fraction":[1,4]},0]},"end":[],
 "event":{"$event":8},
 "set":{"stencil":{"$procedure":"ly:text-interface::print"},
 "direction":{"$procedure":"ly:script-interface::calc-direction"}},
 "values":{"text":"p","font-series":"bold","font-shape":"italic",
 "y-parent":{"$object":38}}}
{"line":"object","number":{"$object":38},"name":"DynamicLineSpanner",
 "context":{"$context":4},"time":{"$moment":[{"$fraction":[1,4]},0]},"end":[],
 "event":{"$event":8},"set":{"direction":-1,"side-axis":1},"values":{}}
{"line":"object","number":{"$object":16},"name":"NoteColumn",
 "context":{"$context":4},"time":{"$moment":[{"$fraction":[1,4]},0]},"end":[],
 "event":{"$event":7},"set":{},"values":{"note-heads":[{"$object":36}]}}
```

When LilyPond has arranged the page, it knows how high everything stands.  The
last line of the report has this for the dynamic, object 37, and for the lines
of the staff, object 21:

```json
{"line":"pages","score":0,"systems":[{"$moment":[0,0]}],
 "pages":[{"$moment":[0,0]}],
 "heights":[[{"$pair":[{"$object":21},-1776]},
 {"$pair":[{"$object":37},-9467]}]]}
```

### 2. The model

`facts.load` turns the numbers into references.  `reading` then makes chords of
the note events, and items of the objects.  This is the voice, printed with the
script in [Debugging](#debugging):

```
voice items:
  dynamic  1/4  {'text': [Piece('dynamic', 'p', {'bold', 'italic'})],
                 'side': 'below', 'height': Fraction(-769, 10)}
chords:
  notes  0    Written(log=2, dots=0)  C4  slur {'type': 'start', 'span': 1}
  notes  1/4  Written(log=3, dots=0)  D4  slur {'type': 'stop', 'span': 1}
  rest   3/8  Written(log=3, dots=0)      rest {}
```

(Shortened by hand: the script prints the full names of all fields.  Each note
also has an item `notehead` without properties, and the staff has a `bar-line`.)

- The slur has become two items with the same span, one at each chord.
  `line_objects.add_slur` found the chords through the objects `left` and
  `right`.
- The dynamic is one item of the voice, with a time.  Its side is that of the
  line of dynamics in which it stands, object 38 (`object_side` in `state.py`).
- Its height is -9467 - -1776 = -7691, in thousandths of the space between two
  lines.  In tenths, rounded to one decimal, that is -76.9 (`Heights` in
  `finish.py`).
- The model has no measure numbers at the notes, no voice numbers and nothing
  from MusicXML.

### 3. The arranged measure

`arranging` gives each thing a position: layer, offset in the measure, grace
time and rank.  Sorting by position gives the order of the file:

```
layer   offset  grace  rank  voice  content
(0, 0)  0       -1000  1     -      Setting key
(0, 0)  0       -1000  1     -      Setting meter
(0, 0)  0       -1000  1     -      Setting clef
(3, 1)  0       0      5     1      ChordPiece C4, slur start
(3, 1)  1/4     0      2     -      Item dynamic
(3, 1)  1/4     0      5     1      ChordPiece D4, slur stop
(3, 1)  3/8     0      5     1      ChordPiece rest
(5, 0)  1/2     0      2     -      Item bar-line
```

`(3, 1)` is the layer of voice 1.  The dynamic stands in it before the note,
because its rank 2 is lower than the rank 5 of a note.  The grace time -1000
puts a setting before all grace notes.

### 4. The XML

`writing` goes through the entries.  This is the result from the first note to
the second one:

```xml
      <note>
        <pitch>
          <step>C</step>
          <octave>4</octave>
        </pitch>
        <duration>2</duration>
        <voice>1</voice>
        <type>quarter</type>
        <notations>
          <slur type="start" number="1"/>
        </notations>
      </note>
      <direction placement="below">
        <direction-type>
          <dynamics default-y="-76.9">
            <p/>
          </dynamics>
        </direction-type>
      </direction>
      <note>
        <pitch>
          <step>D</step>
          <octave>4</octave>
        </pitch>
        <duration>1</duration>
        <voice>1</voice>
        <type>eighth</type>
        <notations>
          <slur type="stop" number="1"/>
        </notations>
      </note>
```

The number of the slur is made here, from its span.  The ordinary bar line at
the end of the measure is not written.

## The stages

`score_text` in `musicxml/export.py` calls one stage after the other.

| Stage        | Takes           | Gives           |
|--------------|-----------------|-----------------|
| `report.scm` | LilyPond's data | the report      |
| `facts`      | the report      | `ScoreReport`   |
| `reading`    | `ScoreReport`   | `Score`         |
| `arranging`  | `Score`         | `ArrangedScore` |
| `writing`    | `ArrangedScore` | XML text        |

Each stage has its limits:

- `report.scm` decides nothing, and does not change what LilyPond prints.
- `facts` does not interpret: it only builds objects and links.
- `reading` does not know the structure of MusicXML: measures as lists, numbers
  of voices, names of elements.
- `arranging` does not know LilyPond's contexts, events and objects.  It makes
  no elements, and does not change the model.
- `writing` does not look for facts, and does not change the order in the
  measures.

Some names cross these borders on purpose.  The model keeps LilyPond's own names
where they are the clearest ones: those of articulations (`staccato`), bar lines
(`|.`) and styles of noteheads.  `writing` has the tables that translate them.
In the model, symbols in texts already have the names of the SMuFL standard for
music fonts, and colors the form of MusicXML.

`export.py` also does what stands between the stages.  It reads the options,
leaves out scores that have no file, and chooses the breaks (`chosen_breaks`).

## The model

The classes are in `musicxml/model.py`.  `reading` makes them, and the other two
stages use them.

```
Score
 |- parts: Part            name, short name, instrument
 |   |- staves: Staff
 |       |- settings: Setting       clef, key, meter, transposition, form
 |       |- items: Item             what belongs to the staff
 |       |- voices: Voice
 |           |- items: Item         what belongs to the voice
 |           |- chords: Chord       notes, rest or bar-rest
 |               |- items: Item     what belongs to the chord
 |               |- notes: Note     pitch, instrument
 |                   |- items: Item what belongs to the note
 |- groups: Group          brackets around parts
 |- measures: Measure      start, end, number, pickup
 |- items: Item            tempos, marks, endings and breaks
 |- titles, staff_height, page_size
```

- **Time.**  All times are in whole notes from the start of the score, as `int`
  or `Fraction`.  `Now` is a time with a grace time, which is negative for grace
  notes.  A `Now` can be compared with `<`.
- **Item.**  An `Item` is anything that is not a note, a rest or a setting.
  `kind` says what it is.  Its properties are a dictionary, and
  `item["name"]` returns `None` for one that is not set.  `make_item` and
  `Item.but` leave out properties that are `None` or `False`.  An item of a
  voice, a staff or the score has a time, `now`.  For an item of a note or chord
  `now` is `None`, except at the end of a trill line.
- **Height.**  An item beside a staff, such as a text, a tempo or the start of a
  hairpin, has the property `height`: how far it is above the top line of its
  staff, in tenths of the space between two lines.  It is negative below that
  line, and missing when LilyPond has made no pages.
- **Owner.**  Each item is in one list only: that of a note, chord, voice, staff
  or score.
- **Span.**  A line is two items with the same number in their property `span`.
  One has the type `start`, the other `stop`.  `State.add_span` makes both.
  Ties use the name `pair` instead of `span`, and get no number in the file.
  The chords under one beam have the same `group`.
- **Chord.**  Its `duration` is how long it sounds, `written` is its note value,
  and `ratio` is the product of the tuplets around it.  A chord can cross a bar
  line in the model.
- **Identity.**  Two notes can have the same content.  The classes with
  `eq=False` are therefore compared by identity, and can be keys of a
  dictionary.

## Reading

### Modules

In the folder `reading/`:

| Module             | What it does                                            |
|--------------------|---------------------------------------------------------|
| `build.py`         | replays the history; calls all the others in order      |
| `state.py`         | `State`, sources and places: what belongs where         |
| `events.py`        | the table from events to notes, rests and places        |
| `objects.py`       | the table from objects to items                         |
| `note_objects.py`  | noteheads, accidentals, rests, stems, beams             |
| `mark_objects.py`  | articulations, fingerings, breaths, texts, dynamics     |
| `line_objects.py`  | ties, slurs, bends, arpeggios, hairpins, trills         |
| `score_objects.py` | bar lines, marks of the score, signs before a system    |
| `helpers.py`       | small functions that the modules for objects share      |
| `tuplets.py`       | tuplets, and tremolos between two notes                 |
| `settings.py`      | clefs, keys, time signatures, lines of a staff          |
| `measures.py`      | where measures start                                    |
| `structure.py`     | parts, groups, names, the order of staves and lines     |
| `lines.py`         | lyrics, chord names, chord diagrams, figured bass       |
| `text.py`          | texts: from markup commands to pieces                   |
| `frets.py`         | chord diagrams                                          |
| `repeats.py`       | percent repeats: copies the notes                       |
| `titles.py`        | the fields of `\header`                                 |
| `finish.py`        | the finished `Score`: joins notes, heights, endings     |

In the folder `musicxml/` itself:

| Module        | What it does                                               |
|---------------|------------------------------------------------------------|
| `facts.py`    | loads the report                                           |
| `beams.py`    | the levels of a beam at each note; `arranging` uses it too |
| `options.py`  | the values that an option can have                         |
| `warnings.py` | gives each warning once, and guards functions              |

### The order

`read_score` in `build.py` shows the whole order, and says why it is so:

1. `Builder.replay` goes through the lines `context`, `set`, `event` and `step`
   as they happened.  This gives staves, voices, measures, settings, and all
   notes and rests.  A context has at each moment the values that it had in
   LilyPond at that time.
2. `attach_lines` puts the staves in order, and finds the staff of each line of
   lyrics, dynamics and so on.
3. `State.place_objects` finds the place of each object, and `read_objects`
   makes items of the objects.
4. Tuplets, octave lines and pedals get their items.
5. `copy_repeats` writes out the percent repeats.
6. `read_lines` reads lyrics, chord names, diagrams and figures.
7. `finish_score` makes the `Score`.

### Events and objects

Why does the program read both?  An event says what the music means, and it is
there for every note.  An object says whether and how LilyPond prints it: its
side, its color, its text.  So notes and rests come from events, and nearly all
marks from objects.  For a mark, the event only keeps a `Place`: the voice, the
time and the note.  The object finds its place through its event
(`State.place_objects`).

### Asking for a fact

Contexts, events and objects have the same methods: `get("name")` returns any
property, and `text`, `number` and `items` return only a text, a number or a
list.  For an object, `related("name")` returns the objects to which a property
leads, and `settings` has the properties as they are set (see `REPORT.md`).

A property that is not in the report gives the default, without any warning.  So
when a value is always the default, look in the report first: the name can be
misspelled, or missing in the tables of `report.scm`.

### Tables with rows

`ROWS` in `objects.py` has a row for each kind of object that becomes an item:

```python
"DynamicText": Row("voice", "drop", read_dynamic),
```

- `owner` says to what the item belongs: `note`, `chord`, `voice`, `staff` or
  `score`.  With `line` the reader returns a `Line`, and `read_object` makes the
  span in the voice.  With `self` the reader adds all items itself.
- `unprinted` says what to do with an object that LilyPond does not print:
  leave it out (`drop`), mark the owner as hidden (`mark`), or read it anyway
  (`keep`).
- `read` is the function.  It gets the `State` and the object, and returns a
  list of items.

`read_object` does what all rows need: it finds the owner, and adds the color,
the time, the number for the span and the object itself, for its height.  A
reader for an ordinary mark has one or two lines.

Several readers differ only in a name or a property.  They are made by a
function that returns a function, such as `text_reader("pluck")` or
`line_reader(...)`.

`VOICE_EVENTS` and `SCORE_EVENTS` in `events.py` are the tables for events.
`SETTINGS` in `settings.py` is the one for clefs, keys and so on, and `COMMANDS`
in `text.py` is the one for markup commands.

### Sources and places

`StaffSource` and `VoiceSource` in `state.py` keep a LilyPond context together
with the `Staff` or `Voice` that is made of it.  They also have tables for quick
searches, such as the chords at a time.  `State.chord_at` answers the question
"to which note does this belong?".  A voice can go to another staff, so ask
`State.staff_at` for its staff at a time.

### Heights

LilyPond decides where a text or a dynamic stands, and the exporter takes the
height from there.  It calculates none itself.  Only titles are different: they
have calculated places.

1. `watch-pages!` in `report.scm` reports the heights of the objects in its
   table `placed-objects`, and that of the top line of each staff.  Both are
   above the origin of the system.
2. The reader puts the object in the item, as the property `object`.  Octave
   lines and pedals are made from events; `StaffLines` in `events.py` finds
   their objects by staff and time (`PRINTED_LINES`).
3. `Heights` in `finish.py` replaces `object` by `height`.  It subtracts the top
   line of the staff to which the item belongs.  For an item of the score this
   is the first staff, or the highest one of the system when that is not there.
   A line that goes on in another system has the height of its first piece.
4. `arranging` uses the height for the order
   [at one place](#the-order-of-directions-at-one-place), and
   `writing/directions.py` writes it as `default-y`.

After step 3, nothing in the model leads to LilyPond's objects.

### Texts

`read_markup` in `text.py` turns a text into a list of `Piece`: words, a symbol,
a dynamic sign, notes and so on.  Each markup command has an action in
`COMMANDS`.  A command without one prints its texts, and one without texts is a
graphic that is not exported.  For a command that the score defines itself, the
report has the markups that it prints.  After that, `text_pieces` joins words of
one style and finds metronome marks ("note = 120").

## Arranging

### Modules

In the folder `arranging/`:

| Module           | What it does                                              |
|------------------|-----------------------------------------------------------|
| `arrange.py`     | goes through the parts, and calls the others              |
| `places.py`      | `Places`, layers and ranks: the order in a measure        |
| `pieces.py`      | divides notes, and gives each piece its items             |
| `voices.py`      | the order and the numbers of the voices                   |
| `items.py`       | items that voices share, and items that become one        |
| `staves.py`      | puts the notes, items and figures of the staves in place  |
| `settings.py`    | puts clefs, keys and other settings in place              |
| `bars.py`        | divides measures; bar lines, endings and breaks           |
| `instruments.py` | the instruments of a part, and changes between them       |
| `jumps.py`       | what a segno, a coda or "D.S." means for playback         |

### Layers and places

A MusicXML measure is one list.  All notes of voice 1 come first, then
`<backup>` goes back, then come those of voice 2.  Such a run is a **layer**.
The constants and functions at the top of `places.py` are the layers in their
order:

| Layer               | Holds                                            |
|---------------------|--------------------------------------------------|
| `START`             | what stands at the start of the measure          |
| `BAR`               | bar lines inside the measure                     |
| `staff_layer(n)`    | what belongs to a staff and to no voice          |
| `voice_layer(n)`    | the notes of a voice, and what stands among them |
| `SCORE`             | items of the score, such as tempos               |
| `END`               | the bar line at the end                          |

`Places.put` makes an `Entry` with a `Position`: layer, offset, grace time and
rank.  `Places.arranged` sorts the entries.  So the order of two things is
decided by their positions, and not by the order in which the code puts them.
Only things with equal positions stay in the order of the calls.

The rank decides between things at the same time in a layer.  The order is: ends
of lines (0), settings (1), all other items (2), changes of instrument (3),
figures (4), notes and rests (5).

### The order of directions at one place

Several directions can have the same position, such as two texts above one note.
`stack` in `places.py` puts those that are on the same side of the same staff in
the order from the staff outward: above the staff the lowest `height` first,
below it the highest.  Those without a height keep their order.  See
[Heights](#heights).

### Divided notes

LilyPond can have a note that crosses a bar line, or whose length needs two note
values.  `chord_pieces` divides it into a list of `ChordPiece`.  `is_at_piece`
decides at which piece an item is written:

- at every piece: the kinds in `EVERY_PIECE`;
- at the last piece: the kinds in `LAST_PIECE`, the marks in `ENDING_MARKS`, the
  stop of a line, and the start of a line in `LEAVING_LINES`;
- at the first piece: everything else, also the stop of a line in
  `LEAVING_LINES`.

The function has a few more special cases, such as trills.  The ties between the
pieces are made in `writing` (`NoteWriter.ties`).

A measure with a repeat sign, an ending or a break inside is divided too, by
`written_measures` in `bars.py`.

### Items that voices share

In LilyPond every voice can have its own `\p`, and often two voices have the
same one.  `ItemSharing` in `items.py` writes equal items at one time once for
the staff.  An item gets a voice number only when another voice has a different
item of the same kind at that time, or among cue notes.  In a part with drums it
gets none.

## Writing

### Modules

In the folder `writing/`:

| Module          | What it does                                               |
|-----------------|------------------------------------------------------------|
| `score.py`      | the whole file: titles, options, the list of parts         |
| `parts.py`      | parts, measures, `<backup>` and `<forward>`                |
| `attributes.py` | `<attributes>`: keys, meters, clefs and so on              |
| `notes.py`      | `<note>`                                                   |
| `notations.py`  | `<notations>`, with the tables `MARKS` and `NOTATIONS`     |
| `directions.py` | `<direction>`, with the tables `TEXTS` and `LINES`         |
| `spans.py`      | the numbers of lines                                       |
| `harmony.py`    | chord symbols, chord diagrams, figured bass                |
| `bars.py`       | `<barline>`                                                |
| `pitches.py`    | names of pitches, accidentals and note values              |
| `xml.py`        | `element` and the text of the file                         |

### Elements

`element("bend", child, color="#FF0000")` makes an element.  Content and
attributes that are `None` or `False` are left out, and so is content that is an
empty text.  An attribute that is `True` is written as `yes`.  A `_` in the name
of an attribute becomes a hyphen.

So a call can list everything that an element may have, in the order that the
MusicXML schema demands.  This argument, for example, adds a child only when the
part is an ensemble:

```python
part.ensemble and element("ensemble")
```

Take care with 0: it is written.  Where 0 is a possible value, test
`is not None`.

### Measures

`PartWriter.measure_element` takes the entries in their order.  Entries with the
same layer form a group, and `layer_elements` writes it.  `move` adds
`<backup>` or `<forward>` where the time does not fit.  Times become whole
numbers with the divisions that `find_divisions` has found for the whole score.

### Numbers of lines

MusicXML numbers lines that are open at the same time, up to 16.  `SpanNumbers`
goes once through the entries of a part, in the order of the file.  It gives
each span the lowest number that is free.  Kinds that are the same element must
share their numbers; `pool_of` says which ones do.

## Errors and warnings

`Warnings` in `warnings.py` is made once for each score.  `warn(text)` gives a
warning, but the same text only once.

`attempt(failure, process, *arguments)` calls a function and turns an error into
a warning.  `export.py` calls `score_text` with it.

`State.attempt` does the same for one event, object, setting, title, name or
line without a staff.  So a mistake in one reader leaves out one mark, and the
rest of the score is still exported.  After an error anywhere else, the score
has no file, but the other scores do.

The warning for an error names the bar and the part, if they are known.  While
the score is read, the names of the parts are not known yet.  So
`State.attempt` keeps each error in `State.failures`, and `warn_of_failures` in
`structure.py` gives the warnings when the reading stage ends, also when it
fails.  The errors that `report.scm` has noted are given with them.  In the
writing stage, `PartWriter.part_element` adds the place to an error in a
measure.

There are three kinds of warnings for things that are not exported:

- `UNREAD_EVENTS` and `UNREAD_IN_LINES` in `events.py` list events.
- `warn_unread` in `objects.py` warns of each printed object that is in none of
  the lists `ROWS`, `READ_ELSEWHERE` and `SILENT`.
- The readers warn of details that they cannot export.

## Where do I change ...

When an element is wrong, search for its name in `writing`: there you see from
which kind of item it is made.  Then search for the name of that kind, such as
`"hairpin"`, in `reading` and `arranging`.

Marks and lines:

- **Another element for an articulation:** `MARKS` or `FERMATAS` in
  `writing/notations.py`.  A name that is in neither is written as text, in
  `<other-articulation>` or a similar element.
- **Another mark on a note:**
  1. `ROWS` in `reading/objects.py`, with a reader.
  2. A row in `object-properties` in `report.scm`, with `color` and all other
     properties that the reader needs.  Without it, they are `None`.
  3. `NOTATIONS` in `writing/notations.py`.
  4. When its event is in `UNREAD_EVENTS` in `reading/events.py`, move it to
     `PLACE_EVENTS`.  When it is in neither, first read in `REPORT.md` why some
     classes must not be added.
  5. `EVERY_PIECE` or `LAST_PIECE` in `arranging/pieces.py`, when it does not
     belong to the first piece of a divided note.
- **Another line between notes:** the same, with `line_reader` in
  `reading/line_objects.py`.
- **Which things have a height (`default-y`):** `placed-objects` in
  `report.scm`.  The item must have the property `object`, which `read_object`
  adds.
- **A wrong height:** `system-heights` in `report.scm`, and `Heights` in
  `reading/finish.py`.
- **The speed of a tempo (`<sound tempo>`):** `read_tempo_mark` in
  `reading/score_objects.py`.  `text_speed` finds one that is only in the text.
- **Another line above or below a staff:** see the
  [example](#example-a-new-line).
- **Another text:** `ROWS`, with `read_text` or `mark_reader`, and a row in
  `object-properties` that has the properties in `text`.
- **Another property of something that is exported,** such as a size:
  1. `object-properties` in `report.scm`.
  2. The reader in the row of `ROWS`: put it in the item as a property.
  3. The function in `writing` that makes the element for this kind of item.
- **The side (`placement`) of something:** `object_side` in `reading/state.py`.
- **A mark is at the wrong note:** `State.chord_at` and `State.place_objects`.

Texts and symbols:

- **A markup command:** `COMMANDS` or `COMMAND_GROUPS` in `reading/text.py`.
- **A glyph in a text:** `GLYPH_SYMBOLS` in `reading/text.py`.
- **A dynamic with an element of its own:** `DYNAMICS` in
  `writing/directions.py`.
- **A clef:** `CLEF_SIGNS` in `reading/settings.py`, and `CLEF_HEIGHTS` in
  `writing/notes.py`.
- **A notehead:** `NOTEHEADS` in `writing/notes.py`.
- **A bar line:** `BAR_STYLES` in `writing/bars.py`.
- **The kind of a chord symbol:** `KINDS` in `writing/harmony.py`.
- **"D.C.", "Fine" and other words for jumps:** `MEANINGS` in
  `arranging/jumps.py`.
- **A title:** `header-fields` in `report.scm`, and `writing/score.py`.

Notes, measures and parts:

- **A wrong note value:** `arranging/pieces.py`.
- **A tie between the pieces of a note:** `NoteWriter.ties` in
  `writing/notes.py`.
- **Something is in the wrong order in a measure:** the ranks and layers in
  `arranging/places.py`, and the calls of `put`.  For directions above each
  other it is `stack`.
- **Something is written twice, or only once:** `ItemSharing` in
  `arranging/items.py`.
- **Wrong voice numbers:** `arranging/voices.py`.
- **Wrong measures:** `MeasureReader` in `reading/measures.py`.
- **Wrong parts, groups or names:** `reading/structure.py`.

The report and the options:

- **A fact is not in the report:** the tables of `report.scm`, see `REPORT.md`.
- **A new option:** `options` in `report.scm`, `ALLOWED` in `options.py`, and
  the place where it is used.
- **A kind of context that LilyPond has added:** `context-types` in
  `report.scm`, and `CONTEXT_KINDS` in `reading/state.py`.

## Example: a new line

LilyPond can print a bracket under a group of notes, with `\startGroup` and
`\stopGroup`.  The exporter leaves it out, and warns:

```
warning: musicxml: note-grouping-event is not exported
```

This example exports it as `<bracket>`.  The code of all steps has been run, and
the file is valid MusicXML.  The test score is:

```lilypond
\version "2.24.0"
\include "musicxml.ily"

\score {
  { c'4\startGroup d' e'\stopGroup f' }
  \layout { \context { \Voice \consists Horizontal_bracket_engraver } }
}
```

**Step 1: the test.**  Decide what the exporter must write, and add a test with
the result that you expect.

**Step 2: look at the report.**  Keep the report (see [Debugging](#debugging))
and search for the object:

```json
{"line":"object","number":{"$object":14},"name":"HorizontalBracket",
 "context":{"$context":4},"time":{"$moment":[0,0]},"end":[],
 "event":{"$event":6},
 "set":{"stencil":{"$procedure":"ly:horizontal-bracket::print"},"direction":-1,
 "side-axis":1},"values":{}}
```

It has a direction, but its ends are missing: `end` is empty, because LilyPond
does not say when this object ends.  So the owner `line` cannot be used.  The
bracket has a note column at each end, and these have a time.

**Step 3: report the ends.**  Add a row to `object-properties` in `report.scm`:

```scheme
(HorizontalBracket (color) () (left right y-parent))
```

Now the values are `{"left":{"$object":15},"right":{"$object":16},...}`.  The
event class `note-grouping-event` is already in `event-classes`.  Also add
`HorizontalBracket` to `placed-objects`, so that its height is reported.

**Step 4: read the event.**  In `reading/events.py`, take
`"note-grouping-event"` out of `UNREAD_EVENTS`, and add it to `PLACE_EVENTS`.
The object can then find its voice through its event.

**Step 5: read the object.**  Add a reader to `reading/line_objects.py`.  You
choose the name for the new kind of item; here it is `group-bracket`:

```python
def add_group_bracket(state, bracket):
    """Adds both ends of the bracket at a group of notes to their voice."""
    voice = state.places[bracket].source.voice
    left = end_of(bracket, "left")
    right = end_of(bracket, "right")

    if left is None or right is None:
        state.warn("a HorizontalBracket without both ends is not exported")
        return

    side = object_side(bracket)
    shared = {"color": object_color(bracket),
              "hook": "down" if side == "above" else "up"}
    state.add_span("group-bracket", voice, voice, shared,
                   {"side": side, "object": bracket},
                   start_now=left.now, stop_now=right.now)
```

In `reading/objects.py`, import it and add a row to `ROWS`:

```python
"HorizontalBracket": Row("self", "drop", add_group_bracket),
```

LilyPond also makes an object for a text at the bracket, even without a text.
Add its name, `HorizontalBracketText`, to `SILENT`.

**Step 6: arranging.**  There is nothing to do.  Items of a voice are placed by
their time, and lines end before others start.

**Step 7: write the element.**  Add a function to `writing/directions.py`:

```python
def group_bracket_types(item, number):
    """Returns the types for an end of the bracket of a group of notes."""
    return [[element("bracket", type=item["type"], number=number,
                     line_end=item["hook"], line_type="solid",
                     color=item["color"])]]
```

Add `"group-bracket": group_bracket_types` to `LINES`.

**Step 8: the numbers.**  The item for a text with a line is also written as
`<bracket>`.  Both kinds must share their numbers, so add this to `pool_of` in
`writing/spans.py`:

```python
    if item.kind == "group-bracket":
        return "bracket"
```

The first end is now:

```xml
      <direction placement="below">
        <direction-type>
          <bracket type="start" number="1" line-end="up" line-type="solid"
                   default-y="-69.7"/>
        </direction-type>
      </direction>
```

**Step 9: test.**  Run all tests, and compare the files of other scores with
those from before.

A line that ends when LilyPond says so, such as a hairpin, needs less.  Its row
has the owner `line`, and its reader returns a `Line`; see `read_hairpin`.  A
slur or something else between notes is made with `line_reader`, and gets a row
in `NOTATIONS` instead of `LINES`.

## Debugging

### Keep the report

LilyPond runs the program that the environment variable `PYTHON` names, instead
of `python3`.  A small script in its place can keep the report.  Save this as
`keep.sh`, and make it executable:

```sh
#!/bin/sh
cp "$2" "$3.facts"
```

Then run LilyPond.  It gives no MusicXML file, but `score.facts`:

```sh
PYTHON=/path/to/keep.sh lilypond -I /path/to/src score.ly
```

The arguments that such a program gets are `export.py`, the file with the
report, the name for the results, and the number of files that already have this
name.

### Run Python alone

```sh
python3 /path/to/src/export.py score.facts score 0
```

This writes `score.musicxml` and prints the warnings.  It takes no time for
LilyPond, and you can use a debugger.  Search in the report with `grep`, for
example for `'"name":"Slur"'` or `'"$event":6}'`.

### Find the place of an error

An error in a reader gives only a warning, such as "a Slur is not exported,
because of an error in the exporter".  With `MUSICXML_DEBUG` set, Python also
prints where it happened:

```sh
MUSICXML_DEBUG=1 python3 /path/to/src/export.py score.facts score 0
```

It works in the same way when LilyPond starts Python.  Two kinds of errors have
no such output.  A line `error` in the report comes from Scheme.  "The report of
LilyPond cannot be read" comes from `_Loader.try_to_add` in `facts.py`.

### Look at the model

This script prints the model and the arranged measures.  Save it as `look.py`,
and run `python3 look.py /path/to/src score.facts`:

```python
import sys

sys.path.insert(0, sys.argv[1])

from musicxml.arranging import arrange
from musicxml.arranging.pieces import ChordPiece
from musicxml.facts import load
from musicxml.options import read_options
from musicxml.reading import read_score
from musicxml.warnings import Warnings


def show(items):
    return [(item.kind, item.now, item.properties) for item in items]


def short(content):
    if not isinstance(content, ChordPiece):
        return content

    return (content.chord.kind, content.written,
            [note.pitch for note, items in content.notes], show(content.items))


for report in load(sys.argv[2]):
    options = read_options(report.head["options"], print)
    score = read_score(report, options, Warnings(print))

    for part in score.parts:
        for staff in part.staves:
            print("staff", show(staff.items))

            for voice in staff.voices:
                print("voice", show(voice.items))

                for chord in voice.chords:
                    print(chord.kind, chord.now, chord.written,
                          [note.pitch for note in chord.notes],
                          show(chord.items),
                          [show(note.items) for note in chord.notes])

    for part in arrange(score, print).parts:
        for measure in part.measures:
            print("measure", measure.number)

            for entry in measure.entries:
                print(tuple(entry.position), entry.staff, entry.voice,
                      short(entry.content))
```

First find the stage with the mistake:

1. Is the fact in the report, with the right value?  If not, look in
   `report.scm`.
2. Is the item in the model, at the right owner, with the right properties?  If
   not, look in `reading`.
3. Is it at the right place in the measure?  The first four numbers are layer,
   offset, grace time and rank.  If not, look in `arranging`.
4. Otherwise the mistake is in `writing`.

[Where do I change ...](#where-do-i-change-) then names the function or table.

### Compare results

The same report always gives the same file.  So you can see exactly what a
change in Python does:

1. Keep the reports of many scores.
2. Export them all with the old code, in one folder.
3. Export them all with the new code, in another folder.
4. Compare the folders with `diff -r`.

After a change in `report.scm`, make the reports again, and compare the MusicXML
files.  Two reports of the same score can differ even without a change: LilyPond
gives the entries of its tables in any order.

## Tests

The tests are in the folder `tests` of the repository; its `README.md` says what
they need.  They look only at the files that an exporter writes.

```sh
cd tests
make test
```

This runs all tests with this version and with the Scheme version.  It compares
the files and the warnings with the expected ones, checks the files with the
schema, and checks that the PDF is the same with and without the exporter.

To run one test:

```sh
make test TESTS="whole/stems"
```

To use another LilyPond, add `LILYPOND=/path/to/lilypond`.
