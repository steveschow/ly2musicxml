;;;; The table from events to what is made of them.
;;;;
;;;; Every event of a score comes here in the order in which LilyPond sent it.
;;;; voice-events and score-events have a procedure for each class of event.

(define-module (scm reading events)
  #:use-module ((lily) #:select (ly:duration? ly:duration-scale))
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm facts)
  #:use-module (scm reading settings)
  #:use-module (scm reading state)
  #:use-module (scm reading text)
  #:use-module (scm reading tuplets)
  #:export (unread-events warn-of-event read-event! new-staff-lines
            add-staff-lines!))

;; Events that are not exported, and give a warning.
(define unread-events
  '(duration-line-event finger-glide-event vowel-transition-event
    staff-highlight-event measure-counter-event measure-spanner-event
    optional-material-event note-grouping-event footnote-event episema-event
    ligature-event pes-or-flexa-event))

;; Events that are not exported from one kind of line without a staff.
(define unread-in-lines
  '((other note-event)
    (dynamics note-event)
    (figures percent-event double-percent-event repeat-slash-event)))

;; LilyPond prints and plays a note without a pitch as the middle C.
(define middle-c (make-pitch 0 0 4))

(define (warn-of-event state event)
  ((state-warn state)
   (format #f "~a is not exported" (first (event-classes event)))))

;;; =======================================================================
;;; Notes and rests
;;; =======================================================================

;; Returns what plays a note.  Context is the voice, and drum the name of the
;; drum, or #f.
(define (read-instrument state context drum)
  (define midi-name (and (not drum) (get-name context 'midiInstrument)))
  (define program
    (and midi-name
         (let ((program (assoc-ref (state-programs state) midi-name)))
           (if (integer? program)
               program
               (begin
                 ((state-warn state)
                  (string-append "the midiInstrument \"" midi-name
                                 "\" is not known"))
                 #f)))))
  (define drum-pitch (and drum (assq-ref (state-drums state) drum)))
  (make-instrument (or drum midi-name) (->bool drum)
                   (get-name context 'musicxmlInstrument)
                   (get-name context 'musicxmlSound)
                   program
                   ;; The number 60 is the middle C, which is C of octave 4.
                   (and (pitch? drum-pitch)
                        (+ 12 (pitch-semitones drum-pitch)))))

;; Returns what LilyPond's drum style has for a drum: a pair of its sign, or
;; #f, and its position.
(define (drum-style context drum)
  (define table (get context 'drumStyleTable))
  (define row (and drum (hash-table? table) (hashq-ref table drum)))
  (if (pair? row)
      (let ((sign (second row)))
        ;; A sign can have properties after it.
        (cons (style-name (if (pair? sign) (car sign) sign)) (third row)))
      '(#f . 0)))

;; Returns whether LilyPond need not print the notes of a voice at their pitch.
(define (moves-notes? context)
  (or (integer? (get context 'squashedPosition))
      (member (get context 'clefGlyph)
              '("clefs.percussion" "clefs.varpercussion"))))

;; Returns whether an event lasts, which MusicXML needs.
(define (has-length? state event)
  (or (positive? (event-length event))
      (begin
        ((state-warn state) "a note or rest of length zero is not exported")
        #f)))

;; Adds a chord or rest to a voice, and returns it.  Kind is notes, rest or
;; bar-rest.
(define (add-chord! state source kind event)
  (define context (voice-source-context source))
  (define voice (voice-source-voice source))
  (define now (event-now event))
  (define duration (get event 'duration))
  (define tuplets
    (tuplets-around state source now (ly:duration-scale duration)))
  (define chord
    (new-chord kind event (duration->written duration) (tuplet-ratio tuplets)))
  (define staff (get context 'staff))
  (if (eq? #t (get context 'skipTypesetting))
      ((state-warn state)
       "marks in a passage that LilyPond leaves out are not exported"))
  (if (context-is? context 'CueVoice)
      (add-item! chord (build-item 'cue #f)))
  (set-voice-source-tuplets! source (open-tuplets source now))
  (note-tuplet-ends! source chord)
  (set-voice-chords! voice (cons chord (voice-chords voice)))
  (collect! (voice-source-chords source) now chord)
  (hashq-set! (state-chord-voices state) chord source)
  (hashq-set! (state-chord-staffs state) chord staff)
  (collect! (staff-source-chords (staff-of state staff)) now chord)
  chord)

;; Adds a note, to the chord that starts and ends with it or to a new one.
(define (read-note! state source event)
  (define context (voice-source-context source))
  (define now (event-now event))
  (define drum (get event 'drum-type))
  (define marks (get-items event 'articulations))
  (define (add-note!)
    (define style (drum-style context drum))
    (define note
      (make-note (and (not drum) (or (get event 'pitch) middle-c))
                 (and (or drum (moves-notes? context))
                      (make-staff-place (cdr style)
                                        (1- (line-count context))))
                 (read-instrument state context drum) '()))
    (define chord
      (or (find (lambda (chord)
                  (and (eq? (chord-kind chord) 'notes)
                       (= (chord-duration chord) (event-length event))))
                (collected (voice-source-chords source) now))
          (add-chord! state source 'notes event)))
    (set-chord-notes! chord (append (chord-notes chord) (list note)))
    (for-each
     (lambda (mark)
       (hashq-set! (state-places state) mark
                   (build-place source now #:chord chord #:note note
                                #:drum-sign (car style)))
       (if (event-from? mark 'harmonic-event)
           (add-item! note (build-item 'harmonic #f))))
     (cons event marks))
    (for-each
     (lambda (mark)
       (if (memq (first (event-classes mark)) unread-events)
           (warn-of-event state mark)))
     marks)
    (if (event-from? event 'cluster-note-event)
        (add-item! note (build-item 'notehead #f 'style 'cluster))))
  (if (has-length? state event) (add-note!)))

;; Makes a reader for rests.  Kind is rest or bar-rest.  One with a pitch
;; stands at that height.
(define (rest-reader kind)
  (lambda (state source event)
    (define pitch (get event 'pitch))
    (if (and (ly:duration? (get event 'duration)) (has-length? state event))
        (let ((chord (add-chord! state source kind event)))
          (hashq-set! (state-places state) event
                      (build-place source (event-now event) #:chord chord))
          (if (pitch? pitch)
              (add-item! chord (build-item 'height #f 'pitch pitch)))))))

;; Keeps the time of a skip, which counts beside a percent repeat.
(define (read-skip! state source event)
  (define start (now-time (event-now event)))
  (set-voice-source-skips! source
                           (acons start (+ start (event-length event))
                                  (voice-source-skips source))))

;; Keeps one repetition of a percent repeat.
(define (read-repeat! state source event)
  (set-voice-source-repeats! source
                             (cons event (voice-source-repeats source))))

;;; =======================================================================
;;; Events of which the object is read
;;; =======================================================================

;; Keeps the place of an event for the objects that it causes.
(define (read-place! state source event)
  (hashq-set! (state-places state) event
              (build-place source (event-now event))))

;; Makes a reader for breaths and caesuras.  Name is the property of the
;; context that says what LilyPond prints for one.  The marks on the event have
;; the same place.
(define (breath-reader name)
  (lambda (state source event)
    (define place
      (build-place source (event-now event)
                   #:mark-type (get (voice-source-context source) name)))
    (for-each (cut hashq-set! (state-places state) <> place)
              (cons event (get-items event 'articulations)))))

;;; =======================================================================
;;; The staff
;;; =======================================================================

;; Reads \stopStaff and \startStaff.  Both at one time, in any order, leave the
;; lines there.
(define (read-staff-span! state source event)
  (define staff
    (staff-of state (get (voice-source-context source) 'staff)))
  (cond ((not staff))
        ((start? event) (set-staff-source-stopped! staff (event-now event)))
        ((not (equal? (staff-source-stopped staff) (event-now event)))
         (set-staff-source-stopped! staff #t))))

;; A line of a staff that LilyPond starts and ends with events: an octave line
;; or a pedal.  Staff is the context of the staff, and source the voice that
;; got the event; stop is #f while it is open.
(define-object staff-line staff kind source start properties stop)

;; Several voices can send the same event, and a new line can start before the
;; old one is ended.  A line is kept until all staves are known.  Both lists
;; have the last one first.
(define-object staff-lines open closed)

(define (new-staff-lines)
  (make-staff-lines '() '()))

;; The staff to which a line of a voice belongs.
(define (line-staff source)
  (define context (voice-source-context source))
  (get context 'staff context))

;; Returns the open line of a kind on the staff of a voice, or #f.
(define (open-line state source kind)
  (define staff (line-staff source))
  (find (lambda (line)
          (and (eq? (staff-line-staff line) staff)
               (eq? (staff-line-kind line) kind)))
        (staff-lines-open (state-staff-lines state))))

;; Closes an open line, unless it has just started.
(define (close-line! state line now)
  (define lines (state-staff-lines state))
  (if (not (equal? (staff-line-start line) now))
      (begin
        (set-staff-line-stop! line now)
        (set-staff-lines-open! lines (delq line (staff-lines-open lines)))
        (set-staff-lines-closed! lines
                                 (cons line (staff-lines-closed lines))))))

(define (stop-line! state source kind now)
  (let ((line (open-line state source kind)))
    (if line (close-line! state line now))))

;; Opens a line, unless one of this kind has just started.
(define (start-line! state source kind now . properties)
  (define lines (state-staff-lines state))
  (stop-line! state source kind now)
  (if (not (open-line state source kind))
      (set-staff-lines-open!
       lines
       (cons (make-staff-line (line-staff source) kind source now
                              (names->alist properties) #f)
             (staff-lines-open lines)))))

;; The objects that LilyPond prints at the start of each line of a staff.  A
;; later name counts when there are several.
(define printed-lines
  '((octave-line OttavaBracket)
    (sustain PianoPedalBracket SustainPedal)
    (sostenuto PianoPedalBracket SostenutoPedal)))

;; Adds all lines to their staves.  Open ones end with the score.
(define (add-staff-lines! state)
  (define lines (state-staff-lines state))
  ;; The printed objects with their staves, by kind and start of their line.
  (define printed (make-hash-table))
  (define (add! line)
    (define start (staff-line-start line))
    (define staff (staff-at state (staff-line-source line) start))
    (define properties (staff-line-properties line))
    (define object
      (assq-ref (hash-ref printed (cons (staff-line-kind line) start) '())
                staff))
    ;; LilyPond makes no octave line on some staves.
    (if (and staff (or object (not (eq? (staff-line-kind line) 'octave-line))))
        (add-span! state (staff-line-kind line)
                   (staff-source-staff staff) (staff-source-staff staff)
                   (alist-delete 'side properties eq?)
                   `(,(assq 'side properties) (object . ,object)) '()
                   #:start-now start #:stop-now (staff-line-stop line))))
  (for-each (cut close-line! state <> (cons (state-end state) 0))
            (reverse (staff-lines-open lines)))
  (for-each
   (lambda (row)
     (define (add-object! object)
       (if (printed? object)
           (collect! printed (cons (car row) (object-now object))
                     (cons (staff-of-place state (place-of state object))
                           object))))
     (for-each (lambda (name)
                 (for-each add-object! (collectedq (state-named state) name)))
               (cdr row)))
   printed-lines)
  (for-each add! (reverse (staff-lines-closed lines))))

;; Returns the color that a voice sets for all objects of a name.
(define (definition-color source name)
  (color-text (get (voice-source-context source)
                   (symbol-append name '.color))))

;; Starts an octave line, or ends it when the number is 0.
(define (read-ottava! state source event)
  (define number (get-number event 'ottava-number))
  (define now (event-now event))
  (stop-line! state source 'octave-line now)
  (if (not (zero? number))
      (start-line! state source 'octave-line now
                   'number number
                   'side (if (positive? number) 'above 'below)
                   'color (definition-color source 'OttavaBracket))))

;; Makes a reader for a pedal.  Kind is that of the items, style-property the
;; property of the context with its style, and sign the name of the objects for
;; its signs.
(define (pedal-reader kind style-property sign)
  (lambda (state source event)
    (define now (event-now event))
    (define style
      (style-name (get (voice-source-context source) style-property)))
    (if (start? event)
        (start-line! state source kind now
                     'style style 'side 'below
                     'color (definition-color source
                              (if (eq? style 'bracket)
                                  'PianoPedalBracket
                                  sign)))
        (stop-line! state source kind now))))

;;; =======================================================================
;;; The score
;;; =======================================================================

;; Returns the time of an event without its grace time.
(define (main-now event)
  (cons (now-time (event-now event)) 0))

;; Reads the speed of a \tempo in quarter notes, also of one that is not
;; printed.  For a range it is the middle.
(define (read-tempo! state event)
  (define unit (get event 'tempo-unit))
  (define speed (get event 'metronome-count))
  (if (and (ly:duration? unit) speed)
      (let* ((low (if (pair? speed) (car speed) speed))
             (high (and (pair? speed) (cdr speed)))
             (middle (if high (/ (inexact->exact (+ low high)) 2) low))
             (written (duration->written unit)))
        (add-score-item!
         state
         (build-item 'speed (main-now event)
                     'speed (* 4 (written-length written) middle)
                     'metronome (make-metronome written low high #f))))))

;; Makes a reader for breaks that the score forces.  Kind is line-break or
;; page-break.
(define (break-reader kind)
  (lambda (state event)
    (if (eq? (get event 'break-permission) 'force)
        (add-score-item! state
                         (build-item kind (main-now event) 'written #t)))))

;; Reads the end of a repeat, with how many times it is played.
(define (read-repeat-end! state event)
  (add-score-item! state
                   (build-item 'repeat-end (main-now event)
                               'times
                               (1+ (get-number event 'return-count 1)))))

;; Reads the start or end of an ending of a repeat.
(define (read-volta! state event)
  (define numbers (get event 'volta-numbers '()))
  (define time (now-time (event-now event)))
  (define same
    (filter (lambda (ending) (equal? (ending-numbers ending) numbers))
            (state-endings state)))
  (if (start? event)
      (if (not (any (lambda (ending) (= (ending-start ending) time)) same))
          (set-state-endings! state (cons (make-ending numbers time #f)
                                          (state-endings state))))
      (let ((open (find (lambda (ending) (not (ending-end ending))) same)))
        (if open (set-ending-end! open time)))))

;;; =======================================================================
;;; The tables
;;; =======================================================================

;; Events that only tell where their objects belong.
(define place-events
  '(articulation-event multi-measure-articulation-event absolute-dynamic-event
    text-script-event part-combine-event multi-measure-text-event
    crescendo-event decrescendo-event text-span-event trill-span-event
    tremolo-event slur-event phrasing-slur-event bend-after-event))

(define voice-events
  `(,@(map (cut cons <> read-place!) place-events)
    (note-event . ,read-note!)
    (cluster-note-event . ,read-note!)
    (rest-event . ,(rest-reader 'rest))
    (multi-measure-rest-event . ,(rest-reader 'bar-rest))
    (tuplet-span-event . ,read-tuplet!)
    (tremolo-span-event . ,read-tremolo!)
    (skip-event . ,read-skip!)
    (percent-event . ,read-repeat!)
    (double-percent-event . ,read-repeat!)
    (repeat-slash-event . ,read-repeat!)
    (staff-span-event . ,read-staff-span!)
    (ottava-event . ,read-ottava!)
    (sustain-event
     . ,(pedal-reader 'sustain 'pedalSustainStyle 'SustainPedal))
    (sostenuto-event
     . ,(pedal-reader 'sostenuto 'pedalSostenutoStyle 'SostenutoPedal))
    (breathing-event . ,(breath-reader 'breathMarkType))
    (caesura-event . ,(breath-reader 'caesuraType))))

;; Those that a line of dynamics cannot have.
(define sounding-events
  '(note-event cluster-note-event rest-event multi-measure-rest-event))

(define score-events
  `((tempo-change-event . ,read-tempo!)
    (volta-repeat-end-event . ,read-repeat-end!)
    (volta-span-event . ,read-volta!)
    (line-break-event . ,(break-reader 'line-break))
    (page-break-event . ,(break-reader 'page-break))
    (page-turn-event . ,(break-reader 'page-break))))

;; Reads an event for its voice or for the score, and gives the warnings for
;; one that is not exported.
(define (read-event! state event)
  (define context (event-context event))
  (define kind (context-kind context))
  (define source (voice-of state context))
  (for-each
   (lambda (class)
     (define read-for-score (assq-ref score-events class))
     (define read-for-voice (assq-ref voice-events class))
     (if (memq class (or (assq-ref unread-in-lines kind) '()))
         ((state-warn state)
          (format #f "~a in ~a is not exported" class (context-type context))))
     (if (memq class unread-events)
         (warn-of-event state event))
     (if read-for-score
         (read-for-score state event))
     (if (and source read-for-voice
              (not (and (eq? kind 'dynamics) (memq class sounding-events))))
         (read-for-voice state source event)))
   (event-classes event)))
