# What the tests prove

This document says, for each test, which music it has and what the exporter must
write for it.  It is the reference for the expected files: when the exporter and
an expected file differ, this document decides which one is wrong.

`README.md` says how to run the tests.

- [What every test checks](#what-every-test-checks)
- [How expected results are made](#how-expected-results-are-made)
- [Files, titles and options](#files-titles-and-options)
- [Parts, staves and voices](#parts-staves-and-voices)
- [Measures, bar lines and repeats](#measures-bar-lines-and-repeats)
- [Staff settings](#staff-settings)
- [Notes and rhythm](#notes-and-rhythm)
- [Marks and lines](#marks-and-lines)
- [Instruments and drums](#instruments-and-drums)
- [Lyrics, text and tempo](#lyrics-text-and-tempo)
- [Chord symbols and figured bass](#chord-symbols-and-figured-bass)
- [Appearance and layout](#appearance-and-layout)
- [What cannot be exported](#what-cannot-be-exported)
- [Longer scores](#longer-scores)
- [The command and the speed](#the-command-and-the-speed)
- [What the tests do not prove](#what-the-tests-do-not-prove)

## What every test checks

Every test runs with the Python version and with the Scheme version of the
exporter.  Both must give the same result.  A test marked **2.26** uses notation
that LilyPond 2.24 does not have, or that it handles in another way, and is left
out there.

For each file in `whole/`:

1. LilyPond finishes, and makes the PDF.
2. Every page of the PDF looks the same as without the exporter.
3. There is one MusicXML file for each expected file, and no other.
4. Each file is valid by the official MusicXML 4.0 schema.
5. Each file has the same content as the expected one.  The order of attributes
   and the spaces between elements do not count.  Nor do heights of directions,
   which depend on the layout, unless the expected file has heights.
6. The warnings are exactly the expected ones.  A test without a `.txt` file
   must give none.

## How expected results are made

- The expected result comes from the music and from the definition of MusicXML,
  and is worked out before the exporter runs.
- Every line of an expected file is checked before the file is used.  What the
  exporter writes is never accepted unread.
- An expected file changes only when this document says something else than
  before, or when the file contradicts it.
- The exporter must not lose anything silently: what it leaves out gives a
  warning, once for each kind in a score.
- The files are made for no particular program.  They follow the definition of
  MusicXML.

## Files, titles and options

| Test | Music | What must be written |
|------|-------|----------------------|
| `first` | Three scores: with `\layout`, with only `\midi`, and without an output block. | A file for the first and the third, `first` and `first-2`; none for the MIDI score. |
| `no-staves` | Scores without staves. | No file, and a warning. |
| `score-in-text` | A score inside a text, then a normal one; a score of the kind that LilyPond makes for a rhythm in a text. | No file for the score in the text, but a warning.  The normal score has the first name. |
| `failure` | A folder has the name of the first file, so it cannot be written. | A warning.  The PDF is still made, and the second score keeps its number. |
| `errors` | The event of a note has a damaged length, or a damaged pitch, so that the exporter itself fails. | A warning that says that the error is in the exporter, with the bar and the part.  With the damaged length only that note is left out.  With the damaged pitch the score has no file. |
| `titles` | Titles for the whole book, a `\bookpart` and single scores; the exporter included twice; text between scores. | The most specific title wins.  The poet who is also the lyricist is there once.  Text between scores is not written.  The second `\include` changes nothing.  The titles are also written with their places on an A4 page. |
| `title-places` | All title fields on a page whose size is in the file; then only a piece. | Titles on the same side share one text with several lines; each text has its place on that page.  The dedication has no place.  An empty title is left out. |
| `bad-characters` | Characters that XML does not allow. | They are left out. |
| `options` | A value that an option cannot have. | A warning, and the default value. |
| `own-command` | A text command that the score defines. | The export runs it only once the pages are laid out. |

## Parts, staves and voices

| Test | Music | What must be written |
|------|-------|----------------------|
| `structure` | Several `GrandStaff` groups; staves with names. | A `GrandStaff` with two named instruments is a group of parts; any other is one part.  A second name in a part gives a warning. |
| `groups` | Groups inside each other, with and without bar lines through them; several signs at one group. | Groups with their sign, name and `<group-barline>`; the name is at the outermost. |
| `printed-places` | Notes that are printed at another place than their pitch: on one line, and under a percussion clef.  Staves and voices in unusual order. | The place where LilyPond prints them.  Parts from top to bottom as printed.  A repeat sign that stands beside notes of another voice, an unknown bar line, a clef between two lines and a note of length zero give warnings. |
| `voice-numbers` | Voices that play one after the other, together, and overlapping within one voice. | Voices that never sound together share a number.  Notes that overlap get a voice of their own.  Settings that all staves share are written once. |
| `voice-order` | Voices with stems up or down; staves that start late; a harp and a celesta in one `GrandStaff`. | The upper voice comes first when the score sets the stems.  A staff that starts late stands where it is printed. |
| `voice-dynamics` | Dynamics in several voices of a staff, for flutes and for drums. | A dynamic belongs to the whole staff and has no voice.  Only different dynamics at the same time have their voice; for drums they never have one. |
| `voice-lines` | Hairpins and texts in two voices; cue notes. | The same in both voices is written once.  Different ones at the same time have their voice, and so do those of cue notes. |
| `line-kinds` | Two different lines with text in two voices; a pedal in color. | Each line has its voice, because they are of one kind and differ. |
| `voice-items` | Dynamics, hairpins, text and a segno; a voice with only skips. | What stands in the voice of skips belongs to the staff, at its own time. |
| `other-contexts` | Events outside a staff; a staff type that the score defines; notes that print nothing. | The new type is treated as a staff.  What does not print is not written. |
| `group-names` | A group with a name but no sign; two staves with the same name; a staff that starts below another. | `<group-symbol>` `none`.  The same name twice gives no warning.  The new staff stands where the score puts it. |
| `rare-places` | Figures where no note sounds; a voice that goes to the staff of another part; a syllable at a note of another voice; an octave line in tablature; two clefs around a grace note. | The figures at their own time.  The notes stay in their part, with a warning.  The octave line is not printed, so it is not written.  The second clef stands among the grace notes. |

## Measures, bar lines and repeats

| Test | Music | What must be written |
|------|-------|----------------------|
| `measures` | A pickup, long notes and rests, an incomplete last bar, a free passage. | The measures that LilyPond counts.  In the free passage a measure starts at each written bar line. |
| `measure-units` | A pickup, a rest of a whole bar, eighths and triplets. | The pickup has number 0 and `implicit="yes"`.  `<divisions>` is the smallest number that makes all durations whole. |
| `measure-starts` | `\partial` inside the piece; free passages; a bar that starts with a grace note; a passage played four times. | A measure starts only where LilyPond starts a bar, or in a free passage at a bar line. |
| `divided-measures` | Repeat signs and line breaks inside a measure. | The measure is divided there.  The second half has a number such as `X1` and `implicit="yes"`. |
| `divided-endings` | **2.26**  A first ending that starts inside a bar. | The second ending goes on with that bar and starts no new measure. |
| `bar-lines-inside` | Two parts; a repeat that starts in the middle of a measure. | Bar lines, repeat signs and endings are in both parts. |
| `separate-meters` | **2.26**  Staves with bars of different lengths. | A measure starts where all staves start a bar.  Each staff keeps its time signature, and its other bar lines are inside the measure. |
| `score-items` | Repeats with endings, bar lines, tempo, marks and labels in two staves; jumps. | Each is written once, not once for each staff. |
| `repeats-rests` | Repeated measures and beats; rests of several measures; the part combiner; an ending inside another. | The repeated notes are written, with `<measure-repeat>` or `<beat-repeat>`.  Each measure of a long rest has its own rest, and the first has `<multiple-rest>`.  The inner ending gives a warning. |
| `beat-slashes` | Repeated beats with different note values. | One slash for each flag of the notes; two with dots when the values differ. |
| `percent-details` | Repeated notes with marks, ties, a tuplet, beams, a slur and a dynamic; repeated chord names. | What belongs to the notes is repeated.  The dynamic, and a slur that ends after the repeat, are not. |
| `jumps` | "D.C. al Coda", "D.S. al Fine" and others, made by LilyPond and typed by hand. | The words stay as they are.  `<sound>` says what they mean, also when they are typed. |
| `jump-places` | Several codas with numbers; words that only look like jumps; a segno in a bar line. | "To Coda 2" leads to "Coda 2".  "Coda alla fine" and "Finest" have no meaning.  A jump takes effect at the end of its measure. |
| `jump-sections` | Jumps at a double bar inside a measure; "D.S.S." | The jump takes effect at the double bar, before the upbeat.  "D.S.S." leads to the double sign. |
| `coda-words` | A coda sign beside the word "Coda", and one alone. | The sign beside the word counts as the word, so it is a place to go to.  A sign alone before a jump leads there. |
| `rare-bars` | A passage that is played three times; a bar line that is not printed; a bracket without a repeat. | `times="3"`, and the bar style `none`.  The bracket gives a warning. |

## Staff settings

| Test | Music | What must be written |
|------|-------|----------------------|
| `settings` | Clef, key and time signature that change under rests. | Each change at its own time, though no note stands there. |
| `staff-settings` | **2.26**  Transposition; clefs moved by octaves; compound time signatures; staff lines that change, stop and start; cue clefs. | The MusicXML form of each.  Pitches are the written ones, and `<transpose>` leads to the sound. |
| `one-place` | Unusual keys; a flat in one octave only; two notes that are printed at one place. | Eight sharps, or an alteration in one octave, are written one by one.  Two notes at one place are one note, and the second accidental gives a warning. |
| `rare-settings` | An unknown instrument; a time signature with only one number; staff lines at places of their own; a clef that is moved by a third. | `single-number`, and the number of lines.  The instrument and the clef give a warning. |

## Notes and rhythm

| Test | Music | What must be written |
|------|-------|----------------------|
| `notes` | Notes without a pitch, chords, dots, a scaled note, two voices. | A note without a pitch is the middle C, as LilyPond prints it.  `<duration>` is what sounds, and `<type>` with its dots what is written. |
| `divided-notes` | Notes and rests that cross a bar line. | A note is divided at the bar line into the fewest written values, which are tied.  Rests are divided without ties. |
| `divided-items` | Divided notes with marks, slurs, lyrics and grace notes. | What belongs to the start of the note is on the first piece, what belongs to its end on the last, and what lasts on every piece. |
| `ties-accidentals` | Ties between voices and to nothing; accidentals that are forced, cautionary or in parentheses. | An accidental where LilyPond prints one, and none that is there only because of a line break.  A tie joins notes of the same pitch, and one without a second note is left out. |
| `accidentals` | Quarter tones, accidentals in parentheses, hidden notes, a note on the other staff. | The accidental with the same meaning.  Hidden notes have `print-object="no"`.  A note on the other staff keeps its voice. |
| `noteheads` | Shape notes and old styles. | The MusicXML notehead of the same form. |
| `tuplets-grace` | Tuplets inside each other; grace notes; a voice that changes its staff. | `<time-modification>` has the product of all tuplets; each `<tuplet>` has its own numbers. |
| `tuplet-voices` | A tuplet around a note of another voice. | That note has only `<time-modification>`. |
| `skips-grace` | Marks where a voice has only a skip; tuplets with grace notes; lines from grace notes. | The mark belongs to the note that starts there in another voice.  Without such a note there is a warning. |
| `grace-and-skips` | A clef change at a grace note; slurs from and to a skip; a breath before a grace note. | The clef stands before the grace notes.  A slur without a note at one end gives a warning. |
| `completion-heads` | Notes that LilyPond itself divides, with a glissando, a trill and a fall. | Each is one note in tied pieces: the glissando goes to the next note, the trill ends before the rest, and the fall is on the last piece. |
| `rare-ends` | Grace notes at the end; a breath where the voice has a skip; a note in a text; a coda sign on both sides of "D.C. al Fine"; 5/8 before 3/8. | The breath belongs to the last note before it on the same staff.  The note in the text is a symbol, no tempo.  "D.C. al Fine" does not lead to the coda. |

## Marks and lines

| Test | Music | What must be written |
|------|-------|----------------------|
| `marks-table` | **2.26**  Every mark that has an element in MusicXML, and those that have none. | The element of each mark; the others in the general form, such as `<other-articulation>`, with their name. |
| `marks` | **2.26**  Fingerings, breaths, ties to nothing, tremolos, rests at a height, arpeggios. | The marks at their notes.  A hidden mark is not written.  A breath before the first note gives a warning. |
| `note-marks` | Marks that LilyPond keeps inside a single note. | They are in the file, and still in the PDF. |
| `shared-arpeggios` | An arpeggio bracket through two voices, and one through two staves. | One mark for all, not one for each voice, with its ends on the lowest and the highest note. |
| `note-spans` | Slurs inside each other; glissandos of a chord; trills; tremolos between two notes. | Lines that are open together have different numbers.  Each pair of notes has its own glissando. |
| `spans-order` | Lines that end and start at the same note. | The end comes first, and the next line can have the same number. |
| `heights` | Texts, a tempo and a hairpin at heights that the score sets, on staves of five lines and one; a speed only in the text of a tempo.  Then a dynamic, a rehearsal mark, a segno, a coda, texts with a line, pedals and an octave line in two systems.  Then rehearsal marks where the first staff is missing in the second system. | Each has its height, counted from the top line of its staff, and the one nearest to the staff comes first.  A line has the height of its first piece, and its end has none.  Without the first staff, the height of a mark counts from the highest staff that is there.  The speed in the text is also there for playing. |
| `many-lines` | Seventeen slurs that are open at once. | Sixteen of them, because MusicXML has no more numbers, and a warning. |
| `staff-items` | Octave lines, all pedals in their three styles, dynamics between two staves. | The lines belong to the staff.  Pitches under an octave line are not changed. |
| `lines-skips` | Dynamics between and above staves; a fermata over a long rest; breaths and trills on skips; tuplets that hold two voices. | Each has the side on which it is printed, and belongs to the note that LilyPond means. |
| `rare-marks` | Parentheses around a mark, a rest and a note in tablature; a trill with a third. | Parentheses only at the note.  The others, and the interval of the trill, give a warning. |
| `new-notation` | **2.26**  Music without a time signature; a pedal mark for the organ. | `<senza-misura>`, and `<other-technical>` with the name of the mark. |

## Instruments and drums

| Test | Music | What must be written |
|------|-------|----------------------|
| `instruments` | `midiInstrument` and the names for the export, which change within a staff. | One `<score-instrument>` for each instrument.  A later staff name gives a warning, because a part has only one name. |
| `instrument-names` | `musicxmlInstrument` and `musicxmlSound` at a staff and at a group. | The name and the sound that the score gives, unchanged. |
| `instrument-changes` | Timpani, cymbal and snare in turns; flute and piccolo. | Each change is marked, also from one drum to another, once a pitched instrument has played. |
| `export-names` | A name for the export in a part with one drum, and with two. | It names the one drum.  With two there is a warning, and it names neither. |
| `ensembles` | The setting that makes a part a section of players. | `<ensemble>` where the setting is.  A plural name alone does not count. |
| `empty-ensemble` | A section without notes. | It has its instrument all the same. |
| `drums` | Chords of drums; a drum that is not in the drum style. | Each kind of drum is an instrument of its own, on the line where it is printed. |
| `drum-clefs` | The same drum under four clefs. | The place on the staff, named as the clef names it. |
| `drum-signs` | **2.26**  Drums with a sign, such as an open hi-hat. | The sign is a mark on the note of that drum. |
| `drums-pitched` | A player who goes from a drum to the timpani and a glockenspiel. | A change of instrument before the first note of each. |

## Lyrics, text and tempo

| Test | Music | What must be written |
|------|-------|----------------------|
| `lyrics` | Two verses, hyphens, extenders, syllables that share a note, lines above and below the staff. | The syllable at its note, with the number of its verse.  A syllable without a note gives a warning. |
| `lyrics-end` | Lyrics that end before the melody; an extender over blank syllables. | The export goes on.  The extender lasts until the next syllable. |
| `text` | Text in many forms, with styles, boxes, symbols and a drawing. | One `<words>` for each style, and `<symbol>` for signs.  The drawing gives a warning. |
| `text-joins` | Text beside dynamics, symbols and tempos; commands that join words. | Spaces and line breaks as printed.  A tempo has at most 4 decimals. |
| `text-commands` | **2.26**  Commands that the score defines, and those that print only a part of their text. | What they print, and nothing else. |
| `note-equations` | **2.26**  "Quarter = dotted quarter", swing marks and harp pedals. | `<metronome>` with the notes of both sides, and `<harp-pedals>`.  Other signs in a lyric give a warning. |
| `text-ends` | A text with a line that is not printed; lines of a string; a rest in a text; a jump with several turns. | Only the words at both ends, and no line.  "D.C. 2 V." leads to the coda, so "al Coda" is added. |

## Chord symbols and figured bass

| Test | Music | What must be written |
|------|-------|----------------------|
| `chord-symbols` | Chord names with sevenths, inversions, added basses and "no chord"; chord diagrams. | The root, the kind and the bass.  A chord name that LilyPond does not print again is left out. |
| `several-diagrams` | Several lines of chord names and of diagrams; empty diagrams. | The highest of each belong together, and the others stand alone.  An empty diagram gives a warning. |
| `text-diagrams` | Chord diagrams inside a text, in all three forms. | They are written like those in a line of diagrams.  One in a rehearsal mark gives a warning. |
| `figured-bass` | Figures with accidentals, brackets, extender lines and text. | `<figured-bass>` before the note under which it stands.  Brackets around only some figures give a warning. |
| `tablature` | Strings, frets, bends and ties in tablature. | `<string>`, `<fret>` and `<bend>`.  A tie that is not printed is only heard.  A held bend gives a warning. |

## Appearance and layout

| Test | Music | What must be written |
|------|-------|----------------------|
| `colors` | Colors as names, numbers and text, one of them half transparent. | The color of the element that stands for the object.  Other changes of appearance give no warning. |
| `stems` | Stems that the score sets, and stems that LilyPond chooses. | Only the directions that the score sets. |
| `shared-stem` | Notes on two staves that share a stem. | Both notes have the stem. |
| `layout` | All options for beams, stems and breaks; a staff size. | What each option asks for.  Beams with hooks, rests and a fan have the right levels. |
| `breaks` | Line and page breaks that LilyPond chooses. | `<print>` at the start of the next measure.  A function of the score that runs after the layout still runs. |
| `breaks-without-pages` | A score that LilyPond makes for a book, without pages. | Only the break that the score writes. |
| `page-layout` | The options for the page size, the staff size and all stem directions. | `<scaling>` and `<page-layout>` with the sizes of the score, and a stem direction for every note that has one. |
| `options-none` | The options for no beams and no stem directions. | No beams, and no directions, also not one that the score sets.  A stem that is not printed is `none`. |
| `beams-tuplets` | A beam with a note that a bar line divides; a tuplet with its fraction, and one without its bracket. | The two pieces have the beam level that joins them.  `show-number="both"` and `bracket="no"`. |

## What cannot be exported

| Test | Music | What must be written |
|------|-------|----------------------|
| `not-exported` | **2.26**  Notation for which MusicXML has no form. | The notes, and one warning for each kind. |
| `early-music` | **2.26**  Early music, chord grids, a passage that LilyPond skips. | The notes and settings, and one warning for each kind. |
| `rare-signs` | **2.26**  Clusters, accidentals above a note, a slur beside a chord, commands that print nothing. | The first three in the form that MusicXML has.  The commands that print nothing give no warning. |

## Longer scores

The scores in `scores/` have common notation as it occurs in real music.  They
have no expected file.  LilyPond itself counts the length of all notes and of
the score, and the file must have the same.  So no note is lost, added or
changed in length.  Each file must be valid MusicXML.

| Test      | Music                                                            |
|-----------|------------------------------------------------------------------|
| `song`    | a song with groups, two verses, chord symbols, tablature and drums |
| `piano`   | two voices in a staff, a clef change, triplets, pedal, two endings |
| `quartet` | bowings, tremolo, syncopations over the bar line, long rests     |
| `band`    | a voice, a transposing clarinet, an octave clef and drums        |

## The command and the speed

- **`ly2musicxml.ly`:** the command `ly2musicxml` must export a score that does
  not include the exporter, and must write no PDF and no messages.  It must work
  through a link, from a folder with a space in its name, with LilyPond's own
  options, and with several scores at once.  When LilyPond fails, the command
  must fail too.  With `--help` it must say how to use it.
- **`speed.ly`:** when the score is twice as long, the export may take at most
  2.5 times as long.

## What the tests do not prove

- **How other programs show the files.**  The tests check that the MusicXML is
  right, not what a notation program does with it.
- **Every combination.**  Music combines notation in more ways than any set of
  tests covers.  When a score shows a new case, it gets a test here.
- **Windows.**  `ly2musicxml.bat` has no test.
- **Versions of LilyPond after 2.26.**
