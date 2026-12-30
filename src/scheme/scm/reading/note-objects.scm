;;;; Reads the objects of notes and rests: noteheads, accidentals, stems and
;;;; beams.

(define-module (scm reading note-objects)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm beams)
  #:use-module (scm facts)
  #:use-module (scm reading helpers)
  #:use-module (scm reading state)
  #:export (read-notehead read-tab-notehead read-rest read-bar-rest
            read-accidental read-accidental-mark add-parentheses! add-flag!
            add-stem! add-missing-stems! add-beam!))

;;; =======================================================================
;;; Notes and rests
;;; =======================================================================

;; Reads a notehead: its style, and its place on the staff.
(define (read-notehead state head)
  (define style (get head 'style))
  (define note (note-of state head))
  (define place (and note (note-place note)))
  (if place
      (set-note-place! note
                       (make-staff-place
                        (inexact->exact
                         (round (get-number head 'staff-position)))
                        (staff-place-middle place))))
  ;; A procedure draws the head of some instruments, which is a cross.
  (list (build-item 'notehead #f
                    'style (if (procedure? style) 'cross
                               (style-name style)))))

;; Reads a number in a tablature: its text is the fret, and its line the
;; string.  A cross or something else is no fret.
(define (read-tab-notehead state head)
  (define place (place-of state head))
  (define time (now-time (place-now place)))
  (define staff (staff-at state (place-source place) (place-now place)))
  (define form
    (find (lambda (setting)
            (and (eq? (setting-kind setting) 'form)
                 (<= (now-time (setting-now setting)) time)))
          (staff-settings (staff-source-staff staff))))
  (define text (raw-text state (get head 'text)))
  (define string
    (floor-quotient
     (inexact->exact (truncate (- (1+ (form-lines (setting-value form)))
                                  (get-number head 'staff-position))))
     2))
  (append
   (read-notehead state head)
   (list (build-item 'tab-string #f 'text string))
   (if (eq? #t (get head 'parenthesized))
       (list (build-item 'parentheses #f))
       '())
   (if (and (not (string-null? text)) (string-every char-set:digit text))
       (list (build-item 'fret #f 'text (string->number text)))
       '())))

(define (read-rest state rest)
  (list (build-item 'rest #f)))

;; Reads a rest of whole measures.  LilyPond prints several as one when it
;; compresses them.
(define (read-bar-rest state rest)
  (define place (place-of state rest))
  (define chord (place-chord place))
  (define time (now-time (place-now place)))
  (define start (hash-ref (state-bars state) time))
  (define after (and chord (hash-ref (state-bars state) (chord-end chord))))
  (define measures (if (and start after) (- after start) 1))
  (if (and (> (get-number rest 'measure-count 1) 1) (> measures 1)
           (printed? rest))
      (add-item! (staff-source-staff
                  (staff-at state (place-source place) (place-now place)))
                 (build-item 'multiple-rest (cons time 0)
                             'measures measures)))
  (read-rest state rest))

;; Reads an accidental, unless it belongs to a tie at a line break.
(define (read-accidental state accidental)
  (if (pair? (related accidental 'tie))
      '()
      (list (build-item 'accidental #f
                        'alteration (get accidental 'alteration)
                        'parentheses
                        (eq? #t (get accidental 'parenthesized))))))

;; Reads an accidental above or below the note.
(define (read-accidental-mark state accidental)
  (list (build-item 'accidental-mark #f
                    'alteration (get accidental 'alteration)
                    'side (object-side accidental))))

;; Gives the notes in parentheses these.
(define (add-parentheses! state parentheses)
  (for-each
   (lambda (element)
     (case (object-name element)
       ((NoteHead TabNoteHead)
        (let ((note (note-of state element)))
          (if note (add-item! note (build-item 'parentheses #f)))))
       ((Accidental AccidentalCautionary) #f)
       (else
        ((state-warn state)
         (format #f "parentheses around a ~a are not exported"
                 (object-name element))))))
   (related parentheses 'elements)))

;; Gives a grace note the slash through its flag.
(define (add-flag! state flag)
  (define chord (chord-of state (end-of flag 'x-parent)))
  (if (and chord (eq? (style-name (get flag 'stroke-style)) 'grace))
      (add-item! chord (build-item 'slash #f))))

;;; =======================================================================
;;; Stems and beams
;;; =======================================================================

;; Gives all chords on a stem its direction.  Written says that the score has
;; set it.  LilyPond itself sets that of all grace notes, up.
(define (add-stem! state stem)
  (define heads (related stem 'note-heads))
  (define chords (chords-of state heads))
  (define direction (assq-ref (object-settings stem) 'direction))
  (define chosen (get stem 'chosen-direction))
  (define (add! name written color)
    (for-each (lambda (chord)
                (add-item! chord (build-item 'stem #f 'direction name
                                             'written written 'color color)))
              chords))
  (if (pair? chords)
      (begin
        ;; A beam finds its chords by the places of its stems.
        (hashq-set! (state-places state) stem
                    (place-of state (first heads)))
        (cond
         ((not (printed? stem)) (add! 'none #t #f))
         ((and (number? direction) (not (zero? direction))
               (not (and (grace-chord? (first chords))
                         (positive? direction))))
          (add! (if (positive? direction) 'up 'down) #t (object-color stem)))
         (chosen
          (add! (if (negative? chosen) 'down 'up) #f (object-color stem)))))))

;; Marks the notes for which LilyPond makes no stem at all.
(define (add-missing-stems! state)
  (define (named name)
    (collectedq (state-named state) name))
  (define with-stem (make-hash-table))
  (for-each (lambda (chord) (hashq-set! with-stem chord #t))
            (chords-of state (append-map (cut related <> 'note-heads)
                                         (named 'Stem))))
  (for-each (lambda (chord)
              (if (not (hashq-ref with-stem chord))
                  (add-item! chord (build-item 'stem #f 'direction 'none
                                               'written #t))))
            (chords-of state (append (named 'NoteHead) (named 'TabNoteHead)
                                     (named 'ClusterSpannerBeacon)))))

;; Gives each chord under a beam the levels of the beam there.
(define (add-beam! state beam)
  (define stems
    (filter (lambda (stem)
              (and (pair? (related stem 'note-heads)) (chord-of state stem)))
            (related beam 'stems)))
  (define event (object-event beam))
  (define growth (get-number beam 'grow-direction))
  (define fan
    (cond ((positive? growth) 'accel)
          ((negative? growth) 'rit)
          (else #f)))
  ;; LilyPond has a pair of the lists of levels to the left and to the right.
  (define (sides stem)
    (define beaming (get stem 'beaming '(() . ())))
    (define (size levels) (if (list? levels) (length levels) 0))
    (list (size (car beaming)) (size (cdr beaming))))
  (define (add! group)
    (for-each
     (lambda (stem levels)
       (add-item! (chord-of state stem)
                  (build-item 'beam #f 'levels levels 'group group
                              'size (length stems)
                              'written
                              (and event (eq? (first (event-classes event))
                                              'beam-event))
                              'color (object-color beam)
                              'fan (and (eq? stem (first stems)) fan))))
     stems (beam-levels (map sides stems))))
  ;; The beams of a tremolo are its strokes.
  (if (and (>= (length stems) 2)
           (not (event-from? event 'tremolo-span-event)))
      (add! (new-span! state))))
