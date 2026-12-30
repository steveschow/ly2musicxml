;;;; Reads the objects for marks at a note: articulations, fingerings, breaths
;;;; and texts.

(define-module (scm reading mark-objects)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm facts)
  #:use-module (scm reading frets)
  #:use-module (scm reading helpers)
  #:use-module (scm reading state)
  #:use-module (scm reading text)
  #:export (read-script text-reader read-fingering read-string-number
            read-stem-tremolo read-bend-after add-breath! add-caesura-script!
            read-text read-dynamic))

;;; =======================================================================
;;; Marks
;;; =======================================================================

(define signs
  '((segno . "segno") (coda . "coda") (varcoda . "codaSquare")))

;; Returns the name of the articulation of an object, or #f.
(define (script-name object)
  (style-name (event-value object 'articulation-type)))

;; Reads an articulation or another sign at a note.
(define (read-script state script)
  (define place (place-of state script))
  (define name (script-name script))
  (define side (object-side script))
  (define sign (assq-ref signs name))
  (cond
   ((not name)
    ;; The sign of a drum belongs to it, and not to the chord.
    (if (and (place-drum-sign place) (place-note place))
        (add-item! (place-note place)
                   (build-item 'mark #f 'name (place-drum-sign place)
                               'side side 'color (object-color script))))
    '())
   (sign
    (add-item! (voice-source-voice (place-source place))
               (build-item 'words (place-now place)
                           'text (list (make-piece 'symbol sign '()))
                           'side side 'color (object-color script)))
    '())
   (else (list (build-item 'mark #f 'name name 'side side)))))

;; Returns whether a string is anywhere in a text or list.
(define (has-text? content text)
  (cond ((markup? content) (has-text? (markup-arguments content) text))
        ((list? content) (any (cut has-text? <> text) content))
        (else (equal? content text))))

;; Makes a reader for a short text at a note.  Kind is that of the item.
(define (text-reader kind)
  (lambda (state object)
    (list (build-item kind #f 'text (raw-text state (get object 'text))
                      'side (object-side object)))))

(define read-finger (text-reader 'fingering))

;; Reads a fingering, as which LilyPond also treats a thumb sign.
(define (read-fingering state fingering)
  (if (has-text? (event-value fingering 'text) "scripts.thumb")
      (list (build-item 'mark #f 'name 'thumb 'side (object-side fingering)))
      (read-finger state fingering)))

(define (read-string-number state object)
  (list (build-item 'string #f 'text (event-value object 'string-number)
                    'side (object-side object))))

;; Reads the strokes of a tremolo on one note.
(define (read-stem-tremolo state tremolo)
  (define strokes (get-number tremolo 'flag-count))
  (if (positive? strokes)
      (list (build-item 'tremolo #f 'strokes strokes))
      '()))

;; Reads a fall or doit.
(define (read-bend-after state bend)
  (define change (or (event-value bend 'delta-step) 0))
  (list (build-item 'bend-after #f
                    'direction (if (negative? change) 'down 'up))))

;; Returns the note to which a breath or caesura belongs: the one that ends
;; there in its voice, or else the last one before it on the staff.
(define (chord-ending-at state place)
  (define voice (place-voice place))
  (define before (and voice (last-chord voice (place-now place))))
  (if (and before
           (or (grace-chord? before)
               (= (chord-end before) (now-time (place-now place)))))
      before
      (chord-before state place)))

;; Gives the note before a breath or caesura that sign.
(define (add-breath! state sign)
  (define place (place-of state sign))
  (define chord (chord-ending-at state place))
  (define mark-type (place-mark-type place))
  (if chord
      (add-item! chord
                 (build-item (if (event-from? (object-event sign)
                                              'caesura-event)
                                 'caesura 'breath)
                             #f
                             'type (style-name (if (pair? mark-type)
                                                   (lookup mark-type 'breath)
                                                   mark-type))
                             'side (object-side sign)
                             'color (object-color sign)))
      ((state-warn state)
       (string-append "a breath or caesura before the first note of a staff "
                      "is not exported"))))

;; Gives the note before a caesura the marks on it.  Those that LilyPond makes
;; itself all have the caesura as their event; the first of them adds them all.
(define (add-caesura-script! state script)
  (define place (place-of state script))
  (define chord (chord-ending-at state place))
  (define name (script-name script))
  (define (first-of-event? script)
    (eq? script
         (find (lambda (object) (eq? (object-name object) 'CaesuraScript))
               (collectedq (state-caused state) (object-event script)))))
  (define names
    (cond (name (list name))
          ((first-of-event? script)
           (map style-name (lookup (place-mark-type place) 'scripts '())))
          (else '())))
  (if chord
      (for-each (lambda (name)
                  (add-item! chord
                             (build-item 'mark #f 'name name
                                         'side (object-side script)
                                         'color (object-color script))))
                names)))

;;; =======================================================================
;;; Texts
;;; =======================================================================

;; Reads a text.  A chord diagram in it is an item of the staff.
(define (read-text state object)
  (define pieces (object-pieces (state-warn state) object #:diagrams #t))
  (define place (place-of state object))
  (define (diagram? piece) (eq? (piece-kind piece) 'diagram))
  (define (add-diagram! piece)
    (define frame
      (markup-frame (car (piece-value piece)) (cdr (piece-value piece))))
    (if frame
        (add-item! (staff-source-staff (staff-of-place state place))
                   (build-item 'chord-diagram (place-now place)
                               'frame frame 'side (object-side object)))
        ((state-warn state) "an empty chord diagram is not exported")))
  (for-each add-diagram! (filter diagram? pieces))
  (text-items 'words (remove diagram? pieces) 'side (object-side object)))

(define (read-dynamic state dynamic)
  (text-items 'dynamic
              (object-pieces (state-warn state) dynamic #:styles '(dynamic))
              'side (object-side dynamic)))
