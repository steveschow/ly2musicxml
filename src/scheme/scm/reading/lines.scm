;;;; Reads the lines without a staff: lyrics, chord names, chord diagrams and
;;;; figured bass.

(define-module (scm reading lines)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm facts)
  #:use-module (scm reading frets)
  #:use-module (scm reading state)
  #:use-module (scm reading structure)
  #:use-module (scm reading text)
  #:export (keep-event! read-lines!))

;; The events that each kind of line keeps until all staves are known.
(define line-events
  '((lyrics lyric-event hyphen-event extender-event)
    (chords note-event rest-event percent-event double-percent-event
            repeat-slash-event)
    (frets note-event)
    (figures bass-figure-event)))

;; An event of a line.  Kind is its class in line-events.  Extra is the context
;; that lyrics follow, or the side of alterations in figured bass.
(define-object line-event kind now event extra)

(define (line-event-from? kind)
  (lambda (event) (eq? (line-event-kind event) kind)))

;; Returns the context that a line of lyrics follows, or #f: the one that
;; LilyPond has found, or the voice with the name that the score gives.
(define (followed-voice state context)
  (define voice (get context 'associatedVoiceContext))
  (define name (get-name context 'associatedVoice))
  (if (context? voice)
      voice
      (and name
           (find (lambda (other) (equal? (context-id other) name))
                 (map voice-source-context (reverse (state-voices state)))))))

;; Keeps an event for its line, if the line has events of its class.  The last
;; event is first.
(define (keep-event! state line event)
  (define context (line-source-context line))
  (define extra
    (case (line-source-kind line)
      ((lyrics) (followed-voice state context))
      ((figures) (get context 'figuredBassAlterationDirection))
      (else #f)))
  (for-each
   (lambda (kind)
     (if (event-from? event kind)
         (set-line-source-events!
          line (cons (make-line-event kind (event-now event) event extra)
                     (line-source-events line)))))
   (or (assq-ref line-events (line-source-kind line)) '())))

;; Returns the events of a line in a list for each time.
(define (by-time events)
  (runs events line-event-now))

;; Returns the first object of a name that one of some events has caused, or
;; #f.
(define (object-at state events name)
  (any (lambda (event)
         (find (lambda (object) (eq? (object-name object) name))
               (collectedq (state-caused state) (line-event-event event))))
       events))

;; Returns the time of the first of some events, without grace time.
(define (main-now events)
  (cons (now-time (line-event-now (first events))) 0))

(define (add-to-staff! line item)
  (add-item! (staff-source-staff (line-source-staff line)) item))

;;; =======================================================================
;;; Lyrics
;;; =======================================================================

;; A syllable.  Texts has several when they share a note.  Styles are those
;; that all of it has.  Before and after say whether there is a hyphen, and
;; extends whether an extender follows.
(define-object syllable
  now voice texts styles color before after extends extend-color)

;; Returns a pair of the texts and the styles of a syllable, given by its
;; LyricText.
(define (syllable-content state object)
  (define pieces (object-pieces (state-warn state) object))
  (define words
    (filter (lambda (piece) (memq (piece-kind piece) '(words dynamic)))
            pieces))
  (define text
    (string-trim-right (string-concatenate (map piece-value words))))
  (if (not (= (length words) (length pieces)))
      ((state-warn state) "a lyric can hold only words"))
  (cons (string-split (replace-characters text (cut char=? <> #\~) #\x203f)
                      #\x203f)
        (if (null? words)
            '()
            (apply lset-intersection eq? (map piece-styles words)))))

;; Returns a procedure that gives the last number of a stanza of a line of
;; lyrics up to a time that no syllable has yet, or #f.
(define (stanza-numbers state line)
  (define waiting
    (filter-map
     (lambda (object)
       (and (eq? (object-context object) (line-source-context line))
            (printed? object)
            (cons (now-time (object-now object))
                  (string-concatenate
                   (map (compose ->text piece-value)
                        (object-pieces (state-warn state) object))))))
     (collectedq (state-named state) 'StanzaNumber)))
  (lambda (time)
    (define-values (due others)
      (partition (lambda (stanza) (<= (car stanza) time)) waiting))
    (set! waiting others)
    (and (pair? due) (cdr (last due)))))

;; Returns the syllables of a line of lyrics that are not blank.
(define (read-syllables state line)
  (define take-stanza (stanza-numbers state line))
  ;; Hyphen? says that one stands before the next syllable.
  (define (read-syllable lyric object group hyphen?)
    (define (has? kind) (any (line-event-from? kind) group))
    (define now (line-event-now lyric))
    (define content (syllable-content state object))
    (define stanza (take-stanza (now-time now)))
    (define extender (object-at state group 'LyricExtender))
    (make-syllable now (line-event-extra lyric)
                   (if stanza
                       (cons (string-append stanza " " (caar content))
                             (cdar content))
                       (car content))
                   (cdr content) (object-color object) hyphen?
                   (has? 'hyphen-event) (has? 'extender-event)
                   (and extender (object-color extender))))
  (let loop ((groups (by-time (line-source-events line))) (hyphen? #f)
             (result '()))
    (if (null? groups)
        (reverse result)
        (let* ((group (car groups))
               (lyric (find (line-event-from? 'lyric-event) group))
               (object (and lyric (object-at state (list lyric) 'LyricText))))
          (cond
           ((not lyric) (loop (cdr groups) hyphen? result))
           ((and object (printed? object))
            (let ((syllable (read-syllable lyric object group hyphen?)))
              (loop (cdr groups) (syllable-after syllable)
                    (cons syllable result))))
           ;; A hyphen goes on through a blank syllable.
           (else
            (loop (cdr groups)
                  (or hyphen? (any (line-event-from? 'hyphen-event) group))
                  result)))))))

;; Returns the first of some chords and rests that has notes, or #f.
(define (chord-with-notes chords)
  (find (lambda (chord) (eq? (chord-kind chord) 'notes)) chords))

;; Returns the chord to which a syllable belongs, or #f: one in the voice that
;; the lyrics follow, or else on its staff.
(define (syllable-chord state line syllable)
  (define now (syllable-now syllable))
  (define context (syllable-voice syllable))
  (define voice (voice-of state context))
  (define staff
    (cond (voice (staff-at state voice now))
          ((not context) (line-source-staff line))
          ;; The context can be a staff, or something else in one.
          (else (any (cut staff-of state <>)
                     (cons context (contexts-around context))))))
  (or (and voice
           (chord-with-notes (collected (voice-source-chords voice) now)))
      (and staff
           (chord-with-notes (collected (staff-source-chords staff) now)))))

;; Returns a procedure that gives a line of lyrics from one time to another the
;; lowest number that no other line of its voice has at the same time.
(define (make-numberer)
  (define used (make-hash-table))
  (lambda (voice start end)
    (define others
      (filter-map (lambda (row)
                    (and (<= (second row) end) (<= start (third row))
                         (first row)))
                  (hashq-ref used voice '())))
    (define number
      (let next ((number 1))
        (if (memv number others) (next (1+ number)) number)))
    (collectq! used voice (list number start end))
    number))

;; Returns the last note under an extender: that before the next syllable or a
;; rest.  Chord is that of the syllable, and following the next syllable or #f.
(define (extender-end voice chord following)
  (define (stop? other)
    (or (not (eq? (chord-kind other) 'notes))
        (and following
             (>= (chord-time other) (now-time (syllable-now following))))))
  (define-values (stop passed) (chords-after voice chord stop?))
  (last (cons chord (remove grace-chord? passed))))

;; Adds the syllables of a line to their notes.  Take-number is what
;; make-numberer has returned for the score.
(define (read-lyrics! state line take-number)
  (define sung (read-syllables state line))
  (define chords (map (cut syllable-chord state line <>) sung))
  (define voices (map (cut voice-of-chord state <>) chords))
  (define side (and (eq? (line-source-side line) 'above) 'above))
  (define numbers
    (map (lambda (voice)
           (define times
             (filter-map (lambda (syllable other)
                           (and (eq? other voice)
                                (now-time (syllable-now syllable))))
                         sung voices))
           (cons voice
                 (take-number voice (apply min times) (apply max times))))
         (distinct (filter identity voices))))
  (define (add! syllable chord voice following)
    (define number (assq-ref numbers voice))
    (add-item! chord
               (build-item 'lyric #f 'number number 'side side
                           'color (syllable-color syllable)
                           'texts (syllable-texts syllable)
                           'styles (syllable-styles syllable)
                           'before (syllable-before syllable)
                           'after (syllable-after syllable)
                           'extends (syllable-extends syllable)
                           'extend-color (syllable-extend-color syllable)))
    (if (syllable-extends syllable)
        (add-item! (extender-end voice chord following)
                   (build-item 'lyric #f 'type 'stop 'number number 'side side
                               'color (syllable-extend-color syllable)))))
  (for-each (lambda (syllable chord voice following)
              (if chord
                  (add! syllable chord voice following)
                  ((state-warn state)
                   "a syllable without a note is not exported")))
            sung chords voices
            (if (null? sung) '() (append (cdr sung) '(#f)))))

;;; =======================================================================
;;; Chord names
;;; =======================================================================

;; Returns the notes of a chord above its root, as lists of a number and an
;; alteration in whole tones from the major scale.  9, 11 and 13 are the only
;; numbers above the octave.
(define (chord-steps root pitches)
  (define (pitch->step pitch)
    (define distance (- (pitch-height pitch) (pitch-height root)))
    (define step (floor-remainder distance 7))
    (define natural
      (pitch-semitones (make-pitch step 0 (floor-quotient distance 7))))
    (and (not (zero? step))
         (list (if (memv distance '(8 10 12)) (1+ distance) (1+ step))
               (/ (- (pitch-semitones pitch) (pitch-semitones root) natural)
                  2))))
  (delete-duplicates (filter-map pitch->step pitches)))

;; Returns an alist with the properties of the symbol for the notes of a chord,
;; given by its line-events.  LilyPond marks the notes that it has moved down
;; for an inversion, and an added bass.
(define (chord-properties events)
  (define notes (map line-event-event events))
  ;; The pitch of a note before an inversion.
  (define (pitch-of event)
    (define pitch (get event 'pitch))
    (make-pitch (pitch-step pitch) (pitch-alteration pitch)
                (- (pitch-octave pitch) (get-number event 'octavation))))
  (define (pitch<? a b)
    (or (< (pitch-height a) (pitch-height b))
        (and (= (pitch-height a) (pitch-height b))
             (< (pitch-alteration a) (pitch-alteration b)))))
  (define (tone pitch)
    (list (pitch-step pitch) (pitch-alteration pitch)))
  (define bass
    (find (lambda (event) (or (get event 'bass) (get event 'inversion)))
          notes))
  (define pitches
    (stable-sort (map pitch-of (remove (cut get <> 'bass) notes)) pitch<?))
  `((root . ,(tone (first pitches)))
    (steps . ,(chord-steps (first pitches) (cdr pitches)))
    (bass . ,(and bass (tone (pitch-of bass))))))

;; Returns the events of a line of chord names with those for which the sign of
;; a percent repeat stands.
(define (repeat-events events)
  (define (add event result)
    (if (memq (line-event-kind event) '(note-event rest-event))
        (cons event result)
        (let* ((repeat (line-event-event event))
               (length (event-length repeat))
               (shift (* length (1- (get-number repeat 'repeat-count 2))))
               (start (- (now-time (line-event-now event)) shift)))
          (define (copy other)
            (define now (line-event-now other))
            (and (<= start (now-time now)) (< (now-time now) (+ start length))
                 (set-fields other
                             ((line-event-now)
                              (cons (+ (now-time now) shift)
                                    (now-grace now))))))
          (append (filter-map copy result) result))))
  (reverse (fold add '() events)))

;; Adds a chord name of a line to its staff.  Events are those at one time.
(define (read-chord-name! state line events)
  (define object (object-at state events 'ChordName))
  (define notes (filter (line-event-from? 'note-event) events))
  ;; LilyPond prints one with this property only at the start of a line.
  (if (and object (printed? object)
           (not (eq? #t (get object 'begin-of-line-visible))))
      (add-to-staff! line
                     (make-item 'chord-symbol (main-now events)
                                (clean
                                 `((color . ,(object-color object))
                                   (side . ,(line-source-side line))
                                   ,@(if (pair? notes)
                                         (chord-properties notes)
                                         '((none . #t)))))))))

;; Calls the reader of the events of a line at one time.
(define (try-at-events state line failure process events)
  (try-at state (line-event-now (first events))
          (staff-source-context (line-source-staff line)) failure process
          state line events))

(define (read-chord-names! state line)
  (for-each (cut try-at-events state line "a chord name is not exported"
                 read-chord-name! <>)
            (by-time (repeat-events (line-source-events line)))))

;; Adds a chord diagram of a line to its staff.  Events are those at one time.
(define (read-fret-board! state line events)
  (define object (object-at state events 'FretBoard))
  (define frame (and object (printed? object) (object-frame object)))
  (cond
   (frame
    (add-to-staff! line
                   (make-item 'chord-diagram (main-now events)
                              (clean `((side . ,(line-source-side line))
                                       (frame . ,frame)
                                       ,@(chord-properties events))))))
   ((and object (printed? object))
    ((state-warn state) "an empty chord diagram is not exported"))))

(define (read-fret-boards! state line)
  (for-each (cut try-at-events state line "a chord diagram is not exported"
                 read-fret-board! <>)
            (by-time (line-source-events line))))

;;; =======================================================================
;;; Figured bass
;;; =======================================================================

;; Returns the figure for an event of figured bass.
(define (read-figure state event)
  (define values (line-event-event event))
  (define number (or (get values 'text) (get values 'figure)))
  (define object (object-at state (list event) 'BassFigure))
  (make-figure (cond ((text-value? number)
                      (plain-text (state-warn state) number))
                     (number (->text number))
                     (else #f))
               (get values 'alteration)
               (if (eqv? (line-event-extra event) 1) 'right 'left)
               (any (lambda (mark) (and (get values (car mark)) (cdr mark)))
                    '((augmented . plus) (diminished . slash)
                      (augmented-slash . back-slash)))
               (and object (object-color object))
               #f))

;; Returns whether LilyPond prints a line instead of a figure.
(define (replaced? state event)
  (define object (object-at state (list event) 'BassFigure))
  (and object (get (line-event-event event) 'figure)
       (eq? #t (get object 'transparent))))

;; Returns whether every figure at a time is in brackets.
(define (all-in-brackets? events)
  (let loop ((left (map line-event-event events)) (inside? #f))
    (or (null? left)
        (let ((inside? (or inside? (get (car left) 'bracket-start))))
          (and inside?
               (loop (cdr left) (not (get (car left) 'bracket-stop))))))))

;; Adds the figures of a line to its staff, and joins those that LilyPond
;; replaces by a line to the ones before.
(define (read-figures! state line)
  (define (join! figure event last-figures)
    (define before (find (cut same-figure? <> figure) last-figures))
    (if (and before (replaced? state event))
        (begin
          (set-figure-line! before (if (figure-line before) 'continue 'start))
          (set-figure-line! figure 'stop))))
  (define (filled? figure)
    (or (figure-number figure) (figure-alteration figure)
        (figure-mark figure)))
  (define (read-group! events last-figures)
    (define figures (map (cut read-figure state <>) events))
    (define brackets? (all-in-brackets? events))
    (for-each (cut join! <> <> last-figures) figures events)
    (if (and (not brackets?)
             (any (lambda (event)
                    (get (line-event-event event) 'bracket-start))
                  events))
        ((state-warn state)
         "brackets around some of the figures at a time are not exported"))
    (if (any filled? figures)
        (add-to-staff! line
                       (build-item 'figures (main-now events)
                                   'length
                                   (event-length
                                    (line-event-event (first events)))
                                   'figures figures
                                   'side (line-source-side line)
                                   'parentheses brackets?)))
    figures)
  (fold read-group! '() (by-time (line-source-events line))))

;;; =======================================================================
;;; All lines
;;; =======================================================================

;; Reads all lines that have a staff, and lyrics first.
(define (read-lines! state)
  (define take-number (make-numberer))
  (define readers
    `((chords . ,read-chord-names!) (frets . ,read-fret-boards!)
      (figures . ,read-figures!)))
  (define (read! line process . arguments)
    (if (line-source-staff line)
        (apply try-at state #f
               (staff-source-context (line-source-staff line))
               (format #f "a line of ~a is not exported"
                       (line-source-kind line))
               process state line arguments)))
  ;; The order in which LilyPond has created them gives the numbers.
  (for-each (lambda (line)
              (if (eq? (line-source-kind line) 'lyrics)
                  (read! line read-lyrics! take-number)))
            (state-lines state))
  (for-each (lambda (line)
              (define process (assq-ref readers (line-source-kind line)))
              (if process (read! line process)))
            (state-ordered state)))
