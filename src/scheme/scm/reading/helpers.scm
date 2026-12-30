;;;; Help for the procedures that read objects.

(define-module (scm reading helpers)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm facts)
  #:use-module (scm reading state)
  #:use-module (scm reading text)
  #:export (line-type curve-type event-value end-of chords-of raw-text
            text-items))

;; Both ends of a line in a voice, as a reader returns them: the kind of the
;; items, and alists with the properties of its start and its stop.
(define-object line kind start stop)

;; Returns dashed, dotted or wavy for how a line is drawn, or #f.
(define (line-type object)
  (or (assq-ref '((dashed-line . dashed) (dotted-line . dotted)
                  (zigzag . wavy) (trill . wavy))
                (get object 'style))
      (curve-type object)))

;; Returns dashed or dotted for a slur or tie, or #f.  It depends on how much
;; of each dash LilyPond draws.
(define (curve-type object)
  (define dashes (get object 'dash-definition '()))
  (and (pair? dashes)
       (let ((part (third (first dashes))))
         (cond ((>= part 1) #f)
               ((< part 0.2) 'dotted)
               (else 'dashed)))))

;; Returns a property of the event of an object, or #f.
(define (event-value object name)
  (let ((event (object-event object)))
    (and event (get event name))))

;; Returns the object at an end of a line, left or right, or #f.
(define (end-of object name)
  (let ((ends (related object name)))
    (and (pair? ends) (first ends))))

;; Returns the chords of some noteheads, each once.
(define (chords-of state heads)
  (distinct (filter-map (cut chord-of state <>) heads)))

;; Returns the words of a text, or of a number.
(define (raw-text state text)
  (cond ((text-value? text) (plain-text (state-warn state) text))
        (text (->text text))
        (else "")))

;; Returns a list of one item with a text, or an empty one without pieces.
(define (text-items kind pieces . properties)
  (if (null? pieces)
      '()
      (list (apply build-item kind #f 'text pieces properties))))
