;;;; The arranging stage: puts everything in the model at its place in the
;;;; measures of its part.

(define-module (scm arranging arrange)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm model)
  #:use-module (scm arranging bars)
  #:use-module (scm arranging instruments)
  #:use-module (scm arranging items)
  #:use-module (scm arranging jumps)
  #:use-module (scm arranging places)
  #:use-module (scm arranging settings)
  #:use-module (scm arranging staves)
  #:export (arrange))

;; A part with its instruments and its arranged-measures.
(define-object arranged-part part instruments measures)

;; What the writing stage needs: the score and its arranged-parts.
(define-object arranged-score score parts)

;; Returns an arranged-part.  Items are those of the score that this part has,
;; and shared the bar lines that hold for all parts.
(define (arrange-part part measures items jumps shared warn)
  (define staves (part-staves part))
  (define instruments (find-instruments part warn))
  (define places (new-places measures (pair? (cdr staves))))
  (place-bars! places
               (bars-with-endings staves items (jumps-segnos jumps) shared))
  (place-breaks! places items)
  (for-each (cut place-item! places jumps <> score-layer)
            (items-without items 'ending 'repeat-end 'line-break
                           'page-break))
  (place-staves! places staves jumps (instrument-changes instruments)
                 (drums? instruments))
  (place-settings! places staves)
  (make-arranged-part part instruments (arranged-measures places)))

;; Returns the items of the score without the segnos that stand in a bar line
;; too.  LilyPond can also make a mark for them, with two signs for the second
;; segno of a score and so on.
(define (without-bar-segnos items bars)
  (define times
    (map item-time (filter (lambda (bar)
                             (string-index (item-ref bar 'glyph) #\S))
                           bars)))
  (define (segno? piece)
    (equal? (piece-value piece) "segno"))
  (remove (lambda (item)
            (and (eq? (item-kind item) 'words) (memv (item-time item) times)
                 (every segno? (item-ref item 'text))))
          items))

;; Returns the arranged-score for a score.  Warn gets the warnings.
(define (arrange score warn)
  (define measures (written-measures score))
  (define jumps (find-jumps score))
  (define parts (score-parts score))
  (define staves (append-map part-staves parts))
  (define shared (shared-bars staves measures))
  (define items
    (join-at-time (without-bar-segnos (score-items score) (bar-lines staves))
                  'tempo 'speed 'speed))
  ;; The items of the score are written in the first part, but endings belong
  ;; to the bar lines of every part.
  (define endings (items-of items 'ending 'repeat-end))
  (make-arranged-score
   score
   (map-in-order (lambda (part)
                   (arrange-part part measures
                                 (if (eq? part (first parts)) items endings)
                                 jumps shared warn))
                 parts)))
