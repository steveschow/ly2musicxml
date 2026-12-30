;;;; The writing stage: makes the <score-partwise> element of a score.

(define-module (scm writing score)
  #:use-module (srfi srfi-1)
  #:use-module (ice-9 receive)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm arranging arrange)
  #:use-module (scm arranging instruments)
  #:use-module (scm writing notes)
  #:use-module (scm writing parts)
  #:use-module (scm writing spans)
  #:export (score-element))

;; Returns an element with a text, or #f when the text is #f or empty.
(define (text-element name text)
  (and text (not (string-null? text)) (list name text)))

;;; =======================================================================
;;; Titles and layout
;;; =======================================================================

;; Fields of \header that MusicXML has no element for.
(define other-titles '(dedication subtitle subsubtitle instrument meter))

;; The titles that a <credit> shows, a line for each, and the standard type of
;; each, or #f.  Those in a row of several fields share one <credit>, so that
;; they cannot be printed on top of each other.
(define title-row '((title . "title")))
(define subtitles
  '((subtitle . "subtitle") (subsubtitle . #f) (instrument . #f)))
(define left-titles
  '((poet . "lyricist") (lyricist . "lyricist") (meter . #f) (piece . #f)))
(define right-titles
  '((composer . "composer") (arranger . "arranger") (opus . #f)))
(define copyright-row '((copyright . "rights")))

;; The page and the staff height, in millimeters, of a file that does not state
;; them: A4.
(define usual-page (make-page-size 210 297 10 10 10 10))
(define usual-height 7)

;; The distance between two lines of titles, in tenths.
(define title-line 50)

;; Returns what comes before <identification>.  Titles is an alist with the
;; text of each field.
(define (title-elements titles)
  (define (field name title)
    (text-element name (assq-ref titles title)))
  (define work
    (filter identity
            (list (field 'work-number 'opus) (field 'work-title 'title))))
  (list (and (pair? work) `(work ,work))
        (field 'movement-title 'piece)))

;; Returns the element that says whether the file has all of something: of an
;; element, or of the one with a value of an attribute.  Option is the value of
;; the option for it.
(define* (supports-element option element #:optional (attribute #f) (value #f))
  `(supports (@ (element ,element)
                (type ,(if (eq? option 'all) "yes" "no"))
                (attribute ,attribute) (value ,value))))

;; Returns the <identification>.  Software is the name and version of LilyPond.
(define (identification-element titles software options)
  (define (option name)
    (assq-ref options name))
  (define (creator type field)
    (define text (assq-ref titles field))
    (and text `(creator (@ (type ,type)) ,text)))
  (define others
    (filter-map (lambda (name)
                  (define text (assq-ref titles name))
                  (and text `(miscellaneous-field (@ (name ,name)) ,text)))
                other-titles))
  `(identification
    ,(creator "composer" 'composer)
    ,(creator "arranger" 'arranger)
    ,(creator "lyricist" 'poet)
    ,(and (not (equal? (assq-ref titles 'lyricist) (assq-ref titles 'poet)))
          (creator "lyricist" 'lyricist))
    ,(text-element 'rights (assq-ref titles 'copyright))
    (encoding
     (software ,software)
     ,(supports-element (option 'musicxmlBeams) "beam")
     ,(supports-element (option 'musicxmlStems) "stem")
     ,(supports-element (option 'musicxmlLineBreaks) "print" "new-system"
                        "yes")
     ,(supports-element (option 'musicxmlPageBreaks) "print" "new-page"
                        "yes"))
    ,(and (pair? others) `(miscellaneous ,others))))

;; Returns a number with so many digits after its point at most.
(define (rounded value digits)
  (define scale (expt 10 digits))
  (/ (round (* scale (inexact->exact value))) scale))

;; Returns the staff height and the page size that the options want in the file,
;; as two values.  Each is #f when the file does not state it.
(define (stated-sizes score options)
  (define height (score-staff-height score))
  (define page
    (and (assq-ref options 'musicxmlPageSize) (score-page-size score)))
  (if (and height (or page (assq-ref options 'musicxmlStaffSize)))
      (values height page)
      (values #f #f)))

;; Returns the <defaults>, or #f.  The staff height is 40 tenths, the unit of
;; all other lengths.  Height and page are the results of stated-sizes.
(define (defaults-element height page)
  ;; Returns the element for a length in millimeters.
  (define (tenths name value)
    (list name (rounded (/ (* 40 value) height) 2)))
  (and height
       `(defaults
          (scaling (millimeters ,(rounded height 4)) (tenths 40))
          ,(and page
                `(page-layout
                  ,(tenths 'page-height (page-size-height page))
                  ,(tenths 'page-width (page-size-width page))
                  (page-margins
                   (@ (type "both"))
                   ,(tenths 'left-margin (page-size-left page))
                   ,(tenths 'right-margin (page-size-right page))
                   ,(tenths 'top-margin (page-size-top page))
                   ,(tenths 'bottom-margin (page-size-bottom page))))))))

;; Returns the fields of a row of titles that have a text to show.
(define (shown-fields titles row)
  (define (text field)
    (assq-ref titles field))
  (filter (lambda (entry)
            (define field (car entry))
            (and (text field)
                 (not (string-null? (text field)))
                 (not (and (eq? field 'lyricist)
                           (equal? (text field) (text 'poet))))))
          row))

;; Returns the <credit> elements: the titles with their places on the page.
;; Stated-height and stated-page are the results of stated-sizes.
(define (credit-elements titles stated-height stated-page)
  (define height (or stated-height usual-height))
  (define page (or stated-page usual-page))
  (define right (- (page-size-width page) (page-size-right page)))
  (define middle (/ (+ (page-size-left page) right) 2))
  (define line-height (/ (* title-line height) 40))
  (define (tenths value)
    (rounded (/ (* 40 value) height) 2))
  ;; Returns the <credit> for a row of titles, or #f without any.  X and y are
  ;; its place in millimeters, from the bottom left of the page.
  (define (credit row x y justify valign)
    (define shown (shown-fields titles row))
    (and (pair? shown)
         `(credit
           (@ (page 1))
           ,(map (lambda (type) `(credit-type ,type))
                 (delete-duplicates (filter-map cdr shown)))
           (credit-words
            (@ (default-x ,(tenths x)) (default-y ,(tenths y))
               (justify ,justify) (valign ,valign))
            ,(string-join (map (lambda (entry) (assq-ref titles (car entry)))
                               shown)
                          "\n")))))
  ;; Returns the height of a row of titles in millimeters.
  (define (row-height row)
    (* line-height (length (shown-fields titles row))))
  (define title-y (- (page-size-height page) (page-size-top page)))
  (define subtitle-y (- title-y (row-height title-row)))
  (define side-y (- subtitle-y (row-height subtitles)))
  (list (credit title-row middle title-y "center" "top")
        (credit subtitles middle subtitle-y "center" "top")
        (credit left-titles (page-size-left page) side-y "left" "top")
        (credit right-titles right side-y "right" "top")
        (credit copyright-row middle (page-size-bottom page) "center"
                "bottom")))

;;; =======================================================================
;;; The list of parts
;;; =======================================================================

;; Whether the instruments of a part are listed: a single one that has no name
;; or sound of its own is the part itself.
(define (listed? arranged)
  (define instruments (arranged-part-instruments arranged))
  (or (several-instruments? instruments)
      (part-ensemble (arranged-part-part arranged))
      (any (lambda (instrument)
             (or (instrument-name instrument)
                 (instrument-export-name instrument)
                 (instrument-sound instrument)))
           (instruments-written instruments))))

;; Returns the <score-instrument> for an instrument.  Id is its ID.
(define (score-instrument part instruments instrument id)
  (define name
    (or (instrument-export-name instrument)
        (and (or (several-instruments? instruments)
                 (instrument-drum instrument))
             (instrument-name instrument))
        (part-name part)))
  (define sound (instrument-sound instrument))
  `(score-instrument (@ (id ,id))
                     (instrument-name ,name)
                     ,(and sound `(instrument-sound ,sound))
                     ,(and (part-ensemble part) '(ensemble))))

;; Returns the <midi-instrument> for an instrument, or #f.  The program is that
;; of General MIDI, and drums are on channel 10.  MusicXML counts these numbers
;; from 1.
(define (midi-instrument instrument id)
  (define key (instrument-key instrument))
  (define program (instrument-program instrument))
  (define drum? (instrument-drum instrument))
  (and (or key program drum?)
       `(midi-instrument (@ (id ,id))
                         ,(and drum? '(midi-channel 10))
                         ,(and program `(midi-program ,(1+ program)))
                         ,(and key `(midi-unpitched ,(1+ key))))))

;; Returns the <score-part> for an arranged-part.  Id is its ID.
(define (score-part arranged id)
  (define part (arranged-part-part arranged))
  (define instruments (arranged-part-instruments arranged))
  (define written (instruments-written instruments))
  (define ids
    (map (cut instrument-id id <>) (iota (length written) 1)))
  `(score-part (@ (id ,id))
               (part-name ,(part-name part))
               ,(text-element 'part-abbreviation (part-short-name part))
               ,(and (listed? arranged)
                     (append (map (cut score-instrument part instruments <> <>)
                                  written ids)
                             (map midi-instrument written ids)))))

(define (group-start group number)
  `(part-group (@ (type "start") (number ,number))
               ,(text-element 'group-name (group-name group))
               ,(text-element 'group-abbreviation (group-short-name group))
               (group-symbol ,(group-sign group))
               (group-barline ,(if (group-bar-lines group) "yes" "no"))))

(define (group-stop group number)
  `(part-group (@ (type "stop") (number ,number))))

;; Returns the ID of a part.  Index is its place, from 0.
(define (part-id index)
  (format #f "P~a" (1+ index)))

;; Returns the <part-list>.  A group that starts inside another ends before it.
(define (part-list parts groups)
  ;; Returns an element for each group that has the index at an end.
  (define (group-elements make-element end index)
    (enumerate (lambda (number group)
                 (and (= (end group) index) (make-element group number)))
               groups 1))
  `(part-list
    ,(enumerate
      (lambda (index part)
        (list (group-elements group-start group-first index)
              (score-part part (part-id index))
              (reverse (group-elements group-stop group-last index))))
      parts)))

;;; =======================================================================
;;; The score
;;; =======================================================================

;; Returns the <score-partwise> for an arranged-score.  Software is the name
;; and version of LilyPond, and options an alist with the value of each option.
(define (score-element arranged software options warn)
  (define score (arranged-score-score arranged))
  (define parts (arranged-score-parts arranged))
  (define divisions (find-divisions parts))
  (define arpeggios (arpeggio-numbers parts warn))
  (define titles (score-titles score))
  (receive (height page) (stated-sizes score options)
    `(score-partwise
      (@ (version "4.0"))
      ,(title-elements titles)
      ,(identification-element titles software options)
      ,(defaults-element height page)
      ,(credit-elements titles height page)
      ,(part-list parts (score-groups score))
      ,(enumerate (lambda (index part)
                    (part-element part (part-id index) (listed? part)
                                  divisions arpeggios options warn))
                  parts))))
