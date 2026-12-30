;;;; Finds the measures of a score from how LilyPond counts bars.

(define-module (scm reading measures)
  #:use-module (srfi srfi-1)
  #:use-module (scm model)
  #:use-module (scm reading state)
  #:export (make-measure-reader number-bars! build-measures))

;; The start of a bar: its time and number, whether it is that of a pickup, the
;; time at which the bar should end, and the length of a bar.
(define-object bar-start time number pickup end length)

;; Returns a length that LilyPond gives as a moment or as a number, which can
;; be infinite, or 0 for anything else.
(define (as-length value)
  (cond ((pair? value) (now-time value))
        ((number? value) value)
        (else 0)))

(define (add-start! state start)
  (set-state-starts! state (cons start (state-starts state))))

;; Adds the bars that LilyPond has passed over.  It does so in compressed
;; rests, and in version 2.24 while it skips music.  Returns whether the last
;; of these bars ends now.
(define (add-passed-bars! state time)
  (let* ((last-start (first (state-starts state)))
         (end (bar-start-end last-start))
         (length (bar-start-length last-start)))
    (cond ((or (bar-start-pickup last-start) (<= length 0) (> end time)
               (>= (state-end state) end))
           #f)
          ((= end time) (> time (bar-start-time last-start)))
          (else
           (add-start! state (make-bar-start
                              end (1+ (bar-start-number last-start)) #f
                              (+ end length) length))
           (add-passed-bars! state time)))))

;; Returns a procedure that adds a measure when one starts now.  A measure
;; starts where all timings start a bar.  In a passage without time, and where
;; it ends, one starts at each bar line.  The procedure gets the present time,
;; what each context that counts bars says, first that of the highest staff,
;; and whether LilyPond has made a bar line now.
(define (make-measure-reader state)
  (define free? #f)
  (lambda (time timings bar-line?)
    (define starts (state-starts state))
    (define top (first timings))
    (define position (as-length (assq-ref top 'measurePosition)))
    (define bar-length (as-length (assq-ref top 'measureLength)))
    (define number
      (let ((number (assq-ref top 'currentBarNumber)))
        (if (number? number) number (1+ (length starts)))))
    (define end
      (- (if (negative? position) time (+ time bar-length)) position))
    (define passed?
      (and (pair? starts) (not free?)
           (every (lambda (timing)
                    (equal? (assq-ref timing 'measureLength)
                            (assq-ref top 'measureLength)))
                  timings)
           (add-passed-bars! state time)
           (zero? position)))
    (cond
     ((null? starts)
      (add-start! state (make-bar-start time number (negative? position) end
                                        bar-length)))
     ((and (> time (bar-start-time (first (state-starts state))))
           (if free?
               bar-line?
               (or passed?
                   (every (lambda (timing) (assq-ref timing 'starts))
                          timings))))
      (add-start! state (make-bar-start time number #f end bar-length)))
     (else
      ;; A new time signature or a free passage changes the end.
      (set-bar-start-end! (first (state-starts state)) end)
      (set-bar-start-length! (first (state-starts state)) bar-length)))
    (if (pair? (cdr timings)) (set-state-own-bars! state #t))
    (set! free? (eq? #f (assq-ref top 'timing)))))

;; Gives the start of each measure its number, from 0.  The end of the score
;; counts as the start of another measure.
(define (number-bars! state)
  (define starts (map bar-start-time (reverse (state-starts state))))
  (define bars (state-bars state))
  (for-each (lambda (time number) (hash-set! bars time number))
            starts (iota (length starts)))
  (if (not (hash-ref bars (state-end state)))
      (hash-set! bars (state-end state) (length starts))))

(define (build-measures state)
  (define starts (reverse (state-starts state)))
  (define measures
    (filter-map
     (lambda (start end)
       (and (not (= end (bar-start-time start)))
            (make-measure (bar-start-time start) end (bar-start-number start)
                          (bar-start-pickup start))))
     starts
     (append (map bar-start-time (if (null? starts) '() (cdr starts)))
             (list (state-end state)))))
  ;; A score of only grace notes has one measure without length.
  (if (null? measures) (list (make-measure 0 0 1 #f)) measures))
