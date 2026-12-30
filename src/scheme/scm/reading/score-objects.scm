;;;; Reads the objects of a whole staff or score: bar lines, marks, and the
;;;; signs at the start of the system.

(define-module (scm reading score-objects)
  #:use-module (srfi srfi-1)
  #:use-module (scm model)
  #:use-module (scm facts)
  #:use-module (scm reading helpers)
  #:use-module (scm reading state)
  #:use-module (scm reading text)
  #:export (read-bar-line read-ending-text mark-reader read-words
            read-tempo-mark read-jump add-sign! add-connection!))

;;; =======================================================================
;;; Bar lines and marks
;;; =======================================================================

;; Reads a bar line.  LilyPond has for each kind what stands at the end of a
;; line and what at the start of the next one.
(define (read-bar-line state bar)
  (define name (get bar 'glyph-name))
  (define glyph (if (and (string? name) (printed? bar)) name ""))
  (define parts
    (lookup (assq-ref (score-report-head (state-report state)) 'bar-lines)
            (get bar 'glyph "")))
  (define divided?
    (and (printed? bar) (pair? parts) (not (list? parts))))
  (list (build-item 'bar-line #f 'glyph glyph
                    'start (and divided? (cdr parts))
                    'end (if divided? (car parts) glyph)
                    'own-bars (state-own-bars state))))

;; Reads the text at the start of an ending.
(define (read-ending-text state bracket)
  (define text (get bracket 'text))
  (list (build-item 'ending-text #f
                    'text (if (text-value? text)
                              (plain-text (state-warn state) text)
                              ""))))

;; Makes a reader for a mark of the score.  Kind is that of the item.
(define (mark-reader kind)
  (lambda (state mark)
    (text-items kind (object-pieces (state-warn state) mark)
                'side (object-side mark))))

(define read-words (mark-reader 'words))

;; Returns the first speed in a text, in quarter notes, or #f.  For a range it
;; is the middle.
(define (text-speed pieces)
  (define piece
    (find (lambda (piece) (eq? (piece-kind piece) 'metronome)) pieces))
  (define speed (and piece (piece-value piece)))
  (and speed
       (let ((low (metronome-low speed))
             (high (metronome-high speed)))
         (* 4 (written-length (metronome-written speed))
            (inexact->exact (if high (/ (+ low high) 2) low))))))

;; Reads the text of a \tempo.  A speed in it counts when LilyPond does not
;; know one.
(define (read-tempo-mark state mark)
  (define pieces (object-pieces (state-warn state) mark))
  (text-items 'tempo pieces 'side (object-side mark)
              'speed (text-speed pieces)))

;; Reads a jump.  LilyPond itself makes the words for some.
(define (read-jump state mark)
  (text-items 'words (object-pieces (state-warn state) mark)
              'side (object-side mark)
              'made-by-lilypond
              (->bool (event-from? (object-event mark) 'dal-segno-event))))

;;; =======================================================================
;;; Signs at the start of the system
;;; =======================================================================

(define system-signs
  '((SystemStartBar . line) (SystemStartBrace . brace)
    (SystemStartBracket . bracket) (SystemStartSquare . square)))

;; Keeps the sign before a group of staves: a list of the context, the sign and
;; the staves.
(define (add-sign! state object)
  (define sign (assq-ref system-signs (object-name object)))
  (define context (object-context object))
  (define sources
    (filter-map (lambda (element)
                  (let ((place (place-of state element)))
                    (and place (staff-source? (place-source place))
                         (place-source place))))
                (related object 'elements)))
  ;; Every score has a line before all its staves.
  (if (not (and (eq? sign 'line) (eq? (context-type context) 'Score)))
      (set-state-signs! state
                        (cons (list context (if (printed? object) sign 'none)
                                    sources)
                              (state-signs state)))))

;; Keeps the context through whose staves the bar lines go.
(define (add-connection! state object)
  (set-state-connected! state
                        (cons (object-context object)
                              (state-connected state))))
