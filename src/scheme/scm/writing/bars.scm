;;;; Makes the <barline> elements.

(define-module (scm writing bars)
  #:use-module (scm model)
  #:export (bar-element))

;; The style for each glyph of LilyPond, without dots, brackets and segno.
(define bar-styles
  '(("|" . "regular") ("||" . "light-light") ("|." . "light-heavy")
    (".|" . "heavy-light") (".." . "heavy-heavy") ("." . "heavy")
    ("!" . "dashed") (";" . "dotted") ("'" . "tick") ("," . "short")
    ("" . "none")))

;; Returns the style of a bar line, or #f when it needs none.  Glyph is what
;; stands here of the bar line.
(define (find-style bar glyph warn)
  (define line
    (string-delete (lambda (character) (string-index ":[]S" character)) glyph))
  (define style (assoc-ref bar-styles line))
  (cond
   ;; Only dots or a segno.
   ((and (string-null? line) (not (string-null? glyph))) #f)
   ((not style)
    (warn (string-append "the bar line \"" glyph
                         "\" is exported as an ordinary one"))
    "regular")
   ;; The ordinary bar line at the edge of a measure is not written.
   ((and (equal? line "|") (not (item-ref bar 'color))
         (not (eq? (item-ref bar 'location) 'middle)))
    #f)
   (else style)))

;; Returns the element for an end of an ending.
(define (ending-element ending left?)
  `(ending (@ (number ,(string-join (map number->string
                                         (item-ref ending 'numbers))
                                    ", "))
              (type ,(item-ref ending 'type))
              (color ,(item-ref ending 'color)))
           ,(and left? (item-ref ending 'text))))

;; Returns the element for a repeat sign.  Ending is the item for an ending
;; here, or #f.
(define (repeat-element bar glyph ending left?)
  (define times (item-ref bar 'times))
  `(repeat (@ (direction ,(if left? "forward" "backward"))
              (times ,(and (not left?) (not ending) times (> times 2) times))
              (winged ,(and (string-index glyph (string->char-set "[]"))
                            "straight")))))

;; Returns the <barline> for a bar line, or #f for an ordinary one.  Its
;; location is left, right or middle.
(define (bar-element bar warn)
  (define location (item-ref bar 'location))
  (define left? (eq? location 'left))
  (define ending
    (case location
      ((left) (item-ref bar 'ending-start))
      ((right) (item-ref bar 'ending-stop))
      (else #f)))
  (define glyph
    (let ((part (item-ref bar (case location
                                ((left) 'start)
                                ((right) 'end)
                                (else 'glyph)))))
      ;; What comes after a hyphen only tells one kind from another.
      (if part
          (substring part 0 (or (string-index part #\-) (string-length part)))
          "|")))
  (define style (find-style bar glyph warn))
  (define segno? (string-index glyph #\S))
  (define repeat? (string-index glyph #\:))
  (and (or style segno? repeat? ending)
       `(barline (@ (location ,location)
                    (segno ,(and segno? (item-ref bar 'segno))))
                 ,(and style
                       `(bar-style (@ (color ,(item-ref bar 'color))) ,style))
                 ,(and segno? '(segno))
                 ,(and ending (ending-element ending left?))
                 ,(and repeat? (repeat-element bar glyph ending left?)))))
