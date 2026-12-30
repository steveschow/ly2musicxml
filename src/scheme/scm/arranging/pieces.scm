;;;; Divides chords into pieces that can be written as one note, with the items
;;;; of each.

(define-module (scm arranging pieces)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm beams)
  #:export (measure-index measure-at measure-starts? last-end chord-wide
            chord-pieces))

;; A chord or rest, or the part of one that can be written as one note.
;; Written is #f for a rest of a whole measure, and for a length that is no
;; written value.  First and last say whether it is the first and the last
;; piece.  Clef is the one that is valid for it, and levels are those of its
;; beam, or #f.  Items are those of the chord that are written at it, and notes
;; are pairs of a note and its items.
(define-object chord-piece
  chord time duration written first last clef levels items notes)

(define (chord-piece-end piece)
  (+ (chord-piece-time piece) (chord-piece-duration piece)))
(export chord-piece-end)

;;; =======================================================================
;;; Measures as they are written: a vector, for a quick search
;;; =======================================================================

;; Returns the number of the measure in which a time is, from 0.
(define (measure-index measures time)
  (max 0 (1- (upper-index measures time
                          (lambda (time measure)
                            (< time (measure-start measure)))))))

(define (measure-at measures time)
  (vector-ref measures (measure-index measures time)))

(define (measure-starts? measures time)
  (= (measure-start (measure-at measures time)) time))

;; The end of the score.
(define (last-end measures)
  (measure-end (vector-ref measures (1- (vector-length measures)))))

;;; =======================================================================
;;; Written values
;;; =======================================================================

;; The longest note, a maxima of 8 whole notes, has this base-2 logarithm.
(define longest-log -3)

;; Returns a length as a list of written values, the longest first, or #f.
;;
;; Each value takes as many dots as fit: 7/8 is a half note with two dots.  In
;; binary that is easy to see: 7/8 has the numerator 111, whose highest digit
;; is the note, and the ones after it are the dots.  What is too long for one
;; note starts with as many of the longest as needed.
(define (length->values length)
  (define denominator-log (1- (integer-length (denominator length))))
  (define longest (ash 1 (- denominator-log longest-log)))
  ;; The number of ones after the highest digit.
  (define (count-dots rest top)
    (let count ((dots 0))
      (if (and (> top dots) (logbit? (- top dots 1) rest))
          (count (1+ dots))
          dots)))
  (define (divide rest)
    (cond
     ((<= rest 0) '())
     ((>= rest (* 2 longest))
      (cons (make-written longest-log 0) (divide (- rest longest))))
     (else
      (let* ((top (1- (integer-length rest)))
             (dots (count-dots rest top)))
        (cons (make-written (- denominator-log top) dots)
              (divide (- rest (ash (1- (ash 1 (1+ dots))) (- top dots)))))))))
  (and (= (denominator length) (ash 1 denominator-log))
       (divide (numerator length))))

;; Returns the parts of a note inside a measure, as lists of a start, a length
;; and a written value.  Scale is the sounding length of one unit of written
;; length.
(define (divide-length start end scale)
  (define values (length->values (/ (- end start) scale)))
  (define (place values start)
    (if (null? values)
        '()
        (let ((length (* scale (written-length (car values)))))
          (cons (list start length (car values))
                (place (cdr values) (+ start length))))))
  (if values
      (place values start)
      (list (list start (- end start) #f))))

;; Returns the parts of a chord as divide-length does: it is divided at the end
;; of each measure, and then into written values.
(define (divide-chord chord measures)
  (define time (chord-time chord))
  (define end (chord-end chord))
  (define ratio (chord-ratio chord))
  (define scale (/ (ratio-normal ratio) (ratio-actual ratio)))
  (define bar-rest? (eq? (chord-kind chord) 'bar-rest))
  (define first-index (measure-index measures time))
  (define (divide index)
    (if (= index (vector-length measures))
        '()
        (let* ((measure (vector-ref measures index))
               (part-start (max time (measure-start measure)))
               (part-end (min end (measure-end measure))))
          (if (>= part-start end)
              '()
              (append (if bar-rest?
                          (list (list part-start (- part-end part-start) #f))
                          (divide-length part-start part-end scale))
                      (divide (1+ index)))))))
  (if (or (grace-chord? chord)
          (and (not bar-rest?)
               (<= end (measure-end (vector-ref measures first-index)))))
      (list (list time (chord-duration chord) (chord-written chord)))
      (divide first-index)))

;; Returns the levels of a beam at each piece of a note.  Between two pieces
;; the beam has the levels that both have.  Values has the written value of
;; each piece, or #f.
(define (divide-levels levels values)
  (define left (count (cut member <> '("end" "continue")) levels))
  (define right (count (cut member <> '("begin" "continue")) levels))
  (define flags
    (map (lambda (value) (if value (written-flags value) 0)) values))
  ;; The notes before and after it have what the note joins to them.
  (drop-right
   (cdr (beam-levels
         `((0 ,left)
           ,@(map list
                  (cons left (cdr flags))
                  (append (drop-right flags 1) (list right)))
           (,right 0))))
   1))

;;; =======================================================================
;;; Items of divided notes
;;; =======================================================================

;; The kinds of a chord that every note of it has in MusicXML; the others are
;; written at the first note.
(define chord-wide '(arpeggio hidden stem cue))

;; To which pieces of a divided note the items of a kind go.  All others go to
;; the first, but for the ends of lines, see at-piece?.
(define every-piece
  '(notehead parentheses rest hidden stem beam height tremolo harmonic
    tab-string fret cue))
(define last-piece '(let-ring bend bend-after breath caesura))

;; Marks that say something about the end of a note.
(define ending-marks
  '(fermata shortfermata veryshortfermata longfermata verylongfermata
    henzeshortfermata henzelongfermata staccato staccatissimo tenuto portato))

;; Lines that come to the first piece and go from the last.
(define leaving-lines '(tie glissando))

;; Whether a trill line ends at a piece: the last one that starts before its
;; end.
(define (ends-trill? item piece)
  (and (< (chord-piece-time piece) (item-time item))
       (or (chord-piece-last piece)
           (>= (chord-piece-end piece) (item-time item)))))

;; Whether an item of a chord or note is written at a piece.
(define (at-piece? item piece)
  (define kind (item-kind item))
  (define chord (chord-piece-chord piece))
  (define at (item-ref item 'at))
  ;; A line that comes from a grace note at the same time ends at the first.
  (define (at-end?)
    (or (and (eq? (item-ref item 'type)
                  (if (memq kind leaving-lines) 'start 'stop))
             (not (item-ref item 'from-grace)))
        (memq kind last-piece)
        (and (eq? kind 'mark) (memq (item-ref item 'name) ending-marks))))
  (cond
   ((and at (not (grace-chord? chord)))
    (and (<= (chord-piece-time piece) at) (< at (chord-piece-end piece))))
   ((memq kind every-piece) #t)
   ;; The measures of a rest are not pieces.
   ((eq? (chord-kind chord) 'bar-rest) (chord-piece-first piece))
   ((and (eq? kind 'trill) (item-now item)) (ends-trill? item piece))
   ((at-end?) (chord-piece-last piece))
   (else (chord-piece-first piece))))

;; Returns the pieces of a chord.  Clef-at returns the clef that is valid at a
;; time, or #f.
(define (chord-pieces chord measures clef-at)
  (define parts (divide-chord chord measures))
  (define last-index (1- (length parts)))
  (define beam (find-item (chord-items chord) 'beam))
  (define levels
    (cond ((not beam) (map (const #f) parts))
          ((zero? last-index) (list (item-ref beam 'levels)))
          (else (divide-levels (item-ref beam 'levels) (map third parts)))))
  (define (make-piece index part own-levels)
    (define piece
      (make-chord-piece chord (first part) (second part) (third part)
                        (zero? index) (= index last-index)
                        (clef-at (first part)) own-levels '() '()))
    (define (own-items items)
      (filter (cut at-piece? <> piece) items))
    (set-chord-piece-items! piece (own-items (chord-items chord)))
    (set-chord-piece-notes! piece
                            (map (lambda (note)
                                   (cons note (own-items (note-items note))))
                                 (chord-notes chord)))
    piece)
  (map make-piece (iota (length parts)) parts levels))
