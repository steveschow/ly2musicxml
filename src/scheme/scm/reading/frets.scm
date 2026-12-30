;;;; Reads chord diagrams.

(define-module (scm reading frets)
  #:use-module (srfi srfi-1)
  #:use-module (scm model)
  #:use-module (scm facts)
  #:export (object-frame markup-frame))

;; A barre goes from the string high to the string low.
(define-object barre high low fret)

;; Returns the frame for a chord diagram, or #f when no string sounds.
;; Placements are lists as in \fret-diagram-verbose, such as
;; (place-fret string fret finger).  Details is an alist of LilyPond.
(define (make-diagram placements details)
  (define frets (lookup details 'fret-count 4))
  (define (rows kind)
    (filter-map (lambda (row) (and (eq? (first row) kind) (cdr row)))
                placements))
  (define muted (map first (rows 'mute)))
  (define barres
    (map (lambda (row)
           (make-barre (max (first row) (second row))
                       (min (first row) (second row)) (third row)))
         (rows 'barre)))
  ;; Lists of a string, a fret, and a finger or #f.
  (define placed
    (filter-map
     (lambda (row)
       (case (first row)
         ((open) (list (second row) 0 #f))
         ((place-fret)
          (list (second row) (third row)
                (find (lambda (value) (and (number? value) (exact? value)))
                      (cdddr row))))
         (else #f)))
     ;; Of several for a string the last one counts.
     (reverse placements)))
  ;; Strings under a barre that have nothing else.
  (define under-barres
    (append-map
     (lambda (barre)
       (filter-map
        (lambda (string)
          (and (not (assv string placed)) (not (memv string muted))
               (list string (barre-fret barre) #f)))
        (iota (1+ (- (barre-high barre) (barre-low barre)))
              (barre-low barre))))
     barres))
  (define (barre-end string fret)
    (any (lambda (barre)
           (and (eqv? fret (barre-fret barre))
                (cond ((= string (barre-high barre)) 'start)
                      ((= string (barre-low barre)) 'stop)
                      (else #f))))
         barres))
  (define dots
    (map (lambda (row)
           (make-dot (first row) (second row) (third row)
                     (barre-end (first row) (second row))))
         (stable-sort (delete-duplicates (append placed under-barres)
                                         (lambda (a b) (= (car a) (car b))))
                      (lambda (a b) (> (car a) (car b))))))
  (define pressed (remove zero? (map dot-fret dots)))
  (define highest (apply max 0 pressed))
  ;; A diagram that does not start at the first fret.
  (define lowest (and (> highest frets) (apply min pressed)))
  (and (pair? dots)
       (make-frame (lookup details 'string-count 6)
                   (if lowest (max frets (1+ (- highest lowest))) frets)
                   lowest dots (pair? muted))))

;; Returns the frame of a FretBoard, or #f when it is empty.
(define (object-frame object)
  (make-diagram (get object 'dot-placement-list '())
                (get object 'fret-diagram-details '())))

;; Returns the frame of a diagram in a text, or #f when it is empty.  LilyPond
;; has read its placements when they were written in another way than in
;; \fret-diagram-verbose.  Details are those from the commands around it.
(define (markup-frame markup details)
  (make-diagram (or (markup-placements markup)
                    (last (markup-arguments markup)))
                (append (markup-details markup) details)))
