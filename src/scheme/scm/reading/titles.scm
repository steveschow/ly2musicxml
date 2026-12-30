;;;; Reads the titles of a score.

(define-module (scm reading titles)
  #:use-module (srfi srfi-1)
  #:use-module (scm facts)
  #:use-module (scm reading state)
  #:use-module (scm reading text)
  #:export (read-titles))

;; Returns an alist with the text of each field of \header that is set.
;; Headers has the values of each \header block that holds for the score, first
;; its own, then those of the books around it.  The first block that has a
;; field at all decides.
(define (read-titles state headers)
  (define fields
    (delete-duplicates (append-map (lambda (header) (map car header))
                                   (reverse headers))
                       eq?))
  (define (field-value field)
    (cdr (any (lambda (header) (assq field header)) headers)))
  (filter-map
   (lambda (field)
     (define value (field-value field))
     (define text
       (and (text-value? value)
            (try state "a title is not exported" plain-text (state-warn state)
                 value)))
     (and text (not (string-null? text)) (cons field text)))
   fields))
