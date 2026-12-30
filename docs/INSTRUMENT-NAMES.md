# Naming instruments

## Introduction

This guide is about naming instruments in a LilyPond score that will be
exported to MusicXML for use in other software.

MusicXML is very flexible.  It has no hard and fast rules about instrument
names: they can be anything you want, and the exporter can be used freely
without any special handling.

Often, though, there is a further goal: to hear the score.  A very powerful way
to do that is to open the MusicXML in Dorico and play it with NotePerformer,
which gives an extremely good performance with almost no effort.  **Name the
instruments properly, and it will just work.**

The guide concentrates on Dorico.  Other programs may handle instrument names
differently.

## Hearing a LilyPond score in Dorico

### Set up (once)

1. Install Dorico and NotePerformer.
2. In Dorico, open Preferences, go to the Play page, and choose NotePerformer
   as the default playback template.

From then on Dorico uses NotePerformer for every new project, including the
ones it makes when it opens a MusicXML file.

### Work on a score

1. Edit the score in LilyPond as usual.

2. Compile it.  With `\include "musicxml/musicxml.ily"` in the score, this
   writes both `score.pdf` and `score.musicxml` (see the `README.md`):

       lilypond -I ~/Library/lilypond score.ly

3. Open the MusicXML in Dorico (this is the macOS command; use the name of
   your Dorico version):

       open -a "Dorico 6" score.musicxml

4. Press play.

If Dorico recognized all the instruments, there is nothing to set up: the score
is ready to play through NotePerformer.

Steps 2 and 3 can be one command, so that hearing the latest version of the
score is a single step:

    lilypond -I ~/Library/lilypond score.ly && open -a "Dorico 6" score.musicxml

On other systems, open the file with File > Open in Dorico.

### Without NotePerformer

Dorico's own playback templates also choose sounds for the instruments
automatically, and can be chosen in the same place.  See Dorico's documentation
for more.  For traditional instruments, NotePerformer is the easiest way to get
very good playback.

## Naming the instruments

### Use standard instrument names

Give every staff a standard, full instrument name:

    \new Staff \with {
        instrumentName = "Contrabassoon"
        shortInstrumentName = "Cbsn."
    } \contrabassoonMusic

Dorico will usually match the name to the right one of its own instruments, and
the part then plays with an appropriate sound.  For most scores this is all you
need.

[Appendix A](#appendix-a-dorico-instrument-names) lists all of Dorico's
instrument names.

For a piano, harp or other instrument on two staves, put the name on the
`PianoStaff`, not on its staves.

### Print any name you like

If you want a non-standard name in the LilyPond score, add the standard name
with `musicxmlInstrument`:

    \new Staff \with {
        instrumentName = "Growly Thing"
        musicxmlInstrument = "Contrabassoon"
    } \contrabassoonMusic

LilyPond prints "Growly Thing", and Dorico uses "Contrabassoon" to choose the
instrument.  So the score can look however you want, and still play correctly.
Dorico shows the printed name in its score too.

### If you still have problems: sound IDs

You can also give a part a MusicXML sound ID, which is not printed either.
Dorico may use it if it does not recognize the names:

    \new Staff \with {
        instrumentName = "Melody"
        musicxmlSound = "wind.reed.oboe"
    } \oboeMusic

Dorico may not have all of its instruments mapped to the right sound IDs, so
`musicxmlInstrument` is the better choice.
[Appendix B](#appendix-b-musicxml-sound-ids) lists the sound IDs.

### Transposing instruments

Always write `\transposition` for a transposing instrument.  The key in a name
such as "Clarinet in B♭" does not transpose anything.

These are the usual ones:

| Name            | `\transposition` |
|-----------------|------------------|
| Piccolo         | `c''`            |
| Alto Flute      | `g`              |
| English Horn    | `f`              |
| Clarinet in B♭  | `bes`            |
| Clarinet in A   | `a`              |
| Bass Clarinet   | `bes,`           |
| Contrabassoon   | `c`              |
| Alto Saxophone  | `ees`            |
| Tenor Saxophone | `bes,`           |
| Horn in F       | `f`              |
| Trumpet in B♭   | `bes`            |
| Glockenspiel    | `c'''`           |
| Xylophone       | `c''`            |
| Celesta         | `c''`            |
| Contrabass      | `c`              |

### If a part has the wrong sound

Look at the instrument in Dorico's Setup mode.  If it is the wrong one, add
`musicxmlInstrument` with the right name from
[Appendix A](#appendix-a-dorico-instrument-names), and export again.

### If a percussion part loses notes

This can happen when a part has the name of one of Dorico's own kits, such as
"Timbales", but also uses other drums.  Give it another name, such as
"Percussion", and export again.

## Appendix A: Dorico instrument names

### Woodwinds

- Alto Clarinet in E♭
- Alto Flute
- Alto Recorder
- Alto Saxophone
- Bagpipes
- Bansuri
- Baritone Oboe
- Baritone Saxophone
- Bass Clarinet in A
- Bass Clarinet in B♭
- Bass Flute
- Bass Oboe
- Bass Recorder
- Bass Saxophone
- Basset Horn
- Bassoon
- Bawu in F
- Bawu in G
- C Melody Saxophone
- Clarinet in A
- Clarinet in B♭
- Clarinet in C
- Clarinet in D
- Clarinet in E♭
- Contra Alto Clarinet in E♭
- Contrabass Clarinet in B♭
- Contrabass Flute
- Contrabass Saxophone
- Contrabassoon
- Cor Anglais
- Descant Recorder
- Didgeridoo
- Duduk
- English Horn
- Flageolet
- Flute
- Harmonica
- Heckelphone
- Mezzo-soprano Saxophone
- Mini-bassoon (Quart)
- Mini-bassoon (Quint)
- Nai
- Oboe
- Oboe d'Amore
- Ocarina
- Pan Flute
- Panpipes
- Piccolo
- Piccolo Clarinet in A♭
- Piccolo in D♭
- Piccolo Saxophone in B♭
- Shakuhachi
- Shehnai
- Sopranino Clarinet in E♭
- Sopranino Recorder
- Sopranino Saxophone in E♭
- Soprano Clarinet in A
- Soprano Clarinet in B♭
- Soprano Clarinet in C
- Soprano Clarinet in D
- Soprano Flute in E♭
- Soprano Recorder
- Soprano Saxophone in B♭
- Soprano Saxophone in C
- Soprillo Saxophone in B♭
- Subcontrabass Saxophone
- Tenor Recorder
- Tenor Saxophone
- Tenoroon
- Tin Whistle
- Treble Flute in G
- Treble Recorder

### Brass

- Alpenhorn in F
- Alpenhorn in F♯
- Alphorn in F
- Alphorn in F♯
- Alpine Horn in F
- Alpine Horn in F♯
- Alto Horn in E♭
- Alto Trombone
- Baritone Bugle in G
- Baritone Horn in B♭
- Baritone in B♭
- Baroque Trumpet in B♭
- Bass in B♭
- Bass in E♭
- Bass Trombone
- Bass Trumpet in B♭
- Bass Trumpet in C
- Bass Trumpet in E♭
- Bass Tuba
- Cimbasso
- Contrabass Bugle in G
- Contrabass Trombone
- Contrabass Tuba
- Cornet in A
- Cornet in B♭
- Cornett
- Cornett in D
- Euphonium
- Euphonium in B♭
- Flugelhorn in B♭
- French Horn in B
- French Horn in C
- French Horn in D
- French Horn in D♭
- French Horn in E
- French Horn in E♭
- French Horn in F
- French Horn in F♯
- French Horn in G
- Horn in A (alto)
- Horn in A (basso)
- Horn in A♭ (alto)
- Horn in A♭ (basso)
- Horn in B
- Horn in B♭ (alto)
- Horn in B♭ (basso)
- Horn in C
- Horn in C (alto)
- Horn in D
- Horn in D♭
- Horn in E
- Horn in E♭
- Horn in F
- Horn in F♯
- Horn in G
- Marching French Horn in B♭
- Mellophone Bugle in G
- Mellophone in E♭
- Mellophone in F
- Ophicleide
- Piccolo Trumpet in A
- Piccolo Trumpet in B♭
- Serpent
- Soprano Bugle in G
- Soprano Cornet in E♭
- Sousaphone
- Sousaphone in B♭
- Sousaphone in E♭
- Tenor Horn in E♭
- Tenor Trombone
- Tenor Trombone in B♭
- Tenor Trumpet in E♭
- Tenor Tuba
- Tenor Tuba in B♭
- Trombone
- Trombone in B♭
- Trumpet in A
- Trumpet in B
- Trumpet in B♭
- Trumpet in C
- Trumpet in D
- Trumpet in E
- Trumpet in E♭
- Trumpet in F
- Tuba
- Valve Trombone
- Valve Trombone in B♭
- Wagner Tuba in B♭
- Wagner Tuba in F
- Zink
- Zink in D

### Strings

- Bass Viol
- Bass Viola da Gamba
- Contrabass
- Contrabass in D
- Double Bass
- Double Bass in D
- Fiddle
- Guitarrón
- Hurdy-gurdy
- Kora
- Koto
- Oud
- Sarangi
- Shamisen
- String Bass
- Tambura (Female)
- Tambura (Male)
- Tanpura (Female)
- Tanpura (Male)
- Tenor Viol
- Tenor Viola da Gamba
- Treble Viol
- Treble Viola da Gamba
- Upright Bass
- Viola
- Violin
- Violoncello
- Zither

### Voices

- Alto
- Baritone
- Bass
- Choir (reduction)
- Contralto
- Countertenor
- Lead
- Mezzo-soprano
- Soprano
- Tenor
- Treble
- Voice

### Keyboards

- Accordion
- Bandoneon
- Celesta
- Celeste
- Clavichord
- Electric Organ
- Electric Piano
- Harmonium
- Harpsichord
- Honky-tonk Piano
- Keyboard
- Melodica
- Organ
- Piano
- Pianoforte
- Synthesizer

### Pitched percussion

- Almglocken
- Alpine Bells
- Alto Glockenspiel
- Alto Metallophone
- Alto Xylophone
- Aluphone
- Antique Cymbals
- Bass Metallophone
- Bass Xylophone
- Bell Lyre
- Chimes
- Cimbalom
- Crotales
- Glass Harmonica
- Glockenspiel
- Hammered Dulcimer
- Handbells
- Harp
- Kenong
- Marimba
- Santoor
- Slenthem
- Soprano Glockenspiel
- Soprano Metallophone
- Soprano Xylophone
- Steel Drum
- Steel Pan
- Timpani
- Tubular Bells
- Tuned Cowbells
- Tuned Gongs
- Vibraphone
- Xylophone
- Xylorimba

### Unpitched percussion

- Agogô (High)
- Agogô (Low)
- Agogôs
- Alfaia
- Anvil
- Bass Drum
- Bell Tree
- Bongo (High)
- Bongo (Low)
- Bongo Bell (High)
- Bongo Bell (Low)
- Bongo Bells
- Bongos
- Box
- Box (High Tone)
- Box (Low Tone)
- Brake Drum
- Cabasa
- Cajon
- Cajon (High Tone)
- Cajon (Low Tone)
- Castanets
- Caxixi
- Cha-cha Bell
- China Cymbal
- Clash Cymbals
- Claves
- Conga
- Conga (Quinto)
- Conga (Requinto)
- Conga (Super Tumba)
- Conga (Tumba)
- Congas
- Cowbell (High)
- Cowbell (Low)
- Cowbells
- Crash Cymbal (High)
- Crash Cymbal (Low)
- Cuíca
- Cuíca (High)
- Cuíca (Low)
- Djembe
- Doumbek
- Drum Set (Basic)
- Drum Set (Full)
- Finger Cymbals
- Finger Snaps
- Flexatone
- Floor tom (High)
- Floor tom (Low)
- Floor toms
- Gong Ageng
- Gourd
- Guiro
- Hand Claps
- Hand Drum
- Hi-hat
- Hi-hat (pedal)
- Jam Block (High)
- Jam Block (Low)
- Jam Block (Medium)
- Jam Block (Medium-High)
- Jam Block (Medium-Low)
- Jam Blocks
- Jawbone
- Kayamba
- Kempyang
- Kempyang and Ketuk
- Kendhang Ageng
- Ketuk
- Kick Drum (Low)
- Kick Drum (Very Low)
- Large Gong
- Maraca (High)
- Maraca (Low)
- Maracas
- Marching Bass Drum (1 line)
- Marching Bass Drums
- Marching Cymbals
- Marching Cymbals (1 line)
- Marching Hi-hat (1 line)
- Marching Ride Cymbal (1 line)
- Marching Snare Drum (1 line)
- Marching Snare Drum, Kevlar head (1 line)
- Marching Snare Drum, rim only (1 line)
- Marching Snare Drums
- Marching Tenor Drum (1 line)
- Marching Tenor Drums
- Marching Tenor Drums (1 spock)
- Marching Tenor Drums (2 spocks)
- Mark Tree
- Opera Gong
- Pandeiro
- Patsch
- Percussion
- Percussion (1 line kit)
- Rainstick
- Ratchet
- Ribbon Crasher
- Ride Cymbal (High)
- Ride Cymbal (Low)
- Roto-tom (High)
- Roto-tom (Low)
- Roto-tom (Medium)
- Roto-tom (Medium-high)
- Roto-tom (Medium-low)
- Roto-toms
- Shaker
- Shekere
- Side Drum
- Sizzle Cymbal
- Sleigh Bells
- Small Gong
- Snare Drum
- Sogo
- Splash Cymbal
- Stomp
- Surdo
- Suspended Cymbal
- Tabla
- Tabla baya (larger)
- Tabla daya (smaller)
- Taiko
- Tam-tam
- Tambourine
- Temple Block (High)
- Temple Block (Low)
- Temple Block (Medium)
- Temple Block (Medium-high)
- Temple Block (Medium-low)
- Temple Blocks
- Tenor Drum (High)
- Tenor Drum (Low)
- Tenor Drum (Medium)
- Tenor Drum (Medium-high)
- Tenor Drum (Medium-low)
- Tenor Drums
- Thundersheet
- Timbale (Medium-high)
- Timbale (Medium-low)
- Timbales
- Tom (High)
- Tom (Low)
- Tom (Medium)
- Tom (Medium-high)
- Tom (Medium-low)
- Tom-tom (High)
- Tom-tom (Low)
- Tom-tom (Medium)
- Tom-tom (Medium-high)
- Tom-tom (Medium-low)
- Tom-toms
- Toms
- Triangle
- Udu
- Vibraslap
- Wadaiko
- Whip
- Whistle
- Wind Gong
- Wood Block (High)
- Wood Block (Low)
- Wood Block (Medium)
- Wood Block (Medium-high)
- Wood Block (Medium-low)
- Wood Blocks
- Zills

### Fretted

- 10-course Renaissance Lute (Tenor)
- 10-string Hawaiian Lap Steel Guitar
- 11-course Baroque Lute
- 12-course Baroque Lute
- 12-string Acoustic Guitar
- 12-string Electric Guitar
- 13-course Baroque Lute
- 14-course Baroque Theorbo
- 4-string Acoustic Bass
- 4-string Acoustic Bass Guitar
- 4-string Bass
- 4-string Bass Guitar
- 5-string Acoustic Bass
- 5-string Acoustic Bass Guitar
- 5-string Bass
- 5-string Bass Guitar
- 6-course Renaissance Lute (Tenor)
- 6-string Bass
- 6-string Bass Guitar
- 6-string Hawaiian Lap Steel Guitar
- 7-course Renaissance Lute (Tenor)
- 7-string Electric Guitar
- 8-course Renaissance Lute (Tenor)
- 8-string Hawaiian Lap Steel Guitar
- Alto Balalaika
- Alto Domra
- Bandola
- Bandurria
- Banjo
- Bass Balalaika
- Basso Domra
- Bordonúa
- Cavaquinho
- Charango
- Classical Guitar
- Colombian Tiple
- Contrabass Balalaika
- Cuatro, Puerto Rico
- Cuatro, Venezuela
- Dulcimer
- Electric Guitar
- Fretless 4-string Bass
- Fretless 4-string Bass Guitar
- Fretless 5-string Bass
- Fretless 5-string Bass Guitar
- Fretless 6-string Bass
- Fretless 6-string Bass Guitar
- Jazz Guitar
- Mandolin
- Mexican Vihuela
- Minor Domra
- Pedal Steel Guitar (Two Necks)
- Piccolo Domra
- Portuguese Guitar
- Portuguese Guitarra
- Prima Balalaika
- Requinto
- Resonator Guitar
- Secunda Balalaika
- Semi-acoustic 4-string Bass
- Semi-acoustic 4-string Bass Guitar
- Semi-acoustic Guitar
- Steel-string Acoustic Guitar
- Tenor Banjo
- Tres
- Ukulele
- Vihuela

### Electronics

- Ondes Martenot
- Sampler
- Synth Bass
- Theremin

### Other

- Bass staff
- Brass
- Grand staff
- Slashes (with stems)
- Slashes (without stems)
- Strings
- Treble staff
- Woodwind

## Appendix B: MusicXML sound IDs

These are only for `musicxmlSound`, which you will rarely need.  The table shows
the sound ID that Dorico has for each instrument.  The complete list is in the
[MusicXML 4.0 standard](https://www.w3.org/2021/06/musicxml40/listings/sounds.xml/).

| Dorico Name | MusicXML Sound ID |
|---|---|
| 10-course Renaissance Lute (Tenor) | `pluck.lute` |
| 10-string Hawaiian Lap Steel Guitar | `pluck.guitar.pedal-steel` |
| 11-course Baroque Lute | `pluck.lute` |
| 12-course Baroque Lute | `pluck.lute` |
| 12-string Acoustic Guitar | `pluck.guitar.acoustic` |
| 12-string Electric Guitar | `pluck.guitar.electric` |
| 13-course Baroque Lute | `pluck.lute` |
| 14-course Baroque Theorbo | `pluck.theorbo` |
| 4-string Acoustic Bass | `pluck.bass.acoustic` |
| 4-string Acoustic Bass Guitar | `pluck.bass.acoustic` |
| 4-string Bass | `pluck.bass.electric` |
| 4-string Bass Guitar | `pluck.bass.electric` |
| 5-string Acoustic Bass | `pluck.bass.acoustic` |
| 5-string Acoustic Bass Guitar | `pluck.bass.acoustic` |
| 5-string Bass | `pluck.bass.electric` |
| 5-string Bass Guitar | `pluck.bass.electric` |
| 6-course Renaissance Lute (Tenor) | `pluck.lute` |
| 6-string Bass | `pluck.bass.electric` |
| 6-string Bass Guitar | `pluck.bass.electric` |
| 6-string Hawaiian Lap Steel Guitar | `pluck.guitar.pedal-steel` |
| 7-course Renaissance Lute (Tenor) | `pluck.lute` |
| 7-string Electric Guitar | `pluck.guitar.electric` |
| 8-course Renaissance Lute (Tenor) | `pluck.lute` |
| 8-string Hawaiian Lap Steel Guitar | `pluck.guitar.pedal-steel` |
| Accordion | `keyboard.accordion` |
| Agogô (High) | `metal.bells.agogo` |
| Agogô (Low) | `metal.bells.agogo` |
| Alfaia | `drum.surdo` |
| Almglocken | `metal.bells.almglocken` |
| Alpenhorn in F | `brass.alphorn` |
| Alpenhorn in F♯ | `brass.alphorn` |
| Alphorn in F | `brass.alphorn` |
| Alphorn in F♯ | `brass.alphorn` |
| Alpine Bells | `metal.bells.almglocken` |
| Alpine Horn in F | `brass.alphorn` |
| Alpine Horn in F♯ | `brass.alphorn` |
| Alto | `voice.alto` |
| Alto Balalaika | `pluck.balalaika.alto` |
| Alto Clarinet in E♭ | `wind.reed.clarinet.alto` |
| Alto Domra | `pluck.domra` |
| Alto Flute | `wind.flutes.flute.alto` |
| Alto Glockenspiel | `pitched-percussion.glockenspiel.alto` |
| Alto Horn in E♭ | `brass.alto-horn` |
| Alto Metallophone | `pitched-percussion.metallophone.alto` |
| Alto Recorder | `wind.flutes.recorder.alto` |
| Alto Saxophone | `wind.reed.saxophone.alto` |
| Alto Trombone | `brass.trombone.alto` |
| Aluphone | `pitched-percussion.glockenspiel` |
| Anvil | `metal.anvil` |
| Bagpipes | `wind.pipes.bagpipes` |
| Bandola | `pluck.bandola` |
| Bandoneon | `keyboard.bandoneon` |
| Bandurria | `pluck.bandurria` |
| Banjo | `pluck.banjo` |
| Bansuri | `wind.flutes.bansuri` |
| Baritone | `voice.baritone` |
| Baritone Bugle in G | `brass.bugle.baritone` |
| Baritone Horn in B♭ | `brass.baritone-horn` |
| Baritone in B♭ | `brass.baritone-horn` |
| Baritone Oboe | `wind.reed.oboe.bass` |
| Baritone Saxophone | `wind.reed.saxophone.baritone` |
| Baroque Trumpet in B♭ | `brass.trumpet.baroque` |
| Bass | `voice.bass` |
| Bass Balalaika | `pluck.balalaika.bass` |
| Bass Clarinet in A | `wind.reed.clarinet.bass` |
| Bass Clarinet in B♭ | `wind.reed.clarinet.bass` |
| Bass Drum | `drum.bass-drum` |
| Bass Flute | `wind.flutes.flute.bass` |
| Bass in B♭ | `brass.tuba.bass` |
| Bass in E♭ | `brass.tuba.bass` |
| Bass Metallophone | `pitched-percussion.metallophone.bass` |
| Bass Oboe | `wind.reed.oboe.bass` |
| Bass Recorder | `wind.flutes.recorder.bass` |
| Bass Saxophone | `wind.reed.saxophone.bass` |
| Bass staff | `keyboard.piano` |
| Bass Trombone | `brass.trombone.bass` |
| Bass Trumpet in B♭ | `brass.trumpet.bass` |
| Bass Trumpet in C | `brass.trumpet.bass` |
| Bass Trumpet in E♭ | `brass.trumpet.bass` |
| Bass Tuba | `brass.tuba` |
| Bass Viol | `strings.viol.bass` |
| Bass Viola da Gamba | `strings.viol.bass` |
| Basset Horn | `wind.reed.clarinet.bass` |
| Basso Domra | `pluck.domra` |
| Bassoon | `wind.reed.bassoon` |
| Bawu in F | `wind.reed.bawu` |
| Bawu in G | `wind.reed.bawu` |
| Bell Lyre | `pitched-percussion.bell-lyre` |
| Bell Tree | `metal.bells.bell-tree` |
| Bongo (High) | `drum.bongo` |
| Bongo (Low) | `drum.bongo` |
| Bongo Bell (Low) | `metal.bells.cowbell` |
| Bordonúa | `pluck.bordonua` |
| Box (High Tone) | `drum.cajon` |
| Box (Low Tone) | `drum.cajon` |
| Brake Drum | `metal.brake-drums` |
| Brass | `brass.group` |
| C Melody Saxophone | `wind.reed.saxophone.melody` |
| Cabasa | `rattle.cabasa` |
| Cajon (High Tone) | `drum.cajon` |
| Cajon (Low Tone) | `drum.cajon` |
| Castanets | `wood.castanets` |
| Cavaquinho | `pluck.guitar` |
| Caxixi | `rattle.caxixi` |
| Celesta | `keyboard.celesta` |
| Celeste | `keyboard.celesta` |
| Cha-cha Bell | `metal.bells.cowbell` |
| Charango | `pluck.charango` |
| Chimes | `pitched-percussion.tubular-bells` |
| China Cymbal | `metal.cymbal.chinese` |
| Choir (reduction) | `voice.vocals` |
| Cimbalom | `pitched-percussion.cimbalom` |
| Cimbasso | `brass.cimbasso` |
| Clarinet in A | `wind.reed.clarinet.a` |
| Clarinet in B♭ | `wind.reed.clarinet.bflat` |
| Clarinet in C | `wind.reed.clarinet` |
| Clarinet in D | `wind.reed.clarinet` |
| Clarinet in E♭ | `wind.reed.clarinet.eflat` |
| Clash Cymbals | `metal.cymbal.clash` |
| Classical Guitar | `pluck.guitar` |
| Claves | `wood.claves` |
| Clavichord | `keyboard.clavichord` |
| Colombian Tiple | `pluck.tiple` |
| Conga | `drum.conga` |
| Conga (Quinto) | `drum.conga` |
| Conga (Requinto) | `drum.conga` |
| Conga (Super Tumba) | `drum.conga` |
| Conga (Tumba) | `drum.conga` |
| Contra Alto Clarinet in E♭ | `wind.reed.clarinet.contra-alto` |
| Contrabass | `strings.contrabass` |
| Contrabass Balalaika | `pluck.balalaika.contrabass` |
| Contrabass Bugle in G | `brass.bugle.contrabass` |
| Contrabass Clarinet in B♭ | `wind.reed.clarinet.contrabass` |
| Contrabass Flute | `wind.flutes.flute.bass` |
| Contrabass in D | `strings.contrabass` |
| Contrabass Saxophone | `wind.reed.saxophone.contrabass` |
| Contrabass Trombone | `brass.trombone.contrabass` |
| Contrabass Tuba | `brass.tuba` |
| Contrabassoon | `wind.reed.bassoon` |
| Contralto | `voice.alto` |
| Cor Anglais | `wind.reed.english-horn` |
| Cornet in A | `brass.cornet` |
| Cornet in B♭ | `brass.cornet` |
| Cornett | `brass.serpent` |
| Cornett in D | `brass.serpent` |
| Cowbell (High) | `metal.bells.cowbell` |
| Cowbell (Low) | `metal.bells.cowbell` |
| Crash Cymbal (High) | `metal.cymbal.crash` |
| Crash Cymbal (Low) | `metal.cymbal.crash` |
| Cuatro, Puerto Rico | `pluck.cuatro` |
| Cuatro, Venezuela | `pluck.cuatro` |
| Cuíca (High) | `drum.cuica` |
| Cuíca (Low) | `drum.cuica` |
| Descant Recorder | `wind.flutes.recorder.soprano` |
| Didgeridoo | `brass.didgeridoo` |
| Djembe | `drum.djembe` |
| Double Bass | `strings.contrabass` |
| Double Bass in D | `strings.contrabass` |
| Doumbek | `drum.dumbek` |
| Duduk | `wind.reed.duduk` |
| Dulcimer | `pluck.dulcimer` |
| Electric Guitar | `pluck.guitar.electric` |
| Electric Organ | `keyboard.piano.electric` |
| Electric Piano | `keyboard.piano.electric` |
| English Horn | `wind.reed.english-horn` |
| Euphonium | `brass.euphonium` |
| Euphonium in B♭ | `brass.euphonium` |
| Fiddle | `strings.violin` |
| Finger Cymbals | `metal.cymbal.finger` |
| Flageolet | `wind.flutes.flageolet` |
| Flexatone | `rattle.jawbone` |
| Floor tom (High) | `drum.tom-tom` |
| Floor tom (Low) | `drum.tom-tom` |
| Flugelhorn in B♭ | `brass.flugelhorn` |
| Flute | `wind.flutes.flute` |
| French Horn in B | `brass.french-horn` |
| French Horn in C | `brass.french-horn` |
| French Horn in D | `brass.french-horn` |
| French Horn in D♭ | `brass.french-horn` |
| French Horn in E | `brass.french-horn` |
| French Horn in E♭ | `brass.french-horn` |
| French Horn in F | `brass.french-horn` |
| French Horn in F♯ | `brass.french-horn` |
| French Horn in G | `brass.french-horn` |
| Fretless 4-string Bass | `pluck.bass.fretless` |
| Fretless 4-string Bass Guitar | `pluck.bass.fretless` |
| Fretless 5-string Bass | `pluck.bass.fretless` |
| Fretless 5-string Bass Guitar | `pluck.bass.fretless` |
| Fretless 6-string Bass | `pluck.bass.fretless` |
| Fretless 6-string Bass Guitar | `pluck.bass.fretless` |
| Glass Harmonica | `pitched-percussion.glass-harmonica` |
| Glockenspiel | `pitched-percussion.glockenspiel` |
| Gong Ageng | `metal.gong.ageng` |
| Gourd | `wood.gourd` |
| Grand staff | `keyboard.piano` |
| Guiro | `wood.guiro` |
| Guitarrón | `pluck.bass.guitarron` |
| Hammered Dulcimer | `pluck.dulcimer` |
| Hand Claps | `effect.hand-clap` |
| Hand Drum | `drum.hand-drum` |
| Handbells | `pitched-percussion.handbells` |
| Harmonica | `wind.reed.harmonica` |
| Harmonium | `keyboard.harmonium` |
| Harp | `pluck.harp` |
| Harpsichord | `keyboard.harpsichord` |
| Heckelphone | `wind.reed.heckelphone` |
| Hi-hat | `metal.hi-hat` |
| Hi-hat (pedal) | `metal.hi-hat` |
| Honky-tonk Piano | `keyboard.piano.honky-tonk` |
| Horn in A (alto) | `brass.french-horn` |
| Horn in A (basso) | `brass.french-horn` |
| Horn in A♭ (alto) | `brass.french-horn` |
| Horn in A♭ (basso) | `brass.french-horn` |
| Horn in B | `brass.french-horn` |
| Horn in B♭ (alto) | `brass.french-horn` |
| Horn in B♭ (basso) | `brass.french-horn` |
| Horn in C | `brass.french-horn` |
| Horn in C (alto) | `brass.french-horn` |
| Horn in D | `brass.french-horn` |
| Horn in D♭ | `brass.french-horn` |
| Horn in E | `brass.french-horn` |
| Horn in E♭ | `brass.french-horn` |
| Horn in F | `brass.french-horn` |
| Horn in F♯ | `brass.french-horn` |
| Horn in G | `brass.french-horn` |
| Hurdy-gurdy | `strings.hurdy-gurdy` |
| Jam Block (High) | `wood.jam-block` |
| Jam Block (Low) | `wood.jam-block` |
| Jam Block (Medium) | `wood.jam-block` |
| Jam Block (Medium-High) | `wood.jam-block` |
| Jam Block (Medium-Low) | `wood.jam-block` |
| Jawbone | `rattle.jawbone` |
| Jazz Guitar | `pluck.guitar.electric` |
| Kayamba | `rattle.kayamba` |
| Kempyang | `metal.gong.kempyang` |
| Kendhang Ageng | `metal.gong.ageng` |
| Ketuk | `metal.gong.ketuk` |
| Keyboard | `keyboard.piano.electric` |
| Kick Drum (Low) | `drum.kick-drum` |
| Kick Drum (Very Low) | `drum.kick-drum` |
| Kora | `pluck.kora` |
| Koto | `pluck.koto` |
| Large Gong | `metal.gong` |
| Mandolin | `pluck.mandolin` |
| Maraca (High) | `rattle.maraca` |
| Maraca (Low) | `rattle.maraca` |
| Marching Bass Drum (1 line) | `drum.bass-drum` |
| Marching Cymbals (1 line) | `metal.cymbal.clash` |
| Marching French Horn in B♭ | `brass.french-horn` |
| Marching Hi-hat (1 line) | `metal.hi-hat` |
| Marching Ride Cymbal (1 line) | `metal.cymbal.ride` |
| Marching Snare Drum (1 line) | `drum.snare-drum` |
| Marching Snare Drum, Kevlar head (1 line) | `drum.snare-drum` |
| Marching Snare Drum, rim only (1 line) | `drum.snare-drum` |
| Marching Tenor Drum (1 line) | `drum.tenor-drum` |
| Marimba | `pitched-percussion.marimba` |
| Mark Tree | `metal.bells.mark-tree` |
| Mellophone Bugle in G | `brass.bugle.mellophone-bugle` |
| Mellophone in E♭ | `brass.mellophone` |
| Mellophone in F | `brass.mellophone` |
| Melodica | `wind.reed.melodica` |
| Mexican Vihuela | `pluck.vihuela.mexican` |
| Mezzo-soprano | `voice.mezzo-soprano` |
| Mezzo-soprano Saxophone | `wind.reed.saxophone.mezzo-soprano` |
| Mini-bassoon (Quart) | `wind.reed.bassoon` |
| Mini-bassoon (Quint) | `wind.reed.bassoon` |
| Minor Domra | `pluck.domra` |
| Nai | `wind.flutes.panpipes` |
| Oboe | `wind.reed.oboe` |
| Oboe d'Amore | `wind.reed.oboe-damore` |
| Ocarina | `wind.flutes.ocarina` |
| Ondes Martenot | `synth.theremin` |
| Opera Gong | `metal.gong` |
| Ophicleide | `brass.ophicleide` |
| Organ | `keyboard.organ.pipe` |
| Oud | `pluck.oud` |
| Pan Flute | `wind.flutes.panpipes` |
| Pandeiro | `drum.pandeiro` |
| Panpipes | `wind.flutes.panpipes` |
| Pedal Steel Guitar (Two Necks) | `pluck.guitar.pedal-steel` |
| Percussion | `drum.snare-drum` |
| Piano | `keyboard.piano` |
| Pianoforte | `keyboard.piano` |
| Piccolo | `wind.flutes.flute.piccolo` |
| Piccolo Clarinet in A♭ | `wind.reed.clarinet.piccolo.aflat` |
| Piccolo Domra | `pluck.domra` |
| Piccolo in D♭ | `wind.flutes.flute.piccolo` |
| Piccolo Saxophone in B♭ | `wind.reed.saxophone` |
| Piccolo Trumpet in A | `brass.trumpet.piccolo` |
| Piccolo Trumpet in B♭ | `brass.trumpet.piccolo` |
| Portuguese Guitar | `pluck.guitar.portuguese` |
| Portuguese Guitarra | `pluck.guitar.portuguese` |
| Prima Balalaika | `pluck.balalaika.prima` |
| Rainstick | `rattle.rain-stick` |
| Ratchet | `rattle.ratchet` |
| Requinto | `pluck.guitar.requinto` |
| Resonator Guitar | `pluck.guitar.acoustic` |
| Ribbon Crasher | `drum.tambourine` |
| Ride Cymbal (High) | `metal.cymbal.ride` |
| Ride Cymbal (Low) | `metal.cymbal.ride` |
| Roto-tom (High) | `drum.rototom` |
| Roto-tom (Low) | `drum.rototom` |
| Roto-tom (Medium) | `drum.rototom` |
| Roto-tom (Medium-high) | `drum.rototom` |
| Roto-tom (Medium-low) | `drum.rototom` |
| Sampler | `keyboard.piano` |
| Santoor | `pluck.santoor` |
| Sarangi | `strings.sarangi` |
| Secunda Balalaika | `pluck.balalaika.secunda` |
| Semi-acoustic 4-string Bass | `pluck.bass.acoustic` |
| Semi-acoustic 4-string Bass Guitar | `pluck.bass.acoustic` |
| Semi-acoustic Guitar | `pluck.guitar.acoustic` |
| Serpent | `brass.serpent` |
| Shaker | `rattle.shaker` |
| Shakuhachi | `wind.flutes.shakuhachi` |
| Shamisen | `pluck.shamisen` |
| Shehnai | `wind.reed.shenai` |
| Shekere | `rattle.shekere` |
| Side Drum | `drum.snare-drum` |
| Sizzle Cymbal | `metal.cymbal.sizzle` |
| Sleigh Bells | `metal.bells.sleigh-bells` |
| Slenthem | `pitched-percussion.slentem` |
| Small Gong | `metal.gong` |
| Snare Drum | `drum.snare-drum` |
| Sogo | `drum.sogo` |
| Sopranino Clarinet in E♭ | `wind.reed.clarinet.eflat` |
| Sopranino Recorder | `wind.flutes.recorder.sopranino` |
| Sopranino Saxophone in E♭ | `wind.reed.saxophone.sopranino` |
| Soprano | `voice.soprano` |
| Soprano Bugle in G | `brass.bugle.soprano` |
| Soprano Clarinet in A | `wind.reed.clarinet.a` |
| Soprano Clarinet in B♭ | `wind.reed.clarinet.bflat` |
| Soprano Clarinet in C | `wind.reed.clarinet` |
| Soprano Clarinet in D | `wind.reed.clarinet` |
| Soprano Cornet in E♭ | `brass.cornet.soprano` |
| Soprano Flute in E♭ | `wind.flutes.flute` |
| Soprano Glockenspiel | `pitched-percussion.glockenspiel.soprano` |
| Soprano Metallophone | `pitched-percussion.metallophone.soprano` |
| Soprano Recorder | `wind.flutes.recorder.soprano` |
| Soprano Saxophone in B♭ | `wind.reed.saxophone.soprano` |
| Soprano Saxophone in C | `wind.reed.saxophone.soprano` |
| Soprano Xylophone | `pitched-percussion.xylophone.soprano` |
| Soprillo Saxophone in B♭ | `wind.reed.saxophone` |
| Sousaphone | `brass.sousaphone` |
| Sousaphone in B♭ | `brass.sousaphone` |
| Sousaphone in E♭ | `brass.sousaphone` |
| Splash Cymbal | `metal.cymbal.splash` |
| Steel-string Acoustic Guitar | `pluck.guitar.steel-string` |
| String Bass | `strings.contrabass` |
| Strings | `strings.group` |
| Subcontrabass Saxophone | `wind.reed.saxophone.subcontrabass` |
| Surdo | `drum.surdo` |
| Suspended Cymbal | `metal.cymbal.suspended` |
| Tabla baya (larger) | `drum.tabla.bayan` |
| Tabla daya (smaller) | `drum.tabla.dayan` |
| Taiko | `drum.taiko` |
| Tam-tam | `metal.tamtam` |
| Tambourine | `drum.tambourine` |
| Tambura (Female) | `pluck.tambura.female` |
| Tambura (Male) | `pluck.tambura.male` |
| Tanpura (Female) | `pluck.tambura.female` |
| Tanpura (Male) | `pluck.tambura.male` |
| Temple Block (High) | `wood.temple-block` |
| Temple Block (Low) | `wood.temple-block` |
| Temple Block (Medium) | `wood.temple-block` |
| Temple Block (Medium-high) | `wood.temple-block` |
| Temple Block (Medium-low) | `wood.temple-block` |
| Tenor | `voice.tenor` |
| Tenor Banjo | `pluck.banjo.tenor` |
| Tenor Drum (High) | `drum.tenor-drum` |
| Tenor Drum (Low) | `drum.tenor-drum` |
| Tenor Drum (Medium) | `drum.tenor-drum` |
| Tenor Drum (Medium-high) | `drum.tenor-drum` |
| Tenor Drum (Medium-low) | `drum.tenor-drum` |
| Tenor Horn in E♭ | `brass.alto-horn` |
| Tenor Recorder | `wind.flutes.recorder.tenor` |
| Tenor Saxophone | `wind.reed.saxophone.tenor` |
| Tenor Trombone | `brass.trombone` |
| Tenor Trombone in B♭ | `brass.trombone` |
| Tenor Trumpet in E♭ | `brass.trumpet.bass` |
| Tenor Tuba | `brass.euphonium` |
| Tenor Tuba in B♭ | `brass.euphonium` |
| Tenor Viol | `strings.viol.tenor` |
| Tenor Viola da Gamba | `strings.viol.tenor` |
| Tenoroon | `wind.reed.bassoon` |
| Theremin | `synth.theremin` |
| Thundersheet | `effect.thunder` |
| Timbale (Medium-high) | `drum.timbale` |
| Timbale (Medium-low) | `drum.timbale` |
| Timpani | `drum.timpani` |
| Tin Whistle | `wind.flutes.whistle.tin` |
| Tom (High) | `drum.tom-tom` |
| Tom (Low) | `drum.tom-tom` |
| Tom (Medium) | `drum.tom-tom` |
| Tom (Medium-high) | `drum.tom-tom` |
| Tom (Medium-low) | `drum.tom-tom` |
| Tom-tom (High) | `drum.tom-tom` |
| Tom-tom (Low) | `drum.tom-tom` |
| Tom-tom (Medium) | `drum.tom-tom` |
| Tom-tom (Medium-high) | `drum.tom-tom` |
| Tom-tom (Medium-low) | `drum.tom-tom` |
| Treble | `voice.child` |
| Treble Flute in G | `wind.flutes.flute` |
| Treble Recorder | `wind.flutes.recorder.alto` |
| Treble staff | `keyboard.piano` |
| Treble Viol | `strings.viol.treble` |
| Treble Viola da Gamba | `strings.viol.treble` |
| Tres | `pluck.tres` |
| Triangle | `metal.triangle` |
| Trombone | `brass.trombone` |
| Trombone in B♭ | `brass.trombone` |
| Trumpet in A | `brass.trumpet.bflat` |
| Trumpet in B | `brass.trumpet.bflat` |
| Trumpet in B♭ | `brass.trumpet.bflat` |
| Trumpet in C | `brass.trumpet.c` |
| Trumpet in D | `brass.trumpet.d` |
| Trumpet in E | `brass.trumpet` |
| Trumpet in E♭ | `brass.trumpet` |
| Trumpet in F | `brass.trumpet` |
| Tuba | `brass.tuba` |
| Tubular Bells | `pitched-percussion.tubular-bells` |
| Tuned Cowbells | `metal.bells.almglocken` |
| Tuned Gongs | `metal.gong.thai` |
| Udu | `drum.udu` |
| Ukulele | `pluck.ukulele` |
| Upright Bass | `strings.contrabass` |
| Valve Trombone | `brass.trumpet.bass` |
| Valve Trombone in B♭ | `brass.trumpet.bass` |
| Vibraphone | `pitched-percussion.vibraphone` |
| Vibraslap | `rattle.jawbone` |
| Vihuela | `pluck.vihuela` |
| Viola | `strings.viola` |
| Violin | `strings.violin` |
| Violoncello | `strings.cello` |
| Voice | `voice.vocals` |
| Wadaiko | `drum.taiko` |
| Wagner Tuba in B♭ | `brass.wagner-tuba` |
| Wagner Tuba in F | `brass.wagner-tuba` |
| Whip | `effect.whip` |
| Whistle | `effect.whistle` |
| Wind Gong | `metal.gong.chinese` |
| Wood Block (High) | `wood.wood-block` |
| Wood Block (Low) | `wood.wood-block` |
| Wood Block (Medium) | `wood.wood-block` |
| Wood Block (Medium-high) | `wood.wood-block` |
| Wood Block (Medium-low) | `wood.wood-block` |
| Woodwind | `wind.group` |
| Xylophone | `pitched-percussion.xylophone` |
| Xylorimba | `pitched-percussion.xylorimba` |
| Zills | `metal.cymbal.finger` |
| Zink | `brass.serpent` |
| Zink in D | `brass.serpent` |
| Zither | `pluck.zither` |
