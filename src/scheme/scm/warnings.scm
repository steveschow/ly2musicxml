;;;; Collects the warnings of the exporter.

(define-module (scm warnings)
  #:use-module (srfi srfi-1)
  #:export (make-warner attempt catch-error with-place warn-of-error
            place-text error-text))

;; Returns a procedure that gives each warning once.  Write gets the text of
;; each.  One is made for each score.
(define (make-warner write)
  (define given (make-hash-table))
  (lambda (text)
    (if (not (hash-ref given text))
        (begin
          (hash-set! given text #t)
          (write (string-join (string-split text #\newline) " "))))))

(define (error-text key arguments)
  (if (and (>= (length arguments) 3) (string? (second arguments))
           (list? (third arguments)))
      (apply format #f (second arguments) (third arguments))
      (format #f "~a ~s" key arguments)))

;; Returns a place in the score for a warning, such as " at bar 2 of part 1".
;; Bar is its number, or #f, and part is the name of the part as it must stand
;; there, or #f.
(define (place-text bar part)
  (string-append (if bar (format #f " at bar ~a" bar) "")
                 (if part (format #f " of ~a" part) "")))

;; Gives the warning for an error in the exporter.  Failure is what is left
;; out, as the start of the warning; text is what has gone wrong; and place is
;; where in the score, as place-text returns it.
(define (warn-of-error warn failure text place)
  (warn (format #f "~a, because of an error in the exporter~a: ~a"
                failure place text)))

;; Calls process.  An error in it goes to handle, which gets its key and its
;; arguments.  To find the place of an error in this code, set the environment
;; variable MUSICXML_DEBUG: then nothing catches it.
(define (catch-error process handle)
  (if (getenv "MUSICXML_DEBUG")
      (process)
      (catch #t process handle)))

;; Calls process.  An error in it gets a place in the score, for attempt.
(define (with-place place process)
  (catch-error process
               (lambda details (throw 'error-at-place place details))))

;; Calls a procedure, so that an error in it leaves out only its result.
;; Returns the result, or #f after an error.
(define (attempt warn failure process . arguments)
  (define (handle key . details)
    (if (eq? key 'error-at-place)
        (warn-of-error warn failure
                       (error-text (car (second details))
                                   (cdr (second details)))
                       (first details))
        (warn-of-error warn failure (error-text key details) ""))
    #f)
  (catch-error (lambda () (apply process arguments)) handle))
