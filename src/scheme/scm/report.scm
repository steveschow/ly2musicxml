;;;; Reports what LilyPond knows about a score, for the other modules.
;;;;
;;;; This file only reports.  It decides nothing: it does not know what a fact
;;;; is for, and it never leaves one out because MusicXML does not need it.
;;;;
;;;; It is that of the version in Python, except that it does not write the
;;;; facts to a file but makes the objects of facts.scm.  The tables and the
;;;; procedures that ask LilyPond must stay the same in both.
;;;;
;;;; make-reporter, at the end, has the engraver that collects everything.  The
;;;; tables that follow say which properties are reported.

(define-module (scm report)
  #:use-module (lily)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-9)
  #:use-module (srfi srfi-26)
  #:use-module ((scm model) #:select (make-pitch))
  #:use-module ((scm facts) #:prefix facts:)
  #:use-module ((scm warnings) #:select (error-text))
  #:use-module ((scm export) #:select (export-scores))
  #:export (make-reporter watch-books! options))

;;; =======================================================================
;;; What is reported
;;; =======================================================================

;; The variables that a score can set, with their defaults.
(define options
  '((musicxmlBeams . all) (musicxmlStems . written)
    (musicxmlLineBreaks . none) (musicxmlPageBreaks . none)
    (musicxmlPageSize . #f) (musicxmlStaffSize . #f)))

;; The fields of \header.
(define header-fields
  '(title opus piece composer arranger poet lyricist copyright
    dedication subtitle subsubtitle instrument meter))

;; The classes of events to listen to, in every context.  Marks that can stand
;; inside a note, such as \harmonic, must not be here: when something listens
;; to them, LilyPond no longer keeps them with the note.  They are reported
;; with the event of the note, in its property articulations.
(define event-classes
  '(note-event cluster-note-event rest-event multi-measure-rest-event
    skip-event tuplet-span-event tremolo-span-event percent-event
    double-percent-event repeat-slash-event staff-span-event ottava-event
    sustain-event sostenuto-event breathing-event caesura-event
    articulation-event multi-measure-articulation-event absolute-dynamic-event
    text-script-event part-combine-event multi-measure-text-event
    crescendo-event decrescendo-event text-span-event trill-span-event
    tremolo-event slur-event phrasing-slur-event bend-after-event
    lyric-event hyphen-event extender-event bass-figure-event
    tempo-change-event volta-repeat-end-event volta-span-event
    line-break-event page-break-event page-turn-event
    duration-line-event vowel-transition-event staff-highlight-event
    measure-counter-event measure-spanner-event optional-material-event
    note-grouping-event footnote-event episema-event ligature-event
    pes-or-flexa-event))

;; Properties of events that are not reported, because they only lead back to
;; the score, and the general classes, which say nothing.
(define silent-event-properties '(class origin music-cause))
(define general-classes '(music-event StreamEvent))

;; The types of contexts.  LilyPond cannot list those from which a context is
;; derived, but it can be asked for each.
(define context-types
  '(Staff DrumStaff TabStaff RhythmicStaff GregorianTranscriptionStaff
    KievanStaff MensuralStaff PetrucciStaff VaticanaStaff InnerStaffGroup
    Voice DrumVoice TabVoice CueVoice GregorianTranscriptionVoice KievanVoice
    MensuralVoice PetrucciVoice VaticanaVoice Lyrics
    GregorianTranscriptionLyrics VaticanaLyrics Dynamics ChordNames
    FiguredBass FretBoards NullVoice Devnull NoteNames ChordGrid OneStaff
    PianoStaff GrandStaff StaffGroup ChoirStaff Score))

;; Properties of a context, each time that it gets an event.  Some of them are
;; also properties of a staff: they can change inside a moment, and a note
;; needs them as they are when it comes.
(define event-context-properties
  '(midiInstrument musicxmlInstrument musicxmlSound squashedPosition
    clefGlyph drumStyleTable stringTunings breathMarkType caesuraType
    pedalSustainStyle pedalSostenutoStyle skipTypesetting associatedVoice
    associatedVoiceContext figuredBassAlterationDirection))

;; Properties of each staff at the end of every moment, and of the contexts
;; around it.  LilyPond 2.24 has the time signature under another name.
(define staff-properties
  `(clefGlyph clefPosition clefTransposition cueClefGlyph cueClefPosition
    cueClefTransposition tonic keyAlterations
    ,(if (memq 'timeSignature all-translation-properties)
         'timeSignature
         'timeSignatureFraction)
    instrumentTransposition stringTunings musicxmlInstrument musicxmlSound
    instrumentName shortInstrumentName))
(define group-properties '(instrumentName shortInstrumentName))

;; What a context has set for its graphical objects: the object, then the
;; properties.  Reported as Object.property.
(define (with-keys definitions)
  (map (lambda (row)
         (cons (car row)
               (map (lambda (name)
                      (cons (symbol-append (car row) '. name) name))
                    (cdr row))))
       definitions))

(define staff-definitions
  (with-keys '((StaffSymbol line-count line-positions) (TimeSignature style)
               (InstrumentName details))))
(define event-definitions
  (with-keys '((StaffSymbol line-count line-positions) (OttavaBracket color)
               (PianoPedalBracket color) (SustainPedal color)
               (SostenutoPedal color))))
(define line-definitions
  (with-keys '((VerticalAxisGroup staff-affinity))))

;; Properties of every graphical object, as they are set.  A property holds a
;; value or a function that calculates it; for a function its name is reported.
;; LilyPond must not calculate these, because some depend on the layout.
(define set-properties
  '(transparent stencil direction side-axis break-visibility))

;; The objects beside the staff of which the height is reported, when LilyPond
;; has arranged the pages.
(define placed-objects
  '(TextScript MultiMeasureRestText CombineTextScript InstrumentSwitch
    DynamicText DynamicTextSpanner Hairpin TextSpanner OttavaBracket
    SustainPedal SostenutoPedal UnaCordaPedal PianoPedalBracket
    MetronomeMark RehearsalMark TextMark SectionLabel SegnoMark CodaMark
    JumpScript))

;; For each kind of object: properties that LilyPond may calculate, properties
;; as they are set, and other objects to which it leads.  Left, right, x-parent
;; and y-parent are the ends and the parents.  An object that is not here is
;; reported with the properties above only.
(define object-properties
  (let ((text '(color text font-series font-shape))
        (curve '((color dash-definition) () (left right y-parent)))
        (side '(y-parent)))
    `((NoteHead (color style staff-position))
      (TabNoteHead (color style staff-position text parenthesized))
      (Rest (color))
      (MultiMeasureRest (color measure-count))
      (Accidental (color alteration parenthesized) () (tie))
      (AccidentalCautionary (color alteration parenthesized) () (tie))
      (AccidentalSuggestion (color alteration) () ,side)
      (Parentheses () () (elements))
      (Flag (stroke-style) () (x-parent))
      (Stem (color beaming) () (note-heads beam))
      (Beam (color grow-direction) () (stems))
      (NoteColumn () () (note-heads rest))
      ,@(map (cut list <> '(color) '() side)
             '(Script MultiMeasureRestScript CaesuraScript BreathingSign
               StringNumber BendAfter OttavaBracket))
      ,@(map (cut list <> text '() side)
             '(Fingering StrokeFinger DynamicText TextScript
               MultiMeasureRestText CombineTextScript InstrumentSwitch
               UnaCordaPedal MetronomeMark RehearsalMark TextMark SectionLabel
               SegnoMark CodaMark JumpScript LyricText StanzaNumber
               VoltaBracket))
      (StemTremolo (color flag-count) () ,side)
      ,@(map (cut cons <> curve) '(Tie Slur PhrasingSlur))
      (LaissezVibrerTie (color) () (note-head y-parent))
      (RepeatTie (color) () (note-head y-parent))
      ,@(map (cut list <> '(color arpeggio-direction) '() '(stems))
             '(Arpeggio ChordBracket ChordSlur))
      (Glissando (color style) () (left right))
      (BendSpanner (color style) () (left right))
      (Hairpin (color grow-direction circled-tip) () ,side)
      (DynamicTextSpanner (style ,@text) () ,side)
      (TextSpanner (style bound-details ,@text) () ,side)
      (TrillSpanner (color) () ,side)
      (TrillPitchAccidental (alteration))
      (TupletBracket (color) (bracket-visibility) ,side)
      (TupletNumber (color) (text))
      (BarLine (color glyph glyph-name))
      ,@(map (cut list <> '() '() '(elements))
             '(SystemStartBar SystemStartBrace SystemStartBracket
               SystemStartSquare))
      (LyricExtender (color))
      (ChordName (color begin-of-line-visible))
      (FretBoard (dot-placement-list fret-diagram-details))
      (BassFigure (color transparent))
      ,@(map (cut list <> '(color))
             '(Clef CueClef CueEndClef KeySignature TimeSignature
               StaffSymbol)))))

;;; =======================================================================
;;; The state of a report
;;; =======================================================================

;; One score while LilyPond works on it.  Score is its context, or #f, and
;; result is the score-report, whose lists are in reverse order until the end.
;; Known leads from each context, event and object of LilyPond to the one of
;; facts.scm, and last from a context to an alist of its values that were
;; reported last.  Contexts are those that LilyPond has not ended.  Objects has
;; a birth for each object, last first, and ends leads from an object to the
;; moment at which it ended.
(define-record-type <report>
  (make-report score result known last contexts objects ends)
  report?
  (score report-score)
  (result report-result set-report-result!)
  (known report-known)
  (last report-last)
  (contexts report-contexts set-report-contexts!)
  (objects report-objects set-report-objects!)
  (ends report-ends))

;; What is known of an object from the moment of its creation.
(define-record-type <birth>
  (make-birth object context time)
  birth?
  (object birth-object)
  (context birth-context)
  (time birth-time))

(define (new-report score)
  (make-report score (facts:new-score-report '()) (make-hash-table)
               (make-hash-table) '() '() (make-hash-table)))

;; Returns what stands for a context, event or object.  Make makes an empty one
;; when it is new, and announce then fills it.  It is stored first, because an
;; event can lead back to itself through another one.
(define* (known! report thing make #:optional (announce (const #f)))
  (or (hashq-ref (report-known report) thing)
      (let ((new (make)))
        (hashq-set! (report-known report) thing new)
        (announce new)
        new)))

(define (add-history! report kind data)
  (let ((result (report-result report)))
    (facts:set-score-report-history!
     result (acons kind data (facts:score-report-history result)))))

;; Adds an error in the form of score-report-errors.  A context that is not
;; known yet is left out, because reading it could be the error.
(define (add-error! report kind name text time context)
  (let ((result (report-result report)))
    (facts:set-score-report-errors!
     result
     (cons (list (format #f "~a ~a (~a) is not exported"
                         (if (memq kind '(event object)) "an" "a") kind name)
                 text
                 (and time (fact report time))
                 (and context (hashq-ref (report-known report) context)))
           (facts:score-report-errors result)))))

;;; =======================================================================
;;; Values
;;; =======================================================================

;; Returns the form of a value for the exporter.  What needs no other form is
;; returned as it is.
(define (fact report value)
  (cond
   ((or (symbol? value) (string? value) (number? value) (boolean? value)
        (null? value))
    value)
   ((and (pair? value) (procedure? (car value)))
    (markup-fact report (car value) (cdr value)))
   ((pair? value)
    (cons (fact report (car value)) (fact report (cdr value))))
   ((ly:moment? value)
    (cons (ly:moment-main value) (ly:moment-grace value)))
   ;; The middle C of LilyPond has octave 0, and here octave 4.
   ((ly:pitch? value)
    (make-pitch (ly:pitch-notename value) (ly:pitch-alteration value)
                (+ 4 (ly:pitch-octave value))))
   ((ly:context? value) (known! report value facts:new-context))
   ((ly:grob? value) (known! report value facts:new-object))
   ((ly:stream-event? value) (report-event report #f value))
   ((char? value) (string value))
   (else value)))

;; Returns the form of the values in an alist.
(define (facts report fields)
  (map (lambda (field) (cons (car field) (fact report (cdr field)))) fields))

;;; =======================================================================
;;; Markups
;;; =======================================================================

(define lily-module (resolve-module '(lily)))

;; Whether the score itself defines a markup command.
(define (score-command? command)
  (let ((name (procedure-name command)))
    (not (and name
              (module-variable lily-module name)
              (eq? command (module-ref lily-module name))))))

;; Returns the markup of facts.scm for a command and its arguments.  Types says
;; for each argument whether it is a markup.  For a command that the score
;; defines, prints gets the markups that it prints, after LilyPond's own work.
(define (markup-fact report command arguments)
  (define types
    (map (lambda (type)
           (cond ((eq? type markup?) 'markup)
                 ((eq? type markup-list?) 'markup-list)
                 (else 'other)))
         (or (markup-command-signature command)
             (map (const markup?) arguments))))
  (define diagram (facts report (diagram-fields command arguments)))
  (define result
    (facts:make-markup (or (procedure-name command) 'unknown-markup) types
                       (map (cut fact report <>) arguments) #f
                       (assq-ref diagram 'placements)
                       (or (assq-ref diagram 'details) '())))
  (if (and (current-book) (score-command? command))
      (postpone! (current-book)
                 (lambda ()
                   (facts:set-markup-prints!
                    result
                    (map (cut fact report <>)
                         (printed-markups command arguments))))))
  result)

;; A chord diagram in a text is written in a language of its own, which
;; LilyPond reads: placements then has the same form as for a verbose one.
(define (diagram-fields command arguments)
  (define parse
    (case (procedure-name command)
      ((fret-diagram-markup) (@@ (lily) fret-parse-definition-string))
      ((fret-diagram-terse-markup)
       (@@ (lily) fret-parse-terse-definition-string))
      (else #f)))
  (if parse
      (let ((result (parse '(()) (last arguments))))
        `((placements . ,(cdr result))
          (details . ,(chain-assoc-get 'fret-diagram-details (car result)
                                       '()))))
      '()))

;; The markups that a command of the score prints, found by running it.  This
;; must wait until LilyPond has written the pages, because the command can
;; count how often it is called.  LilyPond looks up its own functions while a
;; command runs, so that for that time others can stand in their place: those
;; that print a markup also note it, an error does not end LilyPond, and a
;; warning does not come twice.  Empty when the command draws without markups
;; or fails.
(define (printed-markups command arguments)
  (define layout (ly:parser-lookup '$defaultpaper))
  ;; The width of a line does not change the words.  LilyPond 2.24 has another
  ;; name for the defaults.
  (define properties
    (list (append '((line-width . 100) (font-encoding . latin1))
                  (ly:output-def-lookup
                   layout 'property-defaults
                   (ly:output-def-lookup layout 'text-font-defaults '())))))
  (define found '())
  (define inside? (make-parameter #f))
  (define (noting name ->markups)
    (define print (module-ref lily-module name))
    (cons name
          (lambda (layout properties text)
            (if (not (inside?)) (set! found (append found (->markups text))))
            (parameterize ((inside? #t)) (print layout properties text)))))
  (with-functions
   (list (noting 'interpret-markup list)
         (noting 'interpret-markup-list identity)
         (cons 'ly:error (lambda arguments (throw 'command-failed)))
         (cons 'ly:warning (const #f)))
   (lambda ()
     (false-if-exception (apply command layout properties arguments))))
  found)

;; Calls process while functions of LilyPond are replaced: pairs of a name and
;; the function to be used.
(define (with-functions functions process)
  (define originals
    (map (lambda (entry)
           (cons (car entry) (module-ref lily-module (car entry))))
         functions))
  (define (use entry)
    (module-set! lily-module (car entry) (cdr entry)))
  (dynamic-wind
    (lambda () (for-each use functions))
    process
    (lambda () (for-each use originals))))

;;; =======================================================================
;;; Facts
;;; =======================================================================

;; The present time.  All contexts have the same one, but one that has ended
;; must not be asked.
(define (now report)
  (ly:context-current-moment (report-score report)))

;; Calls process.  An error in it is kept with the name of what it concerns,
;; and with the time and the context if they are known.
(define* (guarded report kind name process #:optional time context)
  (catch #t
    process
    (lambda (key . arguments)
      (add-error! report kind name (error-text key arguments) time context)
      #f)))

;;; Contexts

;; Whether LilyPond has not ended a context yet.  One that has ended is no
;; longer inside a Score.  It must not be asked for anything: LilyPond crashes
;; when it is asked for the present time.
(define (alive? context)
  (->bool (ly:context-find context 'Score)))

(define (is? context type)
  (eq? context (ly:context-find context type)))

(define (parents context)
  (let ((parent (ly:context-parent context)))
    (if (and parent (alive? parent)) (cons parent (parents parent)) '())))

;; The properties of a context, and those that it has set for its objects.
(define (context-values context names definitions)
  (append
   (map (lambda (name) (cons name (ly:context-property context name))) names)
   (append-map
    (lambda (row)
      (let ((definition (ly:context-grob-definition context (car row))))
        (map (lambda (key)
               (cons (car key)
                     (with-color (cdr key)
                                 (ly:assoc-get (cdr key) definition '()))))
             (cdr row))))
    definitions)))

;; The values that differ from those that are known.  One that is not known yet
;; is new only when it is set.
(define (changed-values values known)
  (remove (lambda (value)
            (let ((old (assq (car value) known)))
              (if old
                  (equal? (cdr old) (cdr value))
                  (null? (cdr value)))))
          values))

;; Reports the values of a context that differ from those reported last.
(define (report-values! report context values)
  (let* ((last (hashq-ref (report-last report) context '()))
         (new (changed-values values last)))
    (if (pair? new)
        (begin
          (hashq-set! (report-last report) context
                      (append new (remove (lambda (value)
                                            (assq (car value) new))
                                          last)))
          (let* ((context (fact report context))
                 (values (facts report new)))
            (add-history! report 'set
                          (list context (fact report (now report))
                                values)))))))

(define (report-staff-of! report context)
  (report-values! report context
                  (list (cons 'staff (or (ly:context-find context 'Staff)
                                         '())))))

(define (welcome! report context)
  (set-report-contexts! report (cons context (report-contexts report)))
  (let ((new (fact report context)))
    (facts:set-context-type! new (ly:context-name context))
    (facts:set-context-types! new
                              (filter (cut is? context <>) context-types))
    (facts:set-context-id! new (ly:context-id context))
    (facts:set-context-parent! new (fact report (ly:context-parent context)))
    (add-history! report 'context new))
  (report-values! report context
                  (context-values context
                                  '(alignAboveContext alignBelowContext)
                                  line-definitions))
  (report-staff-of! report context)
  (for-each
   (lambda (class)
     (ly:add-listener
      (lambda (event)
        (guarded report 'event class (cut report-event report context event)
                 (now report) context))
      (ly:context-event-source context) class))
   event-classes))

;; The end of a moment: what has changed in the staves and around them, and
;; the staff of each other context.
(define (report-contexts! report)
  (define staves '())
  (set-report-contexts! report (filter alive? (report-contexts report)))
  (for-each (lambda (context)
              (if (is? context 'Staff)
                  (set! staves (cons context staves))
                  (report-staff-of! report context)))
            (reverse (report-contexts report)))
  (for-each (lambda (staff)
              (report-values! report staff
                              (context-values staff staff-properties
                                              staff-definitions)))
            (reverse staves))
  (for-each (lambda (context)
              (report-values! report context
                              (context-values context group-properties '())))
            (delete-duplicates (append-map parents staves) eq?)))

;;; Events

;; Reports an event, unless it has been reported, and returns it.
;; Context is #f for one that was found inside another event or as the cause of
;; an object.
(define (report-event report context event)
  (known!
   report event facts:new-event
   (lambda (new)
     ;; A context that has ended can still get events.
     (if (and context (alive? context))
         (begin
           (report-staff-of! report context)
           (report-values! report context
                           (context-values context event-context-properties
                                           event-definitions))))
     (let ((classes (lset-difference eq? (ly:event-property event 'class)
                                     general-classes)))
       (facts:set-event-context! new (fact report context))
       (facts:set-event-now! new (and context (fact report (now report))))
       (if (pair? classes) (facts:set-event-classes! new classes))
       (facts:set-event-values! new (facts report (event-values event)))
       (if context (add-history! report 'event new))))))

;; A property that LilyPond has changed is in both lists, first as it is now.
(define (event-values event)
  (remove (lambda (value)
            (or (memq (car value) silent-event-properties)
                (null? (cdr value))))
          (delete-duplicates
           (append (ly:prob-mutable-properties event)
                   (ly:prob-immutable-properties event))
           (lambda (a b) (eq? (car a) (car b))))))

;;; Graphical objects

(define (object-row object)
  (let ((row (assq-ref object-properties (grob::name object))))
    (append (or row '()) (make-list (- 3 (length (or row '()))) '()))))

;; The objects to which a property leads, or one end or parent.
(define (related object name)
  (let ((value (case name
                 ((left) (ly:spanner-bound object LEFT))
                 ((right) (ly:spanner-bound object RIGHT))
                 ((x-parent) (ly:grob-parent object X))
                 ((y-parent) (ly:grob-parent object Y))
                 (else (ly:grob-object object name #f)))))
    (cond ((ly:grob-array? value) (ly:grob-array->list value))
          ((ly:grob? value) value)
          (else '()))))

;; The values of some properties of an object, without those that are not set.
;; Get is the function of LilyPond that reads one.
(define (object-values object names get)
  (filter-map (lambda (name)
                (let ((value (with-color name (get object name))))
                  (and (not (null? value)) (cons name value))))
              names))

;; The value of a property, calculated now when LilyPond has a function for it.
;; ly:grob-property must not be used: it stores the result in the object, and
;; LilyPond would then print what was right before it broke the lines.
(define (calculated object name)
  (let* ((stored (ly:grob-property-data object name))
         (value (if (ly:unpure-pure-container? stored)
                    (ly:unpure-pure-container-unpure-part stored)
                    stored)))
    (if (procedure? value) (value object) value)))

;; Reports an object.
(define (report-object! report birth)
  (let* ((object (birth-object birth))
         (row (object-row object)))
    (let ((new (fact report object)))
      (facts:set-object-name! new (grob::name object))
      (facts:set-object-context! new (fact report (birth-context birth)))
      (facts:set-object-now! new (fact report (birth-time birth)))
      (facts:set-object-end!
       new (fact report (hashq-ref (report-ends report) object)))
      (facts:set-object-event! new (fact report (event-cause object)))
      (facts:set-object-live! new #t)
      (facts:set-object-settings!
       new
       (facts report (object-values object
                                    (append set-properties (second row))
                                    ly:grob-property-data)))
      (facts:set-object-values!
       new
       (facts report
              (append (object-values object (first row) calculated)
                      (stem-direction object)
                      (object-values object (third row) related))))
      (let ((result (report-result report)))
        (facts:set-score-report-objects!
         result (cons new (facts:score-report-objects result)))))))

;; A color can be a name, which LilyPond turns into numbers.
(define (with-color name value)
  (if (and (eq? name 'color) (string? value)
           (not (string-prefix? "#" value)))
      (css-color value)
      value))

;; The direction that LilyPond chooses for a stem, as chosen-direction, when an
;; option asks for it.  LilyPond crashes when it has to find that of a stem
;; under a beam between staves before it arranges the page.
(define (stem-direction stem)
  (if (and (eq? (grob::name stem) 'Stem)
           (eq? (ly:parser-lookup 'musicxmlStems) 'all)
           (not (between-staves? (related stem 'beam))))
      (list (cons 'chosen-direction (calculated stem 'direction)))
      '()))

;; Whether a beam has stems in several staves.  It is empty for no beam.
(define (between-staves? beam)
  (and (ly:grob? beam)
       (pair? (cdr (delete-duplicates
                    (map (cut ly:grob-object <> 'staff-symbol #f)
                         (related beam 'stems))
                    eq?)))))

;;; Time

;; The contexts that count bars, first that of the highest staff: the score, or
;; each staff.
(define (timing-contexts report score)
  (let ((timings (filter-map
                  (lambda (context)
                    (and (alive? context) (is? context 'Staff)
                         (ly:context-find context 'Timing)))
                  (reverse (report-contexts report)))))
    (if (null? timings) (list score) (delete-duplicates timings eq?))))

(define (starts-bar? timing)
  (eq? #t (ly:context-property timing 'measureStartNow)))

;; Started has the contexts that started a bar earlier in this moment: LilyPond
;; 2.24 no longer knows that at the end, when this is reported.
(define (report-step! report score started)
  (add-history!
   report 'step
   (cons
    (fact report (now report))
    (map (lambda (timing)
           (facts report
                  `((starts . ,(or (->bool (memq timing started))
                                   (starts-bar? timing)))
                    ,@(context-values timing
                                      '(currentBarNumber measurePosition
                                        measureLength timing)
                                      '()))))
         (timing-contexts report score)))))

;;; =======================================================================
;;; Books and files
;;; =======================================================================

;; A book while LilyPond processes it: the reports of its scores so far, and
;; what must wait until the pages are written: procedures, last first.
(define-record-type <book>
  (make-book reports waiting)
  book?
  (reports book-reports set-book-reports!)
  (waiting book-waiting set-book-waiting!))

(define current-book (make-parameter #f))
(define inside-text? (make-parameter #f))

;; Keeps a procedure for later.
(define (postpone! book process)
  (set-book-waiting! book (cons process (book-waiting book))))

;; The name that LilyPond gives to the PDF of a book, without a number.
(define (book-file-name book)
  (let ((suffix ((@@ (lily) get-current-suffix) book))
        (name ((@@ (lily) get-current-filename) book)))
    (if (string? suffix) (format #f "~a-~a" name suffix) name)))

;; The titles of a book or a part of one, and what is in it.  LilyPond has its
;; lists in reverse order.  Since 2.27 a part is not a book, and has no parts.
(define (book-fields report book)
  `((header . ,(header-fields-of report (ly:book-header book)))
    (parts . ,(if (ly:book? book)
                  (map (cut book-fields report <>)
                       (reverse (ly:book-book-parts book)))
                  '()))
    (scores . ,(map (cut score-fields report <>)
                    (reverse (filter ly:score? (ly:book-scores book)))))))

;; A score is processed once for each layout, or once when it has no output
;; block at all, but never when its music has no length.
(define (score-fields report score)
  `((header . ,(header-fields-of report (ly:score-header score)))
    (length . ,(fact report (ly:music-length (ly:score-music score))))
    (kinds . ,(map (cut ly:output-def-lookup <> 'output-def-kind)
                   (ly:score-output-defs score)))))

;; Header is #f or empty when there is no \header block.
(define (header-fields-of report header)
  (facts
   report
   (if (module? header)
       (filter-map (lambda (field)
                     (and (module-variable header field)
                          (cons field (module-ref header field))))
                   header-fields)
       '())))

;; Puts a function of our own in the place of one of LilyPond.  Wrap gets the
;; original one and returns the new one.  LilyPond keeps this for all files on
;; its command line, so the original one must be kept with it.
(define (replace-function! name wrap)
  (let* ((variable (module-variable lily-module name))
         (present (variable-ref variable))
         (original (or (procedure-property present 'musicxml-original)
                       present))
         (new (wrap original)))
    (set-procedure-property! new 'musicxml-original original)
    (variable-set! variable new)))

;; Calls process.  An error in it becomes a warning.
(define (or-warn process)
  (catch #t
    process
    (lambda (key . arguments)
      (ly:warning "musicxml: ~a in the exporter: ~a"
                  "something is not exported, because of an error"
                  (error-text key arguments)))))

;; From now on LilyPond exports each book that it processes.
(define (watch-books!)
  (for-each (cut replace-function! <> exporting-book)
            '(ly:book-process ly:book-process-to-systems))
  (replace-function! 'ly:score-embedded-format marking-text))

;; Scores inside texts are told from the others by this.
(define (marking-text format-score)
  (lambda arguments
    (parameterize ((inside-text? #t))
      (apply format-score arguments))))

;; Processes a book as LilyPond does, and exports it after that: nothing that
;; goes wrong here can then harm the pages.  When LilyPond fails, the scores
;; that are complete by then are still exported.
(define (exporting-book process)
  (lambda (book . arguments)
    (let ((state (make-book '() '()))
          (report (new-report #f)))
      (parameterize ((current-book state))
        (catch #t
          (lambda () (apply process book arguments))
          (lambda (key . details)
            (finish-book! state report book)
            (apply throw key details)))
        (finish-book! state report book)))))

(define (finish-book! state report book)
  (if (pair? (book-reports state))
      (or-warn
       (lambda ()
         (let ((headers (facts:headers-of (book-fields report book)))
               (reports (reverse (book-reports state))))
           (run-waiting! state)
           (set-headers! reports headers)
           (export-scores reports (book-file-name book)
                          (lambda (text)
                            (ly:warning "musicxml: ~a" text))))))))

;; What has waited can lead to other commands, which are then added.
(define (run-waiting! state)
  (let ((waiting (reverse (book-waiting state))))
    (set-book-waiting! state '())
    (for-each (lambda (process) (process)) waiting)
    (if (pair? waiting) (run-waiting! state))))

;; Scores inside texts are not among those of the book.
(define (set-headers! reports headers)
  (for-each facts:set-score-report-headers!
            (remove (lambda (report)
                      (assq-ref (facts:score-report-head report) 'text))
                    reports)
            headers))

;;; =======================================================================
;;; The engraver
;;; =======================================================================

;; Tables of LilyPond that the exporter needs.
(define (set-head! report)
  (facts:set-score-report-head!
   (report-result report)
   (facts
    report
    `((version . ,(lilypond-version))
      (type . ,(ly:context-name (report-score report)))
      (text . ,(inside-text?))
      (options . ,(map (lambda (option)
                         (list (car option) (ly:parser-lookup (car option))
                               (cdr option)))
                       options))
      (drums . ,(ly:parser-lookup 'midiDrumPitches))
      (programs . ,(@@ (lily) instrument-names-alist))
      (bar-lines . ,(@@ (lily) bar-glyph-alist))))))

(define (output-def-values definition names)
  (map (lambda (name) (cons name (ly:output-def-lookup definition name '())))
       names))

;; The end of the score, with the staff size and the page.
(define (set-end! report objects)
  (define layout (and (pair? objects) (ly:grob-layout (first objects))))
  (define paper (and layout (ly:output-def-parent layout)))
  (facts:set-score-report-end!
   (report-result report)
   `((scale . ,(if layout (ly:output-def-lookup layout 'output-scale) #f))
     (paper . ,(if (ly:output-def? paper)
                   (output-def-values paper
                                      '(output-scale paper-width paper-height
                                        left-margin right-margin top-margin
                                        bottom-margin))
                   '())))))

;; A height in thousandths of the space between two staff lines.
(define (thousandths height)
  (inexact->exact (round (* 1000 height))))

;; The height of the top line of a staff above its middle.
(define (top-line symbol)
  (define space (ly:staff-symbol-staff-space symbol))
  (define positions (ly:grob-property symbol 'line-positions '()))
  (/ (* space (if (pair? positions)
                  (apply max positions)
                  (1- (ly:grob-property symbol 'line-count 5))))
     2))

;; The heights in a system: a pair of each object beside a staff, or symbol of
;; a staff, and its height above the origin of the system.  For a staff it is
;; that of its top line.  Only objects that have been reported count.
(define (system-heights report system)
  (define (height object)
    (define name (grob::name object))
    ;; A line that goes on in another system is a copy there.
    (define original (or (ly:grob-original object) object))
    (define staff? (eq? name 'StaffSymbol))
    (and (or staff? (memq name placed-objects))
         (hashq-ref (report-known report) original)
         (cons (fact report original)
               (thousandths
                (+ (ly:grob-relative-coordinate object system Y)
                   (if staff? (top-line object) 0))))))
  (filter-map height
              (ly:grob-array->list (ly:grob-object system 'all-elements))))

;; When LilyPond has arranged the pages, adds the times at which the systems
;; and pages of a score start, and the heights of its objects, to its result.
;; The score is found by its objects.
(define (watch-pages! report objects)
  (define result (report-result report))
  (define paper (ly:output-def-parent (ly:grob-layout (first objects))))
  (define other (ly:output-def-lookup paper 'page-post-process #f))
  (define (systems page)
    (filter ly:grob? (map (cut ly:prob-property <> 'system-grob #f)
                          (ly:prob-property page 'lines '()))))
  ;; Objects at a break have no system of their own.
  (define (own systems)
    (define whole
      (any (lambda (object)
             (let ((system (ly:grob-system object)))
               (and (ly:grob? system) (ly:grob-original system))))
           objects))
    (filter (lambda (system) (eq? (ly:grob-original system) whole)) systems))
  (define (starts systems)
    (map (compose ly:moment-main grob::when) systems))
  ;; Systems has a list for each page.
  (define (report-pages! systems)
    (define own-systems (own (concatenate systems)))
    (define heights (map (cut system-heights report <>) own-systems))
    (facts:set-score-report-systems! result (starts own-systems))
    (facts:set-score-report-pages!
     result (starts (own (map first (filter pair? systems)))))
    (facts:set-score-report-heights! result heights))
  (ly:output-def-set-variable!
   paper 'page-post-process
   (lambda (layout pages)
     ;; The score can have such a function of its own.
     (if (procedure? other) (other layout pages))
     (or-warn (cut report-pages! (map systems pages))))))

;; Adds the report of a score to that of its book.
(define (keep-report! report objects)
  (let ((book (current-book)) (result (report-result report)))
    (facts:set-score-report-history!
     result (reverse (facts:score-report-history result)))
    (facts:set-score-report-objects!
     result (reverse (facts:score-report-objects result)))
    (facts:set-score-report-errors!
     result (reverse (facts:score-report-errors result)))
    (if (and (pair? objects) (not (inside-text?)))
        (watch-pages! report objects))
    (set-book-reports! book (cons result (book-reports book)))))

;; Returns the engraver that reports a score, for the context Score.
;;
;; LilyPond calls its parts in this order.  initialize comes once, before the
;; music.  At each moment the listeners get the events; then come
;; process-music, acknowledgers for each new object, and
;; stop-translation-timestep.  finalize comes once, after the music, but
;; before LilyPond breaks it into lines.
(define (make-reporter score)
  (define report (new-report score))
  (define started '())
  (define (guard process) (guarded report 'score 'score process))
  (make-engraver
   ((initialize engraver)
    (guard
     (lambda ()
       (set-head! report)
       (welcome! report score)
       (ly:add-listener
        (lambda (event)
          (guard (cut welcome! report (ly:event-property event 'context))))
        (ly:context-events-below score) 'AnnounceNewContext))))
   (acknowledgers
    ((grob-interface engraver object source)
     (set-report-objects!
      report (cons (make-birth object (ly:translator-context source)
                               (now report))
                   (report-objects report)))))
   (end-acknowledgers
    ((grob-interface engraver object source)
     (hashq-set! (report-ends report) object (now report))))
   ((process-music engraver)
    (guard (lambda ()
             (set! started (filter starts-bar?
                                   (timing-contexts report score))))))
   ((stop-translation-timestep engraver)
    (guard (lambda ()
             (report-contexts! report)
             (report-step! report score started)
             (set! started '()))))
   ;; LilyPond can change or remove an object while it processes the music, so
   ;; they are all reported here.
   ((finalize engraver)
    (let* ((births (filter (lambda (birth)
                             (grob::is-live? (birth-object birth)))
                           (reverse (report-objects report))))
           (objects (map birth-object births)))
      (for-each (lambda (birth)
                  (guarded report 'object (grob::name (birth-object birth))
                           (cut report-object! report birth)
                           (birth-time birth) (birth-context birth)))
                births)
      (guard (cut set-end! report objects))
      (if (current-book)
          (or-warn (cut keep-report! report objects)))))))
