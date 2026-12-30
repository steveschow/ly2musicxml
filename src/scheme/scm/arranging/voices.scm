;;;; Orders the voices of a staff and gives them their numbers.

(define-module (scm arranging voices)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm arranging pieces)
  #:export (without-overlaps order-voices new-voice-numbers take-number!))

;; Returns the chords of a voice as lists in which none overlap.  MusicXML has
;; one note after the other in a voice.  Of those that start together, the
;; shortest stays in the first list.
(define (without-overlaps chords)
  (define (chord<? a b)
    (or (now<? (chord-now a) (chord-now b))
        (and (now=? (chord-now a) (chord-now b))
             (< (chord-duration a) (chord-duration b)))))
  (define (divide chords)
    (let loop ((left chords) (kept '()) (moved '()) (end 0))
      (cond
       ((null? left)
        (cons (reverse kept)
              (if (null? moved) '() (divide (reverse moved)))))
       ((or (and (not (grace-chord? (car left)))
                 (< (chord-time (car left)) end))
            (and (pair? kept)
                 (now=? (chord-now (car kept)) (chord-now (car left)))))
        (loop (cdr left) kept (cons (car left) moved) end))
       (else
        (loop (cdr left) (cons (car left) kept) moved
              (max end (chord-end (car left))))))))
  (if (null? chords)
      '()
      (divide (stable-sort chords chord<?))))

;; Whether any chords of two voices sound at one time.
(define (overlap? a b)
  (define (timed-chords voice)
    (remove grace-chord? (voice-chords voice)))
  ;; Lists of a time, 1 for a start or -1 for an end, and a voice.
  (define (changes voice)
    (append-map (lambda (chord)
                  (list (list (chord-time chord) 1 voice)
                        (list (chord-end chord) -1 voice)))
                (timed-chords voice)))
  ;; Ends come before starts at the same time.
  (define (change<? a b)
    (or (< (first a) (first b))
        (and (= (first a) (first b)) (< (second a) (second b)))))
  (let loop ((left (sort (append (changes a) (changes b)) change<?))
             (in-a 0) (in-b 0))
    (cond ((and (positive? in-a) (positive? in-b)) #t)
          ((null? left) #f)
          ((eq? (third (car left)) a)
           (loop (cdr left) (+ in-a (second (car left))) in-b))
          (else (loop (cdr left) in-a (+ in-b (second (car left))))))))

;; Returns the voices of a staff in the order of their numbers.  A voice whose
;; stems are all down comes after a later one with all stems up, when they
;; overlap and there is no such one before it.
(define (order-voices voices)
  ;; A staff can have many short voices.  Their chords are compared only when
  ;; there is a time at which both are there.
  (define starts (make-hash-table))
  (define ends (make-hash-table))
  (define (meet? a b)
    (and (< (hashq-ref starts a) (hashq-ref ends b))
         (< (hashq-ref starts b) (hashq-ref ends a))
         (overlap? a b)))
  ;; Returns the voices with stems up that sound with a voice.
  (define (partners voice others)
    (filter (lambda (other)
              (and (eq? (voice-stems other) 'up) (meet? voice other)))
            others))
  (define (insert-after voice other voices)
    (append-map (lambda (each)
                  (if (eq? each other) (list each voice) (list each)))
                voices))
  (for-each
   (lambda (voice)
     (define chords (voice-chords voice))
     (hashq-set! starts voice (reduce min 0 (map chord-time chords)))
     (hashq-set! ends voice (reduce max 0 (map chord-end chords))))
   voices)
  (let loop ((waiting voices) (result '()))
    (if (null? waiting)
        (reverse result)
        (let* ((voice (car waiting))
               (later
                (if (and (eq? (voice-stems voice) 'down)
                         (null? (partners voice result)))
                    (partners voice (cdr waiting))
                    '())))
          (if (null? later)
              (loop (cdr waiting) (cons voice result))
              (loop (insert-after voice (last later) (cdr waiting))
                    result))))))

;; Returns the times that some chords take, as pairs of start and end: also
;; those between two notes under one beam, and those of whole tuplets.
(define (busy-times chords)
  (define times (make-hash-table))
  (define (add! key chord)
    (define known (hashv-ref times key))
    (hashv-set! times key (cons (if known (car known) (chord-time chord))
                                (chord-end chord))))
  (for-each
   (lambda (chord)
     (add! chord chord)
     (for-each (lambda (item)
                 (add! (or (item-ref item 'group) (item-ref item 'span))
                       chord))
               (items-of (chord-items chord) 'beam 'tuplet)))
   chords)
  (hash-map->list (lambda (key time) time) times))

;; Gives each list of chords the lowest number that is free all its time.  One
;; number can go to several voices of a staff that are not there at the same
;; time.  First is the first number for the staff, and next the one after all
;; that are used.  Taken has the times that are taken, by number and measure.
(define-object voice-numbers measures first next taken)

(define (new-voice-numbers measures first)
  (make-voice-numbers measures first first (make-hash-table)))

;; Returns the number for a list of chords, and keeps its time.
(define (take-number! numbers chords)
  (define measures (voice-numbers-measures numbers))
  (define taken (voice-numbers-taken numbers))
  (define times (busy-times chords))
  ;; The keys of the measures through which a time goes.
  (define (keys number time)
    (define start (measure-index measures (car time)))
    (define end (measure-index measures (cdr time)))
    (map (cut cons number <>) (iota (1+ (- end start)) start)))
  (define (overlaps? a b)
    (and (< (car a) (cdr b)) (< (car b) (cdr a))))
  (define (free? number time)
    (not (any (lambda (key)
                (any (cut overlaps? time <>) (hash-ref taken key '())))
              (keys number time))))
  (let search ((number (voice-numbers-first numbers)))
    (if (every (cut free? number <>) times)
        (begin
          (for-each (lambda (time)
                      (for-each (cut collect! taken <> time)
                                (keys number time)))
                    times)
          (set-voice-numbers-next! numbers (max (voice-numbers-next numbers)
                                                (1+ number)))
          number)
        (search (1+ number)))))
