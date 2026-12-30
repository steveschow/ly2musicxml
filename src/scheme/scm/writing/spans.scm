;;;; Numbers the lines that are open at the same time.

(define-module (scm writing spans)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm arranging arrange)
  #:use-module (scm arranging pieces)
  #:use-module (scm arranging places)
  #:export (line-pool arpeggio-numbers make-numberer))

;; The largest number that MusicXML has.
(define most-lines 16)

;; Returns what lines have in common that share their numbers, because they are
;; one element in MusicXML.
(define (line-pool item)
  (case (item-kind item)
    ((glissando) (if (eq? (item-ref item 'line) 'wavy) 'glissando 'slide))
    ((sustain sostenuto) 'pedal)
    (else (item-kind item))))

;; Returns the items in an entry that belong to a line.
(define (items-with-span entry)
  (define content (entry-content entry))
  (filter (cut item-ref <> 'span)
          (cond ((chord-piece? content)
                 (append (chord-piece-items content)
                         (append-map cdr (chord-piece-notes content))))
                ((item? content) (list content))
                (else '()))))

;; Returns a pair for each entry in some arranged-measures that has items of a
;; line: its place, and these items.
(define (placed-spans measures)
  (define (entry-spans index entry)
    (define position (entry-position entry))
    (define items (items-with-span entry))
    (and (pair? items)
         (cons (list index (position-offset position)
                     (position-grace position))
               items)))
  (concatenate
   (enumerate (lambda (index measure)
                (filter-map (cut entry-spans index <>)
                            (arranged-measure-entries measure)))
              measures)))

;; Warns of a line that is left out because MusicXML has no number.
(define (warn-of-many warn)
  (warn (format #f "of more than ~a open lines of a kind only ~a are exported"
                most-lines most-lines)))

;; Returns a table of the numbers of all arpeggios of a score by their spans.
;; Chords in several parts are played as one arpeggio when they have the same
;; number, so the numbers count for the whole score.  Parts are the
;; arranged-parts.
(define (arpeggio-numbers parts warn)
  (define counts (make-hash-table))
  (define result (make-hash-table))
  (define (add! place item)
    (define span (item-ref item 'span))
    (define key (cons (item-kind item) place))
    (if (not (or (item-ref item 'type) (hash-get-handle result span)))
        (let ((number (1+ (hash-ref counts key 0))))
          (hash-set! counts key number)
          (hash-set! result span (and (<= number most-lines) number))
          (if (> number most-lines) (warn-of-many warn)))))
  (for-each (lambda (row) (for-each (cut add! (car row) <>) (cdr row)))
            (append-map (compose placed-spans arranged-part-measures) parts))
  result)

;; Returns a procedure that gives the number of the line of an item, or #f when
;; it has none.
;;
;; A line of a part has the lowest number that no other open line of its pool
;; has.  At one note, lines end before others start, but one can start and end
;; there.  Arpeggios is what arpeggio-numbers has returned.
(define (make-numberer measures arpeggios warn)
  (define numbers (make-hash-table))
  ;; By pool, an alist from the spans of the open lines to their numbers.
  (define open-lines (make-hash-table))
  (define (open-in pool)
    (hashq-ref open-lines pool '()))
  (define (close! row)
    (hashq-set! open-lines (cdr row)
                (alist-delete (car row) (open-in (cdr row)))))
  (define (open! row)
    (define taken (map cdr (open-in (cdr row))))
    (define number
      (find (lambda (number) (not (memv number taken)))
            (iota (1+ (length taken)) 1)))
    (hashq-set! open-lines (cdr row)
                (acons (car row) number (open-in (cdr row))))
    (if (<= number most-lines)
        (hash-set! numbers (car row) number)
        (warn-of-many warn)))
  ;; Opens and closes the lines with an end in an entry.
  (define (read-items! items)
    (define spans
      (filter-map (lambda (item)
                    (and (memq (item-ref item 'type) '(start stop))
                         (cons (item-ref item 'span) (line-pool item))))
                  items))
    (define rows
      (delete-duplicates spans (lambda (a b) (equal? (car a) (car b)))))
    ;; The first end in the file opens a line, also when it is a stop.
    (define opening
      (remove (lambda (row) (assoc (car row) (open-in (cdr row)))) rows))
    (define (both-ends? row)
      (= (count (lambda (other) (equal? (car other) (car row))) spans) 2))
    ;; A line that ends here leaves its number to those that start here.
    (for-each close! rows)
    (for-each open! opening)
    ;; A line with both ends here is not open after it.
    (for-each close! (filter both-ends? opening)))
  (for-each (lambda (row) (read-items! (cdr row))) (placed-spans measures))
  (lambda (item)
    (define span (item-ref item 'span))
    (and span (or (hash-ref numbers span) (hash-ref arpeggios span)))))
