;;;; Writes elements as text.
;;;;
;;;; An element is a list, as in SXML: its name, a list with @ and the
;;;; attributes when it has any, and its content, which is either other
;;;; elements or a value.  An example:
;;;;
;;;;   (note (@ (color "#FF0000")) (chord) (duration 4))
;;;;
;;;; A list of elements or attributes stands for what is in it.  What is #f or
;;;; an empty text is left out of the content, and an attribute that is #f too,
;;;; so that an element can have parts that are not always there.  An attribute
;;;; that is #t is written as yes.

(define-module (scm writing xml)
  #:use-module (srfi srfi-1)
  #:export (document-text))

(define declaration
  (string-append
   "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
   "<!DOCTYPE score-partwise PUBLIC "
   "\"-//Recordare//DTD MusicXML 4.0 Partwise//EN\" "
   "\"http://www.musicxml.org/dtds/partwise.dtd\">\n"))

(define escapes
  '((#\& . "&amp;") (#\< . "&lt;") (#\> . "&gt;") (#\" . "&quot;")))

(define (element? content)
  (and (pair? content) (symbol? (car content))))

;; Returns content without lists of elements and without what says nothing.
(define (flatten content)
  (define (add part rest)
    (cond ((or (not part) (null? part) (equal? part "")) rest)
          ((and (pair? part) (not (element? part))) (fold-right add rest part))
          (else (cons part rest))))
  (fold-right add '() content))

;; Whether XML allows a character.
(define (allowed? character)
  (let ((code (char->integer character)))
    (or (memv code '(9 10 13))
        (and (>= code 32) (not (memv code '(#xFFFE #xFFFF)))))))

;; Writes a text, symbol or number.  Numbers that are not whole get a decimal
;; point.
(define (write-value value port)
  (define text
    (cond ((string? value) value)
          ((symbol? value) (symbol->string value))
          ((and (exact? value) (not (integer? value)))
           (number->string (exact->inexact value)))
          (else (number->string value))))
  (define (special? character)
    (or (assv character escapes) (not (allowed? character))))
  (if (string-any special? text)
      (string-for-each
       (lambda (character)
         (if (allowed? character)
             (display (or (assv-ref escapes character) character) port)))
       text)
      (display text port)))

(define (write-attribute attribute port)
  (define value (second attribute))
  (if value
      (begin
        (display " " port)
        (display (first attribute) port)
        (display "=\"" port)
        (write-value (if (eq? value #t) "yes" value) port)
        (display "\"" port))))

;; Writes an element.  Indent has the spaces before it.
(define (write-element element indent port)
  (define name (car element))
  (define attributes?
    (and (pair? (cdr element)) (pair? (cadr element))
         (eq? (caadr element) '@)))
  (define attributes (if attributes? (flatten (cdadr element)) '()))
  (define content
    (flatten (if attributes? (cddr element) (cdr element))))
  (define (write-end)
    (display "</" port)
    (display name port)
    (display ">\n" port))
  (display indent port)
  (display "<" port)
  (display name port)
  (for-each (lambda (attribute) (write-attribute attribute port)) attributes)
  (cond
   ((null? content) (display "/>\n" port))
   ((element? (first content))
    (display ">\n" port)
    (let ((inner (string-append indent "  ")))
      (for-each (lambda (child) (write-element child inner port)) content))
    (display indent port)
    (write-end))
   (else
    (display ">" port)
    (for-each (lambda (value) (write-value value port)) content)
    (write-end))))

;; Returns the text of a file with an element.
(define (document-text root)
  (call-with-output-string
   (lambda (port)
     (display declaration port)
     (write-element root "" port))))
