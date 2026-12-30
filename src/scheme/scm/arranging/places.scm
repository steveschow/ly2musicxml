;;;; Keeps everything that stands in the measures of a part, with its place.
;;;;
;;;; MusicXML writes a measure as one list.  Everything of one voice stands in
;;;; it together, and then <backup> goes back to the start for the next voice.
;;;; Such a run is a layer here.  Each thing has an entry, whose position says
;;;; in which layer and where in it that is, so that sorting the entries gives
;;;; the list.

(define-module (scm arranging places)
  #:use-module (srfi srfi-1)
  #:use-module (scm model)
  #:use-module (scm arranging pieces)
  #:export (start-layer bar-layer score-layer end-layer staff-layer
            voice-layer stop-rank setting-rank item-rank change-rank
            figure-rank piece-rank new-places put! grace-notes? grace-layer
            arranged-measures))

;; The layers of a measure in their order.  Those of staves and voices have a
;; number too.
(define start-layer '(0 0))
(define bar-layer '(1 0))
(define score-layer '(4 0))
(define end-layer '(5 0))

;; The layer for what belongs to a staff and to no voice.
(define (staff-layer number)
  (list 2 number))

;; The layer for what stands among the notes of a voice.
(define (voice-layer number)
  (list 3 number))

;; The order of what stands at the same time in a layer.
(define stop-rank 0)
(define setting-rank 1)
(define item-rank 2)
(define change-rank 3)
(define figure-rank 4)
(define piece-rank 5)

;; Where something stands in a measure.  Offset is the time from the start of
;; the measure.
(define-object position layer offset grace rank)

;; One thing in a measure: a chord-piece, an item or a setting.  Staff and
;; voice are the numbers that are written for it, or #f.
(define-object entry position content staff voice)

;; A measure with its entries in the order of writing.  Implicit says that its
;; number does not count.
(define-object arranged-measure number implicit length entries)

;; The entries of each measure of a part, while they are collected: a vector of
;; lists with the last one first.  Several says that the part has several
;; staves, whose numbers must then be written.  Grace-layers has the layers
;; with grace notes, by staff and time.
(define-object places measures several entries grace-layers)

(define (new-places measures several?)
  (make-places measures several? (make-vector (vector-length measures) '())
               (make-hash-table)))

;; Compares lists of numbers, the first ones first.
(define (numbers<? a b)
  (and (pair? a)
       (or (< (car a) (car b))
           (and (= (car a) (car b)) (numbers<? (cdr a) (cdr b))))))

(define (position-numbers position)
  (append (position-layer position)
          (list (position-offset position) (position-grace position)
                (position-rank position))))

;; Puts something in its measure.  At-end says that it stands at the end of a
;; measure when its time is between two.
(define* (put! places layer time content
               #:key (staff #f) (voice #f) (grace 0) (rank item-rank)
               (at-end #f))
  (define measures (places-measures places))
  (define entries (places-entries places))
  (define grace-layers (places-grace-layers places))
  (define index
    (let ((index (measure-index measures time)))
      (if (and at-end (positive? index)
               (= (measure-start (vector-ref measures index)) time))
          (1- index)
          index)))
  (define offset (- time (measure-start (vector-ref measures index))))
  (vector-set! entries index
               (cons (make-entry (make-position layer offset grace rank)
                                 content (and (places-several places) staff)
                                 voice)
                     (vector-ref entries index)))
  (if (and (= rank piece-rank) (not (zero? grace)))
      (hash-set! grace-layers (cons staff time)
                 (cons layer
                       (hash-ref grace-layers (cons staff time) '())))))

;; Whether a staff has grace notes at a time.
(define (grace-notes? places staff time)
  (->bool (hash-ref (places-grace-layers places) (cons staff time))))

;; Returns the layer for what stands among the grace notes of a staff: that of
;; the first voice with grace notes at a time.
(define (grace-layer places staff time)
  (define layers
    (hash-ref (places-grace-layers places) (cons staff time)
              (list (staff-layer staff))))
  (reduce (lambda (layer lowest) (if (numbers<? layer lowest) layer lowest))
          #f layers))

;; Returns the entries in the order of writing.  Those with equal positions
;; keep theirs.
(define (sort-entries entries)
  (map cdr
       (stable-sort (map (lambda (entry)
                           (cons (position-numbers (entry-position entry))
                                 entry))
                         entries)
                    (lambda (a b) (numbers<? (car a) (car b))))))

;;; =======================================================================
;;; Directions above each other
;;; =======================================================================

;; Returns what the entries of a stack have in common, or #f for an entry
;; without a height.
(define (stack-key entry)
  (define item (entry-content entry))
  (and (item? item) (item-ref item 'height)
       (list (position-numbers (entry-position entry)) (entry-staff entry)
             (item-ref item 'side))))

;; Returns the entries of a measure, which are in the order of writing.  Those
;; that stand above each other get the order from the staff outward.
(define (stacked entries)
  (define stacks (make-hash-table))
  (define (nearer? a b)
    (define (height entry)
      (item-ref (entry-content entry) 'height))
    (if (eq? (item-ref (entry-content a) 'side) 'below)
        (> (height a) (height b))
        (< (height a) (height b))))
  (define keys (map stack-key entries))
  (define (next! key entry)
    (define stack (and key (hash-ref stacks key)))
    (if stack (hash-set! stacks key (cdr stack)))
    (if stack (car stack) entry))
  (for-each (lambda (key entry)
              (if key
                  (hash-set! stacks key
                             (cons entry (hash-ref stacks key '())))))
            keys entries)
  (for-each (lambda (key)
              (hash-set! stacks key
                         (stable-sort (reverse (hash-ref stacks key))
                                      nearer?)))
            (delete-duplicates (filter identity keys)))
  (map-in-order next! keys entries))

;;; =======================================================================
;;; The measures
;;; =======================================================================

(define (arranged-measures places)
  (map (lambda (measure entries)
         (define number (measure-number measure))
         (define pickup? (measure-pickup measure))
         (make-arranged-measure (if (and pickup? (not (string? number)))
                                    0
                                    number)
                                pickup? (measure-length measure)
                                (stacked
                                 (sort-entries (reverse entries)))))
       (vector->list (places-measures places))
       (vector->list (places-entries places))))
