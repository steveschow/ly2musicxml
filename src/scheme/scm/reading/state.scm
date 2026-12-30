;;;; What the reading stage knows of a score, and where things belong.
;;;;
;;;; A source is a staff, a voice or a line of LilyPond together with what has
;;;; been made of it.  A place says where an event or object is: its source,
;;;; its time and its note or chord.  All modules of this folder use one state.
;;;;
;;;; While the score is read, the items, settings and voices in the model and
;;;; the chords of a voice are in reverse order: the last one is first.
;;;; seal-voice! puts the chords right, and finish everything else.

(define-module (scm reading state)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm facts)
  #:use-module (scm warnings)
  #:export (context-kind start? new-staff-source new-voice-source last-chord
            chords-after seal-voice! move-voice! place-voice build-place
            new-state new-span! try try-at staff-of voice-of staff-at
            staff-of-place chord-at chord-before place-objects! place-of
            note-of chord-of voice-of-chord add-item! add-score-item!
            add-span! new-chord color-text object-color object-side
            event-from?))

;; The types of contexts by what the exporter makes of them.  Lines without a
;; staff come before staves, from which LilyPond derives them.
(define context-kinds
  '((lyrics Lyrics GregorianTranscriptionLyrics VaticanaLyrics)
    (dynamics Dynamics)
    (chords ChordNames)
    (figures FiguredBass)
    (frets FretBoards)
    (nothing NullVoice Devnull)
    (other NoteNames ChordGrid OneStaff)
    (staff Staff DrumStaff TabStaff RhythmicStaff GregorianTranscriptionStaff
           KievanStaff MensuralStaff PetrucciStaff VaticanaStaff
           InnerStaffGroup)
    (voice Voice DrumVoice TabVoice CueVoice GregorianTranscriptionVoice
           KievanVoice MensuralVoice PetrucciVoice VaticanaVoice)))

;; Objects that hold others in a line, which then have the side of that line.
(define line-spanners
  '(DynamicLineSpanner SustainPedalLineSpanner SostenutoPedalLineSpanner
    UnaCordaPedalLineSpanner))

;; Returns the kind of a context, or #f.  Its own name decides, or else the
;; types from which it is derived.
(define (context-kind context)
  (define (kind-if fits?)
    (let ((row (find (lambda (row) (any fits? (cdr row))) context-kinds)))
      (and row (car row))))
  (or (kind-if (cut eq? <> (context-type context)))
      (kind-if (cut context-is? context <>))))

;; Whether an event starts something.  The direction of an end is 1.
(define (start? event)
  (eqv? (get event 'span-direction) -1))

;;; =======================================================================
;;; Sources and places
;;; =======================================================================

;; A staff.  Start-values has the properties for the export that it has at its
;; start.  Stopped is #t after \stopStaff, or the time of the last \startStaff.
;; Chords has those of all its voices by their time; latest is an alist with
;; the last setting of each kind.
(define-object staff-source context staff start-values stopped chords latest)

(define (new-staff-source context)
  (make-staff-source context (make-staff '() '() '()) #f #f
                     (make-hash-table) '()))

;; A voice, or a line of dynamics, which is like a voice without notes.  Moves
;; are pairs of the context of a staff and the time from which the voice is
;; there, the last one first.  Tuplets has those that can still be open, the
;; innermost last.  Side is that of all items of a line of dynamics.  Skips are
;; pairs of start and end.  Row has all chords and nows their times, both as
;; vectors in the order of time.
(define-object voice-source
  context voice moves tuplets chords row nows side skips repeats)

(define (new-voice-source context)
  (make-voice-source context (make-voice '() '() #f) '() '()
                     (make-hash-table) #() #() #f '() '()))

;; Gives a voice its chords, in the order of time.
(define (seal-voice! source chords)
  (set-voice-chords! (voice-source-voice source) chords)
  (set-voice-source-row! source (list->vector chords))
  (set-voice-source-nows! source (list->vector (map chord-now chords))))

(define (chord-before-index source index)
  (and (positive? index)
       (vector-ref (voice-source-row source) (1- index))))

;; Returns the last chord or rest that starts before a time, or #f.
(define (last-chord source now)
  (chord-before-index source
                      (lower-index (voice-source-nows source) now now<?)))

;; Returns the last chord or rest that starts before a time or at it, or #f.
(define (latest-chord source now)
  (chord-before-index source
                      (upper-index (voice-source-nows source) now now<?)))

;; Returns the first of the chords and rests after one of a voice for which
;; stop? is true, and those before it, as two values.  #f is for none.
(define (chords-after source chord stop?)
  (define row (voice-source-row source))
  (define first-index
    (let search ((index (lower-index (voice-source-nows source)
                                     (chord-now chord) now<?)))
      (if (eq? (vector-ref row index) chord) (1+ index) (search (1+ index)))))
  (let loop ((index first-index) (passed '()))
    (cond ((>= index (vector-length row)) (values #f (reverse passed)))
          ((stop? (vector-ref row index))
           (values (vector-ref row index) (reverse passed)))
          (else (loop (1+ index) (cons (vector-ref row index) passed))))))

;; Puts a voice on a staff, given by its context, from a time on.
(define (move-voice! source staff now)
  (set-voice-source-moves! source
                           (acons staff now (voice-source-moves source))))

;; Returns the context of the staff on which a voice is at a time, or #f when
;; it has none.
(define (voice-staff-context source now)
  (define moves (voice-source-moves source))
  (and (pair? moves)
       (car (or (find (lambda (move) (not (now<? now (cdr move)))) moves)
                (last moves)))))

;; Where an event or an object is.  Source is a voice-source, a staff-source or
;; #f.  Two more things are read with the event: drum-sign is the mark that
;; belongs to a drum, and mark-type is what LilyPond prints for a breath or a
;; caesura.
(define-object place source now chord note drum-sign mark-type)

(define* (build-place source now
                      #:key (chord #f) (note #f) (drum-sign #f) (mark-type #f))
  (make-place source now chord note drum-sign mark-type))

;; Returns the voice-source, or #f when the place is not in a voice.
(define (place-voice place)
  (let ((source (place-source place)))
    (and (voice-source? source) source)))

;; An ending of a repeat: a list of its numbers, and the times of its start and
;; its end, or #f when that is not known.
(define-object ending numbers start end)

;;; =======================================================================
;;; The state
;;; =======================================================================

;; Everything that the readers share while they read one score.  The replay of
;; the history (see build) fills the sources, the measures and the places of
;; events.  What comes after it adds the places of objects and the items.
;;
;;   report, options, warn       what reading gets
;;   drums, programs             LilyPond's tables of drums and of General MIDI
;;   sources                     the source of each context
;;   staves, voices, lines       all sources (lines: see structure), and lines
;;   ordered                     from top to bottom
;;   end, starts, bars, own-bars the measures (see measures); starts has the
;;                               last one first
;;   items, items-at             the items of the score, last first, and by
;;                               time
;;   tuplets, endings, names, signs, connected, staff-lines
;;                               what becomes items or groups at the end, last
;;                               first
;;   places                      by event or object
;;   tuplet-of                   by the event that starts the tuplet
;;   chord-voices, chord-staffs  the voice of each chord, and the context of
;;                               its staff
;;   caused, named               objects by the event that has caused them, and
;;                               by name
;;   spans                       how many lines have a number
(define-object state
  report options warn drums programs
  sources staves voices lines ordered
  end starts bars own-bars
  items items-at tuplets endings names signs connected staff-lines
  places tuplet-of chord-voices chord-staffs caused named spans
  failures)

(define (new-state report options warn)
  (define head (score-report-head report))
  (define caused (make-hash-table))
  (define named (make-hash-table))
  (for-each (lambda (object)
              (collectq! named (object-name object) object)
              (if (object-event object)
                  (collectq! caused (object-event object) object)))
            (score-report-objects report))
  (make-state report options warn
              (assq-ref head 'drums) (assq-ref head 'programs)
              (make-hash-table) '() '() '() '()
              0 '() (make-hash-table) #f
              '() (make-hash-table) '() '() (make-hash-table) '() '() #f
              (make-hash-table) (make-hash-table) (make-hash-table)
              (make-hash-table) caused named 0
              (reverse (score-report-errors report))))

;; Returns a number that joins the ends of a line.
(define (new-span! state)
  (set-state-spans! state (1+ (state-spans state)))
  (state-spans state))

;; Calls a reader.  An error leaves out only what it reads.  Now and context
;; are where this is in the score, or #f.  The warning is given when the score
;; has been read, because only then the bars and names are known.  Returns the
;; result, or #f after an error.
(define (try-at state now context failure process . arguments)
  (catch-error
   (lambda () (apply process arguments))
   (lambda (key . details)
     (set-state-failures! state
                          (cons (list failure (error-text key details) now
                                      context)
                                (state-failures state)))
     #f)))

;; The same without a place.
(define (try state failure process . arguments)
  (apply try-at state #f #f failure process arguments))

;;; Sources

(define (source-of state context fits?)
  (let ((source (and context (hashq-ref (state-sources state) context))))
    (and source (fits? source) source)))

(define (staff-of state context)
  (source-of state context staff-source?))

(define (voice-of state context)
  (source-of state context voice-source?))

;; Returns the staff-source on which a voice is at a time, or #f.
(define (staff-at state voice now)
  (staff-of state (voice-staff-context voice now)))

(define (staff-of-place state place)
  (if (place-voice place)
      (staff-at state (place-source place) (place-now place))
      (place-source place)))

;;; Chords

;; Returns the chord or rest to which something at a place belongs, or #f.  It
;; is that of the event, or one that starts there in the voice or else on the
;; staff, or a rest of several measures that lasts there.
(define (chord-at state place)
  (define voice (place-voice place))
  (define now (place-now place))
  (define (chord-in table)
    (let ((here (collected table now)))
      (or (find (lambda (chord) (eq? (chord-kind chord) 'notes)) here)
          (and (pair? here) (first here)))))
  (and voice
       (or (place-chord place)
           (chord-in (voice-source-chords voice))
           (let ((staff (staff-of-place state place)))
             (and staff (chord-in (staff-source-chords staff))))
           (last-on-staff state place latest-chord
                          (lambda (chord)
                            (and (eq? (chord-kind chord) 'bar-rest)
                                 (< (now-time now) (chord-end chord))))))))

;; Returns the last chord or rest on the staff before a place.
(define (chord-before state place)
  (last-on-staff state place last-chord (const #t)))

;; Returns the latest chord of the voices on the staff of a place, or #f.  Find
;; gives the candidate of a voice for a time, and fits? says whether it counts.
(define (last-on-staff state place find fits?)
  (define staff (staff-of-place state place))
  (define voices (if staff (staff-voices (staff-source-staff staff)) '()))
  (fold (lambda (source best)
          (let ((chord (and (memq (voice-source-voice source) voices)
                            (find source (place-now place)))))
            (if (and chord (fits? chord)
                     (or (not best) (> (chord-time chord) (chord-time best))))
                chord
                best)))
        #f (state-voices state)))

;;; Places

(define (place-of state thing)
  (hashq-ref (state-places state) thing))

;; Finds the place of every object, once all events are read.  The event that
;; caused an object can be a copy, which LilyPond makes for each piece of a
;; note that it divides.  The note is then the last one of the voice with that
;; pitch.
(define (place-objects! state)
  (define (find-place object)
    (define voice (voice-of state (object-context object)))
    (define now (object-now object))
    (define event (object-event object))
    (or (and event (place-of state event))
        (if voice
            (let* ((chord (latest-chord voice now))
                   (pitch (and chord event (get event 'pitch))))
              (build-place voice now #:chord chord
                           #:note
                           (and pitch
                                (find (lambda (note)
                                        (equal? (note-pitch note) pitch))
                                      (reverse (chord-notes chord))))))
            (build-place (staff-of state (object-context object)) now))))
  (for-each (lambda (object)
              (hashq-set! (state-places state) object (find-place object)))
            (score-report-objects (state-report state))))

;; Returns the note of a notehead, or #f.
(define (note-of state object)
  (let ((place (and object (place-of state object))))
    (and place (place-note place))))

;; Returns the chord of a notehead, rest or column of notes, or #f.
(define (chord-of state object)
  (and object
       (or (and (eq? (object-name object) 'NoteColumn)
                (any (cut chord-of state <>)
                     (append (related object 'note-heads)
                             (related object 'rest))))
           (let ((place (place-of state object)))
             (and place (place-chord place))))))

(define (voice-of-chord state chord)
  (and chord (hashq-ref (state-chord-voices state) chord)))

;;; Items

;; Adds an item to a note, chord, voice or staff.
(define (add-item! owner item)
  (cond ((note? owner) (set-note-items! owner (cons item (note-items owner))))
        ((chord? owner)
         (set-chord-items! owner (cons item (chord-items owner))))
        ((voice? owner)
         (set-voice-items! owner (cons item (voice-items owner))))
        (else (set-staff-items! owner (cons item (staff-items owner))))))

;; Adds an item of the score, unless it has an equal one: several voices can
;; send the same event.
(define (add-score-item! state item)
  (define here (hash-ref (state-items-at state) (item-now item) '()))
  (if (not (any (cut same-item? <> item 'object) here))
      (begin
        (collect! (state-items-at state) (item-now item) item)
        (set-state-items! state (cons item (state-items state))))))

;; Adds both ends of something that goes from one owner to another.  Shared,
;; start-own and stop-own are alists with the properties of both ends, and of
;; one.  Start-now and stop-now are the times, or #f for those of the owners.
;; Link is the name of the property that joins the ends.
(define* (add-span! state kind start stop shared start-own stop-own
                    #:key (start-now #f) (stop-now #f) (link 'span))
  (define joined (acons link (new-span! state) shared))
  (define (add! owner now type own)
    (add-item! owner
               (make-item kind now
                          (clean (acons 'type type
                                        (merge-properties joined own))))))
  (add! start start-now 'start start-own)
  (add! stop stop-now 'stop stop-own))

;; Returns a chord or rest for an event, without notes.  Kind is notes, rest or
;; bar-rest, and ratio the product of the tuplets around it.
(define (new-chord kind event written ratio)
  (make-chord kind (event-now event) (event-length event) written ratio #f
              '() '()))

;;; =======================================================================
;;; Properties of objects
;;; =======================================================================

;; Returns a color as MusicXML writes it, or #f.  Color is a list of three or
;; four numbers up to 1, or a text such as #F00.
(define (color-text color)
  (define (text->parts digits)
    (let ((digits (if (< (string-length digits) 6)
                      (string-concatenate
                       (map (lambda (digit) (string digit digit))
                            (string->list digits)))
                      digits)))
      (map (lambda (index)
             (/ (string->number (substring digits index (+ index 2)) 16) 255))
           (iota (quotient (string-length digits) 2) 0 2))))
  (define (hexadecimal part)
    (string-upcase
     (string-pad (number->string (inexact->exact (round (* 255 part))) 16)
                 2 #\0)))
  (define parts
    (cond ((string? color) (text->parts (string-drop color 1)))
          ((and (pair? color) (list? color)) color)
          (else '())))
  (and (pair? parts)
       (string-concatenate
        `("#"
          ,@(if (and (> (length parts) 3) (< (fourth parts) 1))
                (list (hexadecimal (fourth parts)))
                '())
          ,@(map hexadecimal (take parts 3))))))

;; Returns the color that the score sets for an object, or #f.
(define (object-color object)
  (color-text (get object 'color)))

;; Returns above or below for an object, or #f when only the layout decides it,
;; or when the object is beside the notes.
(define (object-side object)
  (define parents (related object 'y-parent))
  (define settings
    (object-settings
     (if (and (pair? parents)
              (memq (object-name (first parents)) line-spanners))
         (first parents)
         object)))
  (define direction (assq-ref settings 'direction))
  (and (number? direction)
       (not (zero? direction))
       ;; A side-axis of 0 is horizontal.
       (not (eqv? 0 (assq-ref settings 'side-axis)))
       (if (positive? direction) 'above 'below)))

;; Whether an event, or #f, is of a class.
(define (event-from? event class)
  (and event (memq class (event-classes event))))
