;;;; The options of the exporter, with the values that they can have.  Their
;;;; defaults are in report.scm, because a score sets them in LilyPond.

(define-module (scm options)
  #:export (checked-options))

(define kinds '(none written all))
(define flags '(#t #f))

(define allowed
  `((musicxmlBeams . ,kinds)
    (musicxmlStems . ,kinds)
    (musicxmlLineBreaks . ,kinds)
    (musicxmlPageBreaks . ,kinds)
    (musicxmlPageSize . ,flags)
    (musicxmlStaffSize . ,flags)))

;; Returns an alist with the value of each option that holds for a score.
;; Options has for each a list of its name, the value that the score has set,
;; and the default.  Warn gets a text for a value that an option cannot have.
(define (checked-options options warn)
  (map (lambda (option)
         (let ((name (car option)) (value (cadr option)))
           (cons name
                 (if (memq value (assq-ref allowed name))
                     value
                     (begin
                       (warn (format
                              #f "~a has no value ~a; its default is used"
                              name value))
                       (caddr option))))))
       options))
