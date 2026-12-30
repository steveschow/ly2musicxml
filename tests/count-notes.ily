% For the tests in scores/: LilyPond's own count, without the exporter, of the
% total length of the notes in all voices and of the length of the score.
% Grace notes and notes without a pitch do not count.

#(define counted-length 0)

#(define (note-counter voice)
   (make-engraver
    (listeners
     ((note-event engraver event)
      (if (and (ly:pitch? (ly:event-property event 'pitch))
               (zero? (ly:moment-grace (ly:context-current-moment voice))))
          (set! counted-length
                (+ counted-length
                   (ly:moment-main (ly:event-property event 'length)))))))))

#(define (count-printer score)
   (make-engraver
    ((finalize engraver)
     (format #t "notes ~a score ~a\n"
             (exact->inexact counted-length)
             (exact->inexact
              (ly:moment-main (ly:context-current-moment score)))))))

\layout {
  \context { \Voice \consists #note-counter }
  \context { \TabVoice \consists #note-counter }
  \context { \Score \consists #count-printer }
}
