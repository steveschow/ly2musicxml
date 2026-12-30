;;;; Finds what each beam does at each note under it.

(define-module (scm beams)
  #:use-module (srfi srfi-1)
  #:export (beam-levels))

;; Returns for each note the levels of the beam: begin, continue, end or a
;; hook, which has no counterpart at the next note.  Sides has a list for each
;; note: the numbers of beams to its left and to its right.
(define (beam-levels sides)
  (define (note-levels before own after)
    (map (lambda (level)
           (let ((joins-left? (< level (min (first own) before)))
                 (joins-right? (< level (min (second own) (or after 0)))))
             (cond ((and joins-left? joins-right?) "continue")
                   (joins-left? "end")
                   (joins-right? "begin")
                   ((and after (< level (second own))) "forward hook")
                   (else "backward hook"))))
         (iota (max (first own) (second own)))))
  (if (null? sides)
      '()
      (map note-levels
           (cons 0 (map second (drop-right sides 1)))
           sides
           ;; #f for the last note, which has none after it.
           (append (map first (cdr sides)) '(#f)))))
