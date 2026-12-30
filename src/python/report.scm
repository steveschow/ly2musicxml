;;;; Reports what LilyPond knows about a score, for the exporter in Python.
;;;;
;;;; This file only reports.  It decides nothing: it does not know what a fact
;;;; is for, and it never leaves one out because MusicXML does not need it.
;;;; Everything that has to be decided is in the folder musicxml.
;;;;
;;;; The report of a book is a file with one JSON object on each line.  Its key
;;;; "line" says what it is about.  The lines come in this order:
;;;;
;;;;   book      the titles, and which scores there are
;;;;   prints    what the markup commands of the score print
;;;;   for each score:
;;;;     score     tables and options that hold for all of it
;;;;     context, set, event, step
;;;;               while LilyPond goes through the music, moment by moment
;;;;     object    each graphical object, at the end of the music
;;;;     end       the size of the staff and the page
;;;;   pages     for each score, where its systems and pages start, and the
;;;;             heights of what stands beside its staves
;;;;
;;;; A line "error" can stand anywhere in a score.
;;;;
;;;; make-reporter, at the end, has the engraver that is called for all this.
;;;; The tables that follow say which properties are reported.

(define-module (report)
  #:use-module (lily)
  #:use-module (ice-9 popen)
  #:use-module (ice-9 rdelim)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-9)
  #:use-module (srfi srfi-26)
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

;; One score.  Score is its context, or #f, and port collects its lines.
;; Numbers leads from each context, event and object that has been reported to
;; its number, and last from a context to an alist of its values that were
;; reported last.  Contexts are those that LilyPond has not ended.  Objects has
;; a birth for each object, last first, and ends leads from an object to the
;; moment at which it ended.
(define-record-type <report>
  (make-report score port numbers last count contexts objects ends)
  report?
  (score report-score)
  (port report-port)
  (numbers report-numbers)
  (last report-last)
  (count report-count set-report-count!)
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
  (make-report score (open-output-string) (make-hash-table) (make-hash-table)
               0 '() '() (make-hash-table)))

;; Returns the number of a context, event or object.  One that is new gets the
;; next number, and is then reported by announce.  The number is stored first,
;; because an event can lead back to itself through another one.
(define* (number-of report thing #:optional (announce (const #f)))
  (or (hashq-ref (report-numbers report) thing)
      (let ((number (1+ (report-count report))))
        (set-report-count! report number)
        (hashq-set! (report-numbers report) thing number)
        (announce)
        number)))

;;; =======================================================================
;;; Values as JSON
;;; =======================================================================

;; These procedures run for every value, so none of them defines another one
;; inside: Guile keeps a table of all procedures with a name, and needs ever
;; longer to clean it.

(define special-characters
  (char-set-union (char-set #\" #\\) (ucs-range->char-set 0 32)))

(define (write-text text port)
  (write-char #\" port)
  (if (string-index text special-characters)
      (string-for-each (cut write-character <> port) text)
      (display text port))
  (write-char #\" port))

(define (write-character character port)
  (let ((code (char->integer character)))
    (cond ((memv character '(#\" #\\))
           (write-char #\\ port)
           (write-char character port))
          ((< code 32)
           (display "\\u" port)
           (display (string-pad (number->string code 16) 4 #\0) port))
          (else (write-char character port)))))

;; Writes things between an opening and a closing text, with commas.
(define (write-series things write-one open close port)
  (display open port)
  (fold (lambda (thing first?)
          (if (not first?) (write-char #\, port))
          (write-one thing)
          #f)
        #t things)
  (display close port))

;; Writes pairs of a key and a value as a JSON object.
(define (write-fields report fields port)
  (write-series fields
                (lambda (field)
                  (write-text (key-text (car field)) port)
                  (write-char #\: port)
                  (write-value report (cdr field) port))
                "{" "}" port))

(define (key-text key)
  (if (symbol? key) (symbol->string key) (format #f "~a" key)))

;; Writes a value that JSON does not have, as an object with one key.
(define (write-tagged report key content port)
  (display "{\"$" port)
  (display key port)
  (display "\":" port)
  (write-value report content port)
  (write-char #\} port))

;; A value that is to be written as a JSON object with these keys.
(define-record-type <fields>
  (make-fields alist)
  fields?
  (alist fields-alist))

;; The arguments of a markup command.  They can start with a function, and
;; must still not be taken for a markup.
(define-record-type <arguments>
  (make-arguments list)
  arguments?
  (list arguments-list))

;; Writes any value of LilyPond.
(define (write-value report value port)
  (cond
   ((boolean? value) (display (if value "true" "false") port))
   ((string? value) (write-text value port))
   ((symbol? value) (write-text (symbol->string value) port))
   ((char? value) (write-text (string value) port))
   ((and (number? value) (exact? value) (integer? value)) (display value port))
   ((fields? value) (write-fields report (fields-alist value) port))
   ((arguments? value) (write-list report (arguments-list value) port))
   ((and (list? value) (not (starts-with-function? value)))
    (write-list report value port))
   (else
    (let ((form (special-form report value)))
      (write-tagged report (car form) (cdr form) port)))))

(define (write-list report values port)
  (write-series values (cut write-value report <> port) "[" "]" port))

;; Whether a list is a markup, or a name with a markup, which looks like a
;; list that starts with the name.
(define (starts-with-function? value)
  (and (pair? value)
       (or (procedure? (car value))
           (and (pair? (cdr value)) (procedure? (cadr value))))))

;; What stands for a value that JSON does not have: the key that says what it
;; is, and the content.  {"$pitch": [0, 0, 1]} is a pitch.  Contexts, events
;; and objects are written as their numbers.
(define (special-form report value)
  (cond
   ((number? value)
    (if (exact? value)
        (list 'fraction (numerator value) (denominator value))
        (cons 'real (number->string value))))
   ((ly:moment? value)
    (list 'moment (ly:moment-main value) (ly:moment-grace value)))
   ((ly:pitch? value)
    (list 'pitch (ly:pitch-notename value) (ly:pitch-alteration value)
          (ly:pitch-octave value)))
   ((ly:duration? value)
    (list 'duration (ly:duration-log value) (ly:duration-dot-count value)
          (ly:duration-scale value)))
   ((ly:context? value) (cons 'context (number-of report value)))
   ((ly:grob? value) (cons 'object (number-of report value)))
   ((ly:stream-event? value) (cons 'event (report-event report #f value)))
   ((ly:music? value) (cons 'music (music-fields value)))
   ((hash-table? value) (cons 'table (hash-map->list cons value)))
   ((procedure? value)
    (cons 'procedure (key-text (or (procedure-name value) ""))))
   ((and (pair? value) (procedure? (car value)))
    (cons 'markup (make-fields (markup-fields (car value) (cdr value)))))
   ((pair? value) (list 'pair (car value) (cdr value)))
   (else (cons 'other (format #f "~a" value)))))

(define (music-fields music)
  (make-fields
   (cons (cons 'name (ly:music-property music 'name))
         (filter-map
          (lambda (name)
            (let ((value (ly:music-property music name)))
              (and (not (null? value)) (cons name value))))
          '(duration element elements articulations span-direction numerator
            denominator)))))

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

;; A markup is a list of a command and its arguments.  Types says for each
;; argument whether it is a markup.  For a command that the score defines,
;; prints has the markups that it prints.
(define (markup-fields command arguments)
  (define types
    (map (lambda (type)
           (cond ((eq? type markup?) 'markup)
                 ((eq? type markup-list?) 'markup-list)
                 (else 'other)))
         (or (markup-command-signature command)
             (map (const markup?) arguments))))
  `((command . ,(or (procedure-name command) 'unknown-markup))
    (types . ,types)
    (arguments . ,(make-arguments arguments))
    ,@(if (and (current-book) (score-command? command))
          `((prints . ,(postpone! (current-book)
                                  (cut printed-markups command arguments))))
          '())
    ,@(diagram-fields command arguments)))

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
;; must wait until LilyPond has written the pages, because the command can count
;; how often it is called.  LilyPond looks up its own functions while a command
;; runs, so that for that time others can stand in their place: those that
;; print a markup also note it, an error does not end LilyPond, and a warning
;; does not come twice.  Empty when the command draws without markups or fails.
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
;;; Lines of the report
;;; =======================================================================

;; Writes one line.  The text is made first, because a value in it can lead to
;; an event or object that needs a line of its own before this one.
(define (write-line! report kind . fields)
  (let ((text (call-with-output-string
               (cut write-fields report (acons 'line kind fields) <>))))
    (display text (report-port report))
    (newline (report-port report))))

;; The present time.  All contexts have the same one, but one that has ended
;; must not be asked.
(define (now report)
  (ly:context-current-moment (report-score report)))

;; Calls process.  An error in it becomes a line that says what it concerns,
;; with the time and the context if they are known.  A context that has no
;; number yet is left out, because reading it could be the error.
(define* (guarded report kind name process #:optional (time '()) context)
  (catch #t
    process
    (lambda (key . arguments)
      (write-line! report 'error (cons 'kind kind) (cons 'name name)
                   (cons 'time time)
                   (cons 'context
                         (if (hashq-ref (report-numbers report) context)
                             context
                             '()))
                   (cons 'text (error-text key arguments)))
      #f)))

(define (error-text key arguments)
  (if (and (>= (length arguments) 3) (string? (second arguments))
           (list? (third arguments)))
      (apply format #f (second arguments) (third arguments))
      (format #f "~a ~s" key arguments)))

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
          (write-line! report 'set (cons 'context context)
                       (cons 'time (now report))
                       (cons 'values (make-fields new)))))))

(define (report-staff-of! report context)
  (report-values! report context
                  (list (cons 'staff (or (ly:context-find context 'Staff)
                                         '())))))

(define (welcome! report context)
  (set-report-contexts! report (cons context (report-contexts report)))
  (write-line! report 'context (cons 'number context)
               (cons 'type (ly:context-name context))
               (cons 'types (filter (cut is? context <>) context-types))
               (cons 'id (ly:context-id context))
               (cons 'parent (or (ly:context-parent context) '()))
               (cons 'time (now report)))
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

;; Reports an event, unless it has been reported, and returns its number.
;; Context is #f for one that was found inside another event or as the cause of
;; an object.
(define (report-event report context event)
  (number-of
   report event
   (lambda ()
     ;; A context that has ended can still get events.
     (if (and context (alive? context))
         (begin
           (report-staff-of! report context)
           (report-values! report context
                           (context-values context event-context-properties
                                           event-definitions))))
     (write-line! report 'event
                  (cons 'number event)
                  (cons 'context (or context '()))
                  (cons 'time (if context (now report) '()))
                  (cons 'classes
                        (lset-difference eq? (ly:event-property event 'class)
                                         general-classes))
                  (cons 'values (make-fields (event-values event)))))))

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
    (write-line!
     report 'object
     (cons 'number object)
     (cons 'name (grob::name object))
     (cons 'context (birth-context birth))
     (cons 'time (birth-time birth))
     (cons 'end (hashq-ref (report-ends report) object '()))
     (cons 'event (or (event-cause object) '()))
     (cons 'set
           (make-fields (object-values object
                                       (append set-properties (second row))
                                       ly:grob-property-data)))
     (cons 'values
           (make-fields
            (append (object-values object (first row) calculated)
                    (stem-direction object)
                    (object-values object (third row) related)))))))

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
  (write-line!
   report 'step
   (cons 'time (now report))
   (cons 'timings
         (map (lambda (timing)
                (make-fields
                 `((context . ,timing)
                   (starts . ,(or (->bool (memq timing started))
                                  (starts-bar? timing)))
                   ,@(context-values timing
                                     '(currentBarNumber measurePosition
                                       measureLength timing)
                                     '()))))
              (timing-contexts report score)))))

;;; =======================================================================
;;; Books and files
;;; =======================================================================

;; A book while LilyPond processes it: the port that collects its report, the
;; number of its scores so far, and what must wait until the pages are written:
;; pairs of a number and a function that returns markups, last first.
(define-record-type <book>
  (make-book port count waiting waiting-count)
  book?
  (port book-port)
  (count book-count set-book-count!)
  (waiting book-waiting set-book-waiting!)
  (waiting-count book-waiting-count set-book-waiting-count!))

(define current-book (make-parameter #f))
(define inside-text? (make-parameter #f))

;; How many numbers of files have been used for each name of a PDF.
(define file-counts (make-hash-table))

;; Keeps a function for later and returns its number.
(define (postpone! book find-markups)
  (let ((number (book-waiting-count book)))
    (set-book-waiting-count! book (1+ number))
    (set-book-waiting! book (acons number find-markups (book-waiting book)))
    number))

;; The name that LilyPond gives to the PDF of a book, without a number.
(define (book-file-name book)
  (let ((suffix ((@@ (lily) get-current-suffix) book))
        (name ((@@ (lily) get-current-filename) book)))
    (if (string? suffix) (format #f "~a-~a" name suffix) name)))

;; The titles of a book or a part of one, and what is in it.  LilyPond has its
;; lists in reverse order.  Since 2.27 a part is not a book, and has no parts.
(define (book-fields book)
  (make-fields
   `((header . ,(header-fields-of (ly:book-header book)))
     (parts . ,(if (ly:book? book)
                   (map book-fields (reverse (ly:book-book-parts book)))
                   '()))
     (scores . ,(map score-fields
                     (reverse (filter ly:score? (ly:book-scores book))))))))

;; A score is processed once for each layout, or once when it has no output
;; block at all, but never when its music has no length.
(define (score-fields score)
  (make-fields
   `((header . ,(header-fields-of (ly:score-header score)))
     (length . ,(ly:music-length (ly:score-music score)))
     (kinds . ,(map (cut ly:output-def-lookup <> 'output-def-kind)
                    (ly:score-output-defs score))))))

;; Header is #f or empty when there is no \header block.
(define (header-fields-of header)
  (make-fields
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
    (let ((state (make-book (open-output-string) 0 '() 0))
          (report (new-report #f)))
      (parameterize ((current-book state))
        (catch #t
          (lambda () (apply process book arguments))
          (lambda (key . details)
            (finish-book! state report book)
            (apply throw key details)))
        (finish-book! state report book)))))

(define (finish-book! state report book)
  (if (positive? (book-count state))
      (or-warn
       (lambda ()
         (write-line! report 'book (cons 'content (book-fields book)))
         (write-waiting! state report)
         (export-report! (book-file-name book)
                         (get-output-string (report-port report))
                         (get-output-string (book-port state)))))))

;; What has waited can lead to other commands, which are then added.
(define (write-waiting! state report)
  (let ((waiting (reverse (book-waiting state))))
    (set-book-waiting! state '())
    (for-each (lambda (entry)
                (write-line! report 'prints (cons 'number (car entry))
                             (cons 'markups ((cdr entry)))))
              waiting)
    (if (pair? waiting) (write-waiting! state report))))

;; Saves the parts of a report in a file and starts Python.
(define (export-report! name . texts)
  (let* ((file (string-append name ".musicxml-report"))
         (port (open-file file "w")))
    (set-port-encoding! port "UTF-8")
    (for-each (cut display <> port) texts)
    (close-port port)
    (run-exporter file name)
    (delete-file file)))

(define folder (dirname (current-filename)))

;; Python answers with a line for each warning, and one with the number of files
;; so far.
(define (run-exporter file name)
  (define python (or (getenv "PYTHON") "python3"))
  (define pipe
    (open-pipe* OPEN_READ python
                (string-append folder "/export.py") file name
                (number->string (hash-ref file-counts name 0))))
  (set-port-encoding! pipe "UTF-8")
  (let loop ((line (read-line pipe)))
    (if (not (eof-object? line))
        (begin
          (cond
           ((string-prefix? "warning " line)
            (ly:warning "musicxml: ~a" (substring line 8)))
           ((string-prefix? "count " line)
            (hash-set! file-counts name
                       (string->number (substring line 6)))))
          (loop (read-line pipe)))))
  (let ((status (status:exit-val (close-pipe pipe))))
    (cond
     ((eqv? status 0))
     ((eqv? status 127)
      (ly:warning "musicxml: cannot run ~s; install Python 3, or set the ~a"
                  python "environment variable PYTHON to its path"))
     (else (ly:warning "musicxml: ~a in the exporter: Python has stopped"
                       "nothing is exported, because of an error")))))

;;; =======================================================================
;;; The engraver
;;; =======================================================================

;; Tables of LilyPond that the exporter needs.
(define (write-score-line! report)
  (write-line!
   report 'score
   (cons 'version (lilypond-version))
   (cons 'type (ly:context-name (report-score report)))
   (cons 'text (inside-text?))
   (cons 'options
         (make-fields (map (lambda (option)
                             (cons (car option)
                                   (list (ly:parser-lookup (car option))
                                         (cdr option))))
                           options)))
   (cons 'drums (ly:parser-lookup 'midiDrumPitches))
   (cons 'programs (@@ (lily) instrument-names-alist))
   (cons 'bar-lines (@@ (lily) bar-glyph-alist))))

(define (output-def-values definition names)
  (map (lambda (name) (cons name (ly:output-def-lookup definition name '())))
       names))

;; The end of the score, with the staff size and the page.
(define (write-end-line! report score objects)
  (define layout (and (pair? objects) (ly:grob-layout (first objects))))
  (define paper (and layout (ly:output-def-parent layout)))
  (write-line!
   report 'end
   (cons 'time (now report))
   (cons 'scale (if layout (ly:output-def-lookup layout 'output-scale) '()))
   (cons 'paper
         (make-fields
          (if (ly:output-def? paper)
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
         (hashq-ref (report-numbers report) original)
         (cons original
               (thousandths
                (+ (ly:grob-relative-coordinate object system Y)
                   (if staff? (top-line object) 0))))))
  (filter-map height
              (ly:grob-array->list (ly:grob-object system 'all-elements))))

;; Returns a report that goes on with the numbers of another, with no lines.
(define (continued report)
  (define new (new-report (report-score report)))
  (make-report (report-score new) (report-port new) (report-numbers report)
               (report-last new) (report-count report) '() '()
               (report-ends new)))

;; When LilyPond has arranged the pages, adds a line to the report of the book
;; with the times at which the systems and pages of a score start, and the
;; heights of its objects.  The score is found by its objects.  Number is its
;; place in the report of the book.
(define (watch-pages! book number score-report objects)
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
  ;; Systems has a list for each page.
  (define (report-pages! systems)
    (define report (continued score-report))
    (define own-systems (own (concatenate systems)))
    (define first-systems (own (map first (filter pair? systems))))
    (write-line! report 'pages (cons 'score number)
                 (cons 'systems (map grob::when own-systems))
                 (cons 'pages (map grob::when first-systems))
                 (cons 'heights
                       (map (cut system-heights report <>) own-systems)))
    (display (get-output-string (report-port report)) (book-port book)))
  (ly:output-def-set-variable!
   paper 'page-post-process
   (lambda (layout pages)
     ;; The score can have such a function of its own.
     (if (procedure? other) (other layout pages))
     (or-warn (cut report-pages! (map systems pages))))))

;; Adds the report of a score to that of its book.
(define (keep-report! report objects)
  (let ((book (current-book)))
    (display (get-output-string (report-port report)) (book-port book))
    (if (and (pair? objects) (not (inside-text?)))
        (watch-pages! book (book-count book) report objects))
    (set-book-count! book (1+ (book-count book)))))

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
       (write-score-line! report)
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
      (guard (cut write-end-line! report score objects))
      (if (current-book)
          (or-warn (cut keep-report! report objects)))))))
