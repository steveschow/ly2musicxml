;;;; Procedures for lists, tables and sorted vectors that Guile does not have.

(define-module (scm tools)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:export (enumerate runs distinct keyed-sort
            collect! collected collectq! collectedq
            lower-index upper-index
            ->text blank? ->ascii replace-characters))

;;; Lists

;; Returns the results of process for each number, from start on, and thing.
(define* (enumerate process things #:optional (start 0))
  (map process (iota (length things) start) things))

;; Divides a list into lists of neighbors for which key gives equal values.
(define (runs things key)
  (define (add thing result)
    (let ((own (key thing)))
      (if (and (pair? result) (equal? (caar result) own))
          (cons (cons own (cons thing (cdar result))) (cdr result))
          (cons (list own thing) result))))
  (map (lambda (run) (reverse (cdr run)))
       (reverse (fold add '() things))))

;; Returns things without those that are the same object as an earlier one.
(define (distinct things)
  (define seen (make-hash-table))
  (filter (lambda (thing)
            (and (not (hashq-ref seen thing))
                 (hashq-set! seen thing #t)))
          things))

;; Sorts by a number that key gives, and keeps the order of equal ones.
(define (keyed-sort things key)
  (stable-sort things (lambda (a b) (< (key a) (key b)))))

;;; Tables of lists.  Each list is kept in reverse order while it grows.  The
;;; keys are values such as times; those of the procedures with a q are
;;; objects, which are compared by identity.  An object must never be a key of
;;; the others: it can lead back to itself, and Guile would compare it for
;;; ever.

(define (collect! table key value)
  (hash-set! table key (cons value (hash-ref table key '()))))

(define (collected table key)
  (reverse (hash-ref table key '())))

(define (collectq! table key value)
  (hashq-set! table key (cons value (hashq-ref table key '()))))

(define (collectedq table key)
  (reverse (hashq-ref table key '())))

;;; Sorted vectors

;; Returns the number of things at the start of a sorted vector for which
;; before? is true.
(define (count-before sorted before?)
  (let search ((low 0) (high (vector-length sorted)))
    (if (= low high)
        low
        (let ((middle (quotient (+ low high) 2)))
          (if (before? (vector-ref sorted middle))
              (search (1+ middle) high)
              (search low middle))))))

;; The index of the first thing that is not before a value, and that of the
;; first thing after it.
(define (lower-index sorted value less?)
  (count-before sorted (cut less? <> value)))

(define (upper-index sorted value less?)
  (count-before sorted (lambda (thing) (not (less? value thing)))))

;;; Strings

(define (->text value)
  (cond ((string? value) value)
        ((symbol? value) (symbol->string value))
        (else (format #f "~a" value))))

;; Whether a text has nothing but spaces.
(define (blank? text)
  (string-every char-whitespace? text))

;; Returns a text of the same length that a regular expression can search in
;; any locale: other letters than those of ASCII become x, and other signs a
;; full stop.
(define (->ascii text)
  (string-map (lambda (character)
                (cond ((char<? character #\delete) character)
                      ((char-alphabetic? character) #\x)
                      (else #\.)))
              text))

;; Returns a text with other in the place of each character that fits.
(define (replace-characters text fits? other)
  (string-map (lambda (character) (if (fits? character) other character))
              text))
