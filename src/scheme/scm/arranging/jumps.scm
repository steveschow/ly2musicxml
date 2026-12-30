;;;; Finds out what the jumps of a score mean for playing.
;;;;
;;;; A jump is a text or a sign: "D.S. al Coda", a segno, "Fine".  MusicXML has
;;;; what it means in the attributes of <sound>, in which each segno and coda
;;;; has a name that the jumps to it repeat.

(define-module (scm arranging jumps)
  #:use-module (ice-9 regex)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm arranging bars)
  #:export (find-jumps plain-jump))

;; What an item means for playing: the attributes of its <sound>, and where
;; that is.  Place is here, before (at the end of the measure before) or the
;; time at which a <sound> of its own takes effect.
(define-object sound attributes place)

;; What the signs of a score mean.  Sounds is a table from an item to its
;; sound, and segnos one from the time of a bar line to the name of its segno.
(define-object jumps sounds segnos)

;; A segno, coda, jump, "Fine" or "To Coda".  Meaning is a key of meanings, or
;; coda-sign for a coda sign without words.  Effect is the time at which it
;; holds.  Leaving is that at which one typed on a note holds when it leads
;; somewhere, or #f for any other.
(define-object jump-sign item meaning text effect leaving)

;;; =======================================================================
;;; Words
;;; =======================================================================
;;;
;;; The texts in which these expressions search have only ASCII, see ->ascii.

;; What comes after a word: anything but a letter.
(define no-letter "([^A-Za-z]|$)")

;; What can follow a word that stands alone: signs, and words in parentheses.
(define no-words "[^A-Za-z(]|\\([^()]*\\)")

;; How the text for each meaning starts.
(define meanings
  (map (lambda (row)
         (cons (car row)
               (make-regexp (string-append "^[ (]*" (cdr row)) regexp/icase)))
       `((dacapo
          . ,(string-append "(d *\\. *c *\\.|(d *\\.? *c|da *capo)" no-letter
                            ")"))
         (dalsegno
          . ,(string-append "(d *\\. *s *\\.|(d *\\.? *s+|dal *segno)"
                            no-letter ")"))
         (fine . ,(string-append "fine(" no-words ")*$"))
         (tocoda . ,(string-append "(last *time *)?to *coda" no-letter))
         (coda . ,(string-append "coda(" no-words "|segno|coda)*$"))
         (segno . ,(string-append "segno(" no-words "|segno|coda)*$")))))

;; Those that lead somewhere.
(define leading '(dacapo dalsegno fine tocoda))

;; A character that is in no pattern, for what is neither a word nor a sign.
(define other-character "\x01")

(define coda-symbols '("coda" "codaSquare"))

;; Returns the text of an item in ASCII, with the names of its signs.
(define (item-text item)
  (define (piece-text piece)
    (define value (piece-value piece))
    (case (piece-kind piece)
      ((words)
       ;; LilyPond writes thin spaces around the number of a sign.
       (->ascii (replace-characters value char-whitespace? #\space)))
      ((symbol)
       (cond ((equal? value "segno") " segno ")
             ((member value coda-symbols) " coda ")
             (else other-character)))
      (else other-character)))
  (string-concatenate (map piece-text (item-ref item 'text))))

;; Returns the first number in a text, or #f.
(define text-number
  (let ((digits (make-regexp "[0-9]+")))
    (lambda (text)
      (let ((found (regexp-exec digits text)))
        (and found (match:substring found))))))

;; Returns how many signs a text names.  "D.S.S." names two, and a sign with a
;; number as many as that.
(define sign-count
  (let ((letters (make-regexp "^[ (]*[Dd] *\\.?(( *[Ss] *\\.)+)"))
        (number (make-regexp "segno +([0-9]+)")))
    (lambda (text)
      (define found-letters (regexp-exec letters text))
      (define found-number (regexp-exec number text))
      (max 1
           (if found-letters
               (string-count (string-upcase (match:substring found-letters 1))
                             #\S)
               1)
           (if found-number
               (string->number (match:substring found-number 1))
               (length (list-matches "segno" (string-downcase text))))))))

;; Returns a text with one space for each run of spaces and line breaks.
(define (single-spaces text)
  (string-concatenate
   (map (lambda (run)
          (if (memv (first run) '(#\space #\newline)) " " (list->string run)))
        (runs (string->list text)
              (lambda (character)
                (->bool (memv character '(#\space #\newline))))))))

;; Returns an item with the words that LilyPond makes for a jump in their usual
;; form.  "e poi la" and the place after it are left out, unless nothing else
;; names a place.
(define (plain-jump item)
  (define separator " e poi la ")
  (define pieces (item-ref item 'text))
  (define words
    (single-spaces
     (string-concatenate
      (map (lambda (piece)
             (cond ((eq? (piece-kind piece) 'words) (piece-value piece))
                   ((equal? (piece-value piece) "segno") " ")
                   (else " Coda ")))
           pieces))))
  (define index (string-contains words separator))
  (define before (if index (substring words 0 index) words))
  (define then?
    (and index
         (< (+ index (string-length separator)) (string-length words))))
  (item-with
   item 'text
   (list (make-piece 'words
                     (string-trim-both
                      (if (and then? (not (string-contains before " al ")))
                          (string-append before " al Coda")
                          before))
                     (piece-styles (first pieces))))))

;;; =======================================================================
;;; Signs
;;; =======================================================================

;; Returns the signs of a score in the order in which they hold.
(define (find-signs score)
  (define staves (append-map part-staves (score-parts score)))
  (define bars (bar-lines staves))
  (define measures (score-measures score))
  ;; Returns when something typed on a note takes effect: at the end of the
  ;; note or of the measure, or at a bar line in it that ends or starts a
  ;; section.  Voice is that of the note, or #f.
  (define (leaving-time item meaning voice)
    (define time (item-time item))
    (define own-chord
      (and voice (eq? meaning 'fine)
           (find (lambda (chord) (= (chord-time chord) time))
                 (reverse (voice-chords voice)))))
    (define end
      (or (find (cut < time <>) (map measure-end measures))
          (measure-end (last measures))))
    (define (section-time bar)
      (and (< time (item-time bar) end)
           (not (member (item-ref bar 'glyph) '("" "|" "!" ";" "'" ",")))
           (item-time bar)))
    (if own-chord
        (chord-end own-chord)
        (or (any section-time bars) end)))
  ;; Returns the sign for a text, or #f.  Typed says that it is typed on a
  ;; note, and does not belong to the score.
  (define (read-item item voice typed?)
    (define text (item-text item))
    (define meaning
      (any (lambda (row) (and (regexp-exec (cdr row) text) (car row)))
           meanings))
    (define leaving (and meaning typed? (leaving-time item meaning voice)))
    (define only-signs?
      (every (lambda (piece) (eq? (piece-kind piece) 'symbol))
             (item-ref item 'text)))
    (and meaning
         (make-jump-sign item
                         (if (and (eq? meaning 'coda) only-signs?)
                             'coda-sign
                             meaning)
                         text
                         (if (and leaving (memq meaning leading))
                             leaving
                             (item-time item))
                         leaving)))
  (define (read-items items voice typed?)
    (filter-map (cut read-item <> voice typed?)
                (items-of items 'words 'rehearsal)))
  (keyed-sort
   (append
    (read-items (score-items score) #f #f)
    (append-map (lambda (staff) (read-items (staff-items staff) #f #t)) staves)
    (append-map (lambda (voice) (read-items (voice-items voice) voice #t))
                (append-map staff-voices staves))
    (filter-map (lambda (bar)
                  (and (string-index (item-ref bar 'glyph) #\S)
                       (make-jump-sign bar 'segno "segno" (item-time bar) #f)))
                bars))
   jump-sign-effect))

;;; =======================================================================
;;; Jumps
;;; =======================================================================

;; Returns an alist with a name for each of some signs: segno, segno2 and so
;; on.  Those at one time have the same.
(define (name-places signs name)
  (define times (delete-duplicates (map jump-sign-effect signs) =))
  (define (sign-name sign)
    (define index (list-index (cut = (jump-sign-effect sign) <>) times))
    (if (zero? index) name (format #f "~a~a" name (1+ index))))
  (map (lambda (sign) (cons sign (sign-name sign))) signs))

;; Returns the jumps of a score.
(define (find-jumps score)
  (define signs (find-signs score))
  (define sounds (make-hash-table))
  (define segnos (make-hash-table))
  (define (having . meanings)
    (filter (lambda (sign) (memq (jump-sign-meaning sign) meanings)) signs))
  (define (names? sign word)
    (string-contains (string-downcase (jump-sign-text sign)) word))
  (define jump-signs (having 'dacapo 'dalsegno))
  (define coda-times (map jump-sign-effect (having 'coda 'coda-sign)))
  ;; The times of the jumps that lead to a coda.  They are those that name one.
  ;; When none does, they are the jumps with a coda sign before and after them
  ;; that do not name "Fine".
  (define to-coda
    (let* ((times (map jump-sign-effect (having 'coda-sign)))
           (between?
            (lambda (jump)
              (define effect (jump-sign-effect jump))
              (and (not (names? jump "fine")) (any (cut < <> effect) times)
                   (any (cut >= <> effect) times))))
           (naming (filter (cut names? <> "coda") jump-signs)))
      (map jump-sign-effect
           (if (pair? naming) naming (filter between? jump-signs)))))
  ;; Whether at a coda sign one goes to the coda, and does not arrive: there is
  ;; a jump to a coda after it, before the next one.
  (define (leaves? sign)
    (define time (jump-sign-effect sign))
    (define following (find (cut > <> time) coda-times))
    (and (eq? (jump-sign-meaning sign) 'coda-sign)
         (not (memv time to-coda))
         (any (lambda (jump)
                (and (> jump time) (or (not following) (<= jump following))))
              to-coda)))
  (define segno-names (name-places (having 'segno) "segno"))
  (define coda-names
    (name-places (remove leaves? (having 'coda 'coda-sign)) "coda"))
  ;; Returns the name of the segno to which a jump leads: the last one before
  ;; it that has the same number of signs, or else the last one.
  (define (segno-for jump)
    (define before
      (reverse (filter (lambda (row)
                         (< (jump-sign-effect (car row))
                            (jump-sign-effect jump)))
                       segno-names)))
    (define count (sign-count (jump-sign-text jump)))
    (define found
      (or (find (lambda (row)
                  (= (sign-count (jump-sign-text (car row))) count))
                before)
          (and (pair? before) (first before))))
    (if found (cdr found) "segno"))
  ;; Returns the name of the coda to which a sign leads: the one with the same
  ;; number, or else the first one after the jump.
  (define (coda-for sign)
    (define effect (jump-sign-effect sign))
    (define number (text-number (jump-sign-text sign)))
    (define jump (or (find (cut >= <> effect) to-coda) effect))
    (define found
      (or (and number
               (find (lambda (row)
                       (equal? (text-number (jump-sign-text (car row)))
                               number))
                     coda-names))
          (find (lambda (row) (>= (jump-sign-effect (car row)) jump))
                coda-names)))
    (if found (cdr found) "coda"))
  ;; Returns the attributes of the <sound> of a sign, or #f.
  (define (attributes sign)
    (define meaning (jump-sign-meaning sign))
    (cond
     ((memq meaning '(dacapo fine)) `((,meaning "yes")))
     ((eq? meaning 'dalsegno) `((dalsegno ,(segno-for sign))))
     ((eq? meaning 'tocoda) `((tocoda ,(coda-for sign))))
     ;; A place counts only when there is a jump at all.
     ((null? jump-signs) #f)
     ((assq sign segno-names)
      => (lambda (row) `((segno ,(cdr row)))))
     ((assq sign coda-names)
      => (lambda (row) `((coda ,(cdr row)))))
     (else `((tocoda ,(coda-for sign))))))
  ;; Keeps what a sign means.
  (define (add-sound! sign)
    (define item (jump-sign-item sign))
    (define own-attributes (attributes sign))
    (cond
     ((not own-attributes))
     ((eq? (item-kind item) 'bar-line)
      (hash-set! segnos (item-time item) (second (first own-attributes))))
     (else
      (hashq-set! sounds item
                  (make-sound own-attributes
                              (if (or (memq (jump-sign-meaning sign) leading)
                                      (leaves? sign))
                                  (or (jump-sign-leaving sign) 'before)
                                  'here))))))
  (for-each add-sound! signs)
  (make-jumps sounds segnos))
