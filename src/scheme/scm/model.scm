;;;; The model of a score, which the reading stage makes for the others.
;;;;
;;;; All times are in whole notes from the start of the score, as exact
;;;; numbers.  What is not set is #f.

(define-module (scm model)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-9)
  #:use-module (srfi srfi-9 gnu)
  #:re-export (set-fields)
  #:export (define-object now<? now=? now-time now-grace before-grace
            pitch-height pitch-semitones written-length written-flags clean
            names->alist merge-properties item-ref item-with item-time
            build-item items-of items-without find-item same-item? chord-time
            grace-chord? chord-end measure-length clef->written same-figure?))

;; (define-object chord kind now ...) defines the record type <chord> and
;; exports make-chord, chord?, chord-kind, set-chord-kind! and so on.
(define-syntax define-object
  (lambda (form)
    (syntax-case form ()
      ((_ name field ...)
       (let ((fields (map syntax->datum #'(field ...)))
             (object (syntax->datum #'name)))
         (define (identifier . parts)
           (datum->syntax #'name (apply symbol-append parts)))
         (with-syntax
             ((type (identifier '< object '>))
              (make (identifier 'make- object))
              (is? (identifier object '?))
              ((ref ...) (map (lambda (field) (identifier object '- field))
                              fields))
              ((set ...) (map (lambda (field)
                                (identifier 'set- object '- field '!))
                              fields)))
           #'(begin
               (define-record-type type
                 (make field ...)
                 is?
                 (field ref set) ...)
               (export make is? ref ... set ...))))))))

;;; =======================================================================
;;; Values
;;; =======================================================================

;; A place in time is a pair of a time and a grace time.  That is negative for
;; grace notes, which stand before the time, and 0 for everything else.
(define now-time car)
(define now-grace cdr)

(define (now<? a b)
  (or (< (car a) (car b))
      (and (= (car a) (car b)) (< (cdr a) (cdr b)))))

(define (now=? a b)
  (and (= (car a) (car b)) (= (cdr a) (cdr b))))

;; The grace time of what stands before all grace notes at its time.
(define before-grace -1000)

;; Step is 0 to 6 from C, the alteration is in whole tones, and octave 4 starts
;; at the middle C.
(define-object pitch step alteration octave)

;; The number of steps from the C of octave 0, without alteration.
(define (pitch-height pitch)
  (+ (pitch-step pitch) (* 7 (pitch-octave pitch))))

;; The number of semitones from the C of octave 0.
(define (pitch-semitones pitch)
  (+ (list-ref '(0 2 4 5 7 9 11) (pitch-step pitch))
     (* 2 (pitch-alteration pitch))
     (* 12 (pitch-octave pitch))))

;; A written value: the base-2 logarithm of its fraction, such as 2 for a
;; quarter note, and the number of dots.
(define-object written log dots)

(define (written-length written)
  (* (expt 2 (- (written-log written)))
     (- 2 (expt 1/2 (written-dots written)))))

;; How many flags or beams a value has.
(define (written-flags written)
  (max 0 (- (written-log written) 2)))

;; So many notes in the time of so many.
(define-object ratio actual normal)

;; The place of a note that LilyPond need not print at its pitch: the steps
;; above the middle of the staff, and from the lowest line to that middle.
(define-object staff-place position middle)

;; What plays a note.  Drum says that name is a drum of LilyPond, and otherwise
;; it is a midiInstrument.  The export name and the sound are those that the
;; score sets for the export.  Program and key are numbers of MIDI, from 0.
(define-object instrument name drum export-name sound program key)

;;; =======================================================================
;;; Items
;;; =======================================================================

;; Anything that is not a note, a rest or a setting.  Kind says what it is, and
;; the properties, an alist, depend on the kind.  Now is #f for an item that
;; has the time of the note or chord to which it belongs.  A line is two items
;; with the same span, and with the property type: start and stop.  An ending
;; can also discontinue, and a pedal can change.
(define-object item kind now properties)

;; Returns an alist without the entries that are #f, which say nothing.
(define (clean properties)
  (filter cdr properties))

;; Turns names and values, one after the other, into an alist.
(define (names->alist arguments)
  (if (null? arguments)
      '()
      (acons (car arguments) (cadr arguments)
             (names->alist (cddr arguments)))))

(define (build-item kind now . properties)
  (make-item kind now (clean (names->alist properties))))

;; Returns the entries of two alists.  Those of the second count.
(define (merge-properties properties others)
  (append (remove (lambda (property) (assq (car property) others))
                  properties)
          others))

(define (item-ref item name)
  (assq-ref (item-properties item) name))

(define (item-time item)
  (now-time (item-now item)))

;; Returns a copy with other values, given as names and values.  A value of #f
;; takes a property away.
(define (item-with item . changes)
  (make-item (item-kind item) (item-now item)
             (clean (merge-properties (item-properties item)
                                      (names->alist changes)))))

(define (items-of items . kinds)
  (filter (lambda (item) (memq (item-kind item) kinds)) items))

(define (items-without items . kinds)
  (remove (lambda (item) (memq (item-kind item) kinds)) items))

;; Returns the last item of a kind, or #f.
(define (find-item items kind)
  (fold (lambda (item found) (if (eq? (item-kind item) kind) item found))
        #f items))

;; Whether two items say the same.  Ignored has the names of properties that do
;; not count.
(define (same-item? a b . ignored)
  (define (content item)
    (remove (lambda (property) (memq (car property) ignored))
            (item-properties item)))
  (and (eq? (item-kind a) (item-kind b))
       (equal? (item-now a) (item-now b))
       (let ((first-content (content a)) (second-content (content b)))
         (and (= (length first-content) (length second-content))
              (every (lambda (property)
                       (let ((other (assq (car property) second-content)))
                         (and other (equal? (cdr other) (cdr property)))))
                     first-content)))))

;;; =======================================================================
;;; The score
;;; =======================================================================

;; The staff height is in millimeters, and titles is an alist from the fields
;; of \header to their texts.
(define-object score parts groups measures items titles staff-height page-size)

;; A size and margins in millimeters.
(define-object page-size width height left right top bottom)

;; First and last are the numbers of parts, from 0; the sign is bracket, brace,
;; line, square or none.
(define-object group first last sign name short-name bar-lines)

;; The instrument has the values that the score sets for the whole part.
(define-object part name short-name staves instrument ensemble)

;; The settings are in the order of time.
(define-object staff settings voices items)

;; Stems is up or down when the score sets the stems of all notes so, or #f.
(define-object voice chords items stems)

;; Notes that start and end together, or a rest.  Kind is notes, rest or
;; bar-rest.  Duration is the sounding length.  Staff is the number of another
;; staff on which it is printed, or #f.
(define-object chord kind now duration written ratio staff notes items)

(define (chord-time chord)
  (now-time (chord-now chord)))

(define (grace-chord? chord)
  (not (zero? (now-grace (chord-now chord)))))

;; Grace notes take no time.
(define (chord-end chord)
  (if (grace-chord? chord)
      (chord-time chord)
      (+ (chord-time chord) (chord-duration chord))))

;; Pitch is #f for a drum; place is #f for a note that is printed at its pitch.
(define-object note pitch place instrument items)

;; A clef, key, meter, transposition or form (the lines of a staff).  Value has
;; the type for its kind, from those below.  Hidden says that LilyPond does not
;; print it.
(define-object setting kind now value hidden color)

;; The position is the number of steps of the line above the middle of the
;; staff; octaves are those by which the clef moves the notes; lines is their
;; number in the staff; cue says that it is the clef of a cue.
(define-object clef sign position octaves lines cue)

;; What of a clef is exported: its line counts from 1, the lowest, and is #f
;; for a sign that needs none.
(define-object written-clef sign line octaves cue)

(define (clef->written clef)
  (make-written-clef
   (clef-sign clef)
   (and (not (memq (clef-sign clef) '(percussion TAB)))
        (floor-quotient (+ (clef-position clef) (clef-lines clef) 1) 2))
   (clef-octaves clef) (clef-cue clef)))

;; The tonic is a list of a step and an alteration.
(define-object key tonic alterations)

;; A step that a key alters, in one octave or, when that is #f, in all.
(define-object key-step octave step alteration)

;; Fractions are lists of a list of beats and a unit; style is that of
;; LilyPond.
(define-object meter fractions style)

;; How much higher the music sounds than it is written.
(define-object transposition steps semitones)

;; The number of lines of a staff, and the pitches of the strings of a
;; tablature, first the highest line.
(define-object form lines tuning)

;; Pickup says that the number does not count.
(define-object measure start end number pickup)

(define (measure-length measure)
  (- (measure-end measure) (measure-start measure)))

;;; =======================================================================
;;; Things inside items
;;; =======================================================================

;; One figure of a figured bass.  Side is that of the alteration.  Mark is
;; plus, slash or back-slash; line is start, continue or stop for an extender.
(define-object figure number alteration side mark color line)

(define (same-figure? a b)
  (and (equal? (figure-number a) (figure-number b))
       (equal? (figure-alteration a) (figure-alteration b))))

;; A dot of a chord diagram.  Finger and barre (start or stop) can be #f.
(define-object dot string fret finger barre)

;; A chord diagram.  First is the lowest fret that is shown, or #f when it is
;; the first one.  Strings count from the highest.
(define-object frame strings frets first dots muted)

;; A part of a text: its kind (see reading/text), a value that depends on the
;; kind, and a list of styles, in the order of the alphabet.
(define-object piece kind value styles)

;; A speed: a written value, the number of beats or the two ends of a range,
;; and whether it is in parentheses.
(define-object metronome written low high parentheses)

;; The start or the stop of a tuplet in a text.
(define-object sign-tuplet type actual normal)

;; A note or rest in a text.  Levels are those of its beam; ties are start and
;; stop.  A plain one can stand in a note equation.
(define-object sign written rest levels ties tuplet plain)
