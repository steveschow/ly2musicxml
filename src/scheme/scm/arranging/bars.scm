;;;; Puts bar lines, endings of repeats and breaks at the edges of measures.

(define-module (scm arranging bars)
  #:use-module (srfi srfi-1)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm arranging pieces)
  #:use-module (scm arranging places)
  #:export (written-measures bar-lines shared-bars bars-with-endings
            place-bars! place-breaks!))

;;; =======================================================================
;;; Measures as they are written
;;; =======================================================================

;; Whether MusicXML has an item only at the edge of a measure.
(define (edge? item)
  (or (memq (item-kind item) '(ending line-break page-break))
      (and (eq? (item-kind item) 'bar-line)
           (string-index (item-ref item 'glyph) #\:))))

;; Returns the vector of the measures as they are written.  One with a repeat
;; sign, an ending or a break inside is divided there.  The new ones are
;; numbered X1, X2 and so on.
(define (written-measures score)
  (define items
    (append (score-items score)
            (append-map staff-items
                        (append-map part-staves (score-parts score)))))
  (define edge-times
    (map car (runs (sort (map item-time (filter edge? items)) <) identity)))
  (let loop ((measures (score-measures score)) (times edge-times) (count 1)
             (result '()))
    (cond
     ((null? measures) (list->vector (reverse result)))
     ((or (null? times) (>= (car times) (measure-end (car measures))))
      (loop (cdr measures) times count (cons (car measures) result)))
     ((<= (car times) (measure-start (car measures)))
      (loop measures (cdr times) count result))
     (else
      (let ((measure (car measures)) (time (car times)))
        (loop (cons (make-measure time (measure-end measure)
                                  (format #f "X~a" count) #t)
                    (cdr measures))
              (cdr times) (1+ count)
              (cons (set-fields measure ((measure-end) time)) result)))))))

;;; =======================================================================
;;; The bar lines of a part
;;; =======================================================================

;; Returns the bar lines of some staves, one staff after the other.
(define (bar-lines staves)
  (append-map (lambda (staff) (items-of (staff-items staff) 'bar-line))
              staves))

;; Returns the first item at each time.
(define (first-at-times items)
  (define seen (make-hash-table))
  (filter (lambda (item)
            (define time (item-time item))
            (and (not (hash-ref seen time)) (hash-set! seen time #t)))
          items))

;; Returns the bar lines at the edges of measures that hold for all parts:
;; LilyPond need not print them on each staff.  Staves are those of all parts.
(define (shared-bars staves measures)
  (define edges (make-hash-table))
  (for-each (lambda (measure)
              (hash-set! edges (measure-start measure) #t)
              (hash-set! edges (measure-end measure) #t))
            (vector->list measures))
  (first-at-times
   (filter (lambda (bar)
             (and (not (item-ref bar 'own-bars))
                  (hash-ref edges (item-time bar))))
           (bar-lines staves))))

;; Returns the bar lines of a part, with the endings, the numbers of
;; repetitions and the names of the segnos at their time.
;;
;; A part has the bar lines of its first staff, and where that has none, those
;; of its other staves and of the other parts.  Items are those of the score,
;; and segnos is a table from the time of a bar line to the name of its segno.
(define (bars-with-endings staves items segnos shared)
  (define endings (items-of items 'ending))
  ;; The last ending with a type at a time.
  (define (ending-table type)
    (define table (make-hash-table))
    (for-each (lambda (ending)
                (if (eq? type (eq? (item-ref ending 'type) 'start))
                    (hash-set! table (item-time ending) ending)))
              endings)
    table)
  (define starts (ending-table #t))
  (define stops (ending-table #f))
  (define repeats (first-at-times (items-of items 'repeat-end)))
  (define repeat-times (make-hash-table))
  ;; An ending can start or stop where there is no bar line.
  (define without-bar
    (map (lambda (ending)
           (build-item 'bar-line (cons (item-time ending) 0)
                       'glyph "" 'start "|" 'end "|"))
         endings))
  (for-each (lambda (item)
              (hash-set! repeat-times (item-time item) (item-ref item 'times)))
            repeats)
  (map (lambda (bar)
         (define time (item-time bar))
         (item-with bar
                    'segno (hash-ref segnos time)
                    'times (hash-ref repeat-times time)
                    'ending-start (hash-ref starts time)
                    'ending-stop (hash-ref stops time)))
       (keyed-sort (first-at-times
                    (append (bar-lines staves) shared without-bar))
                   item-time)))

;;; =======================================================================
;;; Placing
;;; =======================================================================

;; Puts each bar line at the end of a measure or at the start of the next one,
;; or at both, and any other inside its measure.  Bars are what
;; bars-with-endings has returned.
(define (place-bars! places bars)
  (define measures (places-measures places))
  (define end (last-end measures))
  (define (place-bar! bar)
    (define time (item-time bar))
    (define start? (measure-starts? measures time))
    (cond
     ((or start? (= time end))
      (if (and start? (or (item-ref bar 'start) (item-ref bar 'ending-start)))
          (put! places start-layer time (item-with bar 'location 'left)))
      (if (and (positive? time)
               (or (item-ref bar 'end) (item-ref bar 'ending-stop)))
          (put! places end-layer time (item-with bar 'location 'right)
                #:at-end #t)))
     ((not (string-null? (item-ref bar 'glyph)))
      (put! places bar-layer time (item-with bar 'location 'middle)))))
  (for-each place-bar! bars))

;; Puts the breaks at the start of their measures.  A page starts a system too.
(define (place-breaks! places items)
  (define end (last-end (places-measures places)))
  (define pages (make-hash-table))
  (define (double? item)
    (and (eq? (item-kind item) 'line-break)
         (hash-ref pages (item-time item))))
  (for-each (lambda (item) (hash-set! pages (item-time item) #t))
            (items-of items 'page-break))
  (for-each (lambda (item)
              (define time (item-time item))
              (if (and (< 0 time end) (not (double? item)))
                  (put! places start-layer time item)))
            (items-of items 'line-break 'page-break)))
