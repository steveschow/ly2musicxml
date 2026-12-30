;;;; Makes the elements of chord symbols, chord diagrams and figured bass.

(define-module (scm writing harmony)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm writing pitches)
  #:export (harmony-element figures-element))

;;; =======================================================================
;;; Kinds of chords
;;; =======================================================================

;; The notes of each kind above the root: numbers, or lists of a number and
;; what holds for it: flat or sharp, each for a semitone, and optional for one
;; that may be missing from the chord.
(define kinds
  '((major 3 5)
    (minor (3 flat) 5)
    (augmented 3 (5 sharp))
    (diminished (3 flat) (5 flat))
    (suspended-second 2 5)
    (suspended-fourth 4 5)
    (power 5)
    (major-sixth 3 5 6)
    (minor-sixth (3 flat) 5 6)
    (dominant 3 5 (7 flat))
    (major-seventh 3 5 7)
    (minor-seventh (3 flat) 5 (7 flat))
    (major-minor (3 flat) 5 7)
    (augmented-seventh 3 (5 sharp) (7 flat))
    (half-diminished (3 flat) (5 flat) (7 flat))
    (diminished-seventh (3 flat) (5 flat) (7 flat flat))
    (dominant-ninth 3 5 (7 flat) 9)
    (major-ninth 3 5 7 9)
    (minor-ninth (3 flat) 5 (7 flat) 9)
    (dominant-11th (3 optional) 5 (7 flat) 9 11)
    (major-11th (3 optional) 5 7 9 11)
    (minor-11th (3 flat) 5 (7 flat) 9 11)
    (dominant-13th 3 5 (7 flat) 9 (11 optional) 13)
    (major-13th 3 5 7 9 (11 optional) 13)
    (minor-13th (3 flat) 5 (7 flat) 9 (11 optional) 13)))

;; A change of a kind: the type is add, alter or subtract.
(define-object degree number alteration type)

;; The alteration in whole tones of a note in the table.
(define (note-alteration note)
  (define (marks name)
    (count (cut eq? name <>) (cdr note)))
  (/ (- (marks 'sharp) (marks 'flat)) 2))

;; Returns what has to be changed in a kind to give some notes, as degrees.
;; Notes are those of the kind, and steps lists of the number and the
;; alteration of each note.
(define (kind-degrees notes steps)
  (define (compare notes left result)
    (if (null? notes)
        ;; An added seventh counts from the minor one.
        (append
         (reverse result)
         (map (lambda (step)
                (make-degree (first step)
                             (+ (second step) (if (= (first step) 7) 1/2 0))
                             'add))
              left))
        (let* ((note (if (pair? (car notes)) (car notes) (list (car notes))))
               (number (first note))
               (alteration (note-alteration note))
               (same (or (find (cut equal? <> (list number alteration)) left)
                         (find (lambda (step) (= (first step) number)) left)))
               (others (if same (delete1 same left) left)))
          (cond
           ((not same)
            (compare (cdr notes) left
                     (if (memq 'optional note)
                         result
                         (cons (make-degree number 0 'subtract) result))))
           ((= (second same) alteration) (compare (cdr notes) others result))
           (else
            (compare (cdr notes) others
                     (cons (make-degree number (- (second same) alteration)
                                        'alter)
                           result)))))))
  (keyed-sort (compare notes steps '()) degree-number))

;; Returns a list without the first thing that is equal to one.
(define (delete1 thing things)
  (if (equal? (car things) thing)
      (cdr things)
      (cons (car things) (delete1 thing (cdr things)))))

;; Returns a pair of the kind that needs the fewest changes, and its degrees.
(define (find-kind steps)
  (reduce (lambda (row best)
            (if (< (length (cdr row)) (length (cdr best))) row best))
          #f
          (map (lambda (row) (cons (car row) (kind-degrees (cdr row) steps)))
               kinds)))

;;; =======================================================================
;;; Chord symbols and diagrams
;;; =======================================================================

;; Returns the element for a chord diagram.
(define (frame-element frame)
  (define (dot-element dot)
    `(frame-note (string ,(dot-string dot))
                 (fret ,(dot-fret dot))
                 ,(and (dot-finger dot) `(fingering ,(dot-finger dot)))
                 ,(and (dot-barre dot)
                       `(barre (@ (type ,(dot-barre dot)))))))
  `(frame (@ (unplayed ,(and (frame-muted frame) "x")))
          (frame-strings ,(frame-strings frame))
          (frame-frets ,(frame-frets frame))
          ,(and (frame-first frame) `(first-fret ,(frame-first frame)))
          ,(map dot-element (frame-dots frame))))

(define (degree-element degree)
  `(degree (degree-value ,(degree-number degree))
           (degree-alter ,(* 2 (degree-alteration degree)))
           (degree-type ,(degree-type degree))))

;; Returns the element for a chord symbol.  A diagram without a chord symbol
;; has a symbol that is not printed.  Staff is the number that is written, or
;; #f.
(define (harmony-element item staff)
  (define hidden? (eq? (item-kind item) 'chord-diagram))
  (define root (item-ref item 'root))
  (define bass (item-ref item 'bass))
  (define frame (item-ref item 'frame))
  (define kind (if root (find-kind (item-ref item 'steps)) '(none)))
  `(harmony (@ (print-object ,(and hidden? "no")) (print-frame ,hidden?)
               (placement ,(item-ref item 'side))
               (color ,(item-ref item 'color)))
            (root ,(apply (cut step-elements <> <> 'root-) (or root '(0 0))))
            (kind ,(car kind))
            ,(and bass
                  `(bass ,(apply (cut step-elements <> <> 'bass-) bass)))
            ,(map degree-element (cdr kind))
            ,(and frame (frame-element frame))
            ,(and staff `(staff ,staff))))

;;; =======================================================================
;;; Figured bass
;;; =======================================================================

(define (figure-element figure)
  (define line (figure-line figure))
  (define number (figure-number figure))
  (define mark (figure-mark figure))
  (define color (figure-color figure))
  (define accidental
    (and (figure-alteration figure)
         (accidental-name (figure-alteration figure))))
  (define before?
    (or (not number) mark (eq? (figure-side figure) 'left)))
  (define suffix (or mark (and (not before?) accidental)))
  (define extend `(extend (@ (type ,line))))
  (if (memq line '(continue stop))
      `(figure ,extend)
      `(figure ,(and before? accidental
                     `(prefix (@ (color ,color)) ,accidental))
               ,(and number `(figure-number (@ (color ,color)) ,number))
               ,(and suffix `(suffix (@ (color ,color)) ,suffix))
               ,(and line extend))))

;; Returns the element for the figures at a time.  An item without figures is
;; one empty figure.  Duration is in divisions.
(define (figures-element item duration)
  (define figures (or (item-ref item 'figures) '()))
  `(figured-bass (@ (parentheses ,(item-ref item 'parentheses))
                    (placement ,(item-ref item 'side)))
                 ,(if (null? figures) '(figure) (map figure-element figures))
                 (duration ,duration)))
