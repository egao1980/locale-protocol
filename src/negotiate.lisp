;;;; Accept-Language negotiation: RFC 4647 Lookup, then basic filtering.

(in-package #:locale-protocol)

(defun %trim (string)
  "STRING without leading and trailing spaces and tabs."
  (string-trim '(#\Space #\Tab) string))

(defun %range-p (range)
  "True for a folded basic language range: * or 1*8ALPHA *(- 1*8alphanum)."
  (or (string= range "*")
      (let ((subtags (%split-on #\- range)))
        (and (%every-between #'%alpha-p (first subtags) 1 8)
             (every (lambda (s) (%every-between #'%alnum-p s 1 8)) (rest subtags))))))

(defun %parse-qvalue (string)
  "The RFC 9110 qvalue STRING in thousandths, or NIL when ill-formed."
  (let ((n (length string)))
    (cond ((or (zerop n) (not (member (char string 0) '(#\0 #\1)))) nil)
          ((= n 1) (if (char= (char string 0) #\1) 1000 0))
          ((or (char/= (char string 1) #\.) (> n 5)
               (notevery #'%digit-p (subseq string 2)))
           nil)
          (t (let ((weight (+ (if (char= (char string 0) #\1) 1000 0)
                              (parse-integer
                               (concatenate 'string (subseq string 2)
                                            (make-string (- 5 n) :initial-element #\0))))))
               (and (<= weight 1000) weight))))))

(defun %parse-range-entry (entry)
  "(range . weight) for one Accept-Language ENTRY, or NIL when ill-formed."
  (destructuring-bind (range &rest parameters) (%split-on #\; entry)
    (let ((range (%ascii-downcase (%trim range))))
      (when (and (%range-p range) (<= (length parameters) 1))
        (let ((weight
                (if parameters
                    (let* ((parameter (first parameters))
                           (equals (position #\= parameter)))
                      (and equals
                           (string= "q" (%ascii-downcase (%trim (subseq parameter 0 equals))))
                           (%parse-qvalue (%trim (subseq parameter (1+ equals))))))
                    1000)))
          (and weight (cons range weight)))))))

(defun %header-ranges (header)
  "The well-formed (range . weight) entries of the Accept-Language HEADER."
  (loop for entry in (%split-on #\, header)
        for range = (%parse-range-entry entry)
        when range collect range))

(defun %truncate-range (range)
  "RANGE without its last subtag, and without a singleton left last; NIL when
nothing is left."
  (let ((dash (position #\- range :from-end t)))
    (when dash
      (let* ((shorter (subseq range 0 dash))
             (dash (position #\- shorter :from-end t)))
        (if (and dash (= (- (length shorter) dash) 2))
            (subseq shorter 0 dash)
            shorter)))))

(defun %lookup (ranges candidates)
  "RFC 4647 3.4 Lookup: the first candidate (tag . locale) that a range or one of
its truncations equals, ranges in order, * skipped."
  (loop for (range) in ranges
        unless (string= range "*")
          do (loop for r = range then (%truncate-range r)
                   while r
                   do (let ((hit (assoc r candidates :test #'string=)))
                        (when hit (return-from %lookup hit))))))

(defun %filter (ranges candidates)
  "RFC 4647 3.3.1 basic filtering: the first candidate a range matches, range
order then candidate order."
  (loop for (range) in ranges
        do (loop for candidate in candidates
                 for tag = (car candidate)
                 when (or (string= range "*")
                          (string= range tag)
                          (and (> (length tag) (length range))
                               (string= range tag :end2 (length range))
                               (char= #\- (char tag (length range)))))
                   do (return-from %filter candidate))))

(defun negotiate-locale (preferences available &key default)
  "The element of AVAILABLE (designators) that best matches PREFERENCES (an
Accept-Language header string or a list of designators), as (LOCALE element);
else (LOCALE DEFAULT) when DEFAULT is non-NIL; else NIL. RFC 4647 Lookup by
descending weight, then basic filtering. Ill-formed header entries are dropped."
  (let* ((candidates (mapcar (lambda (element)
                               (let ((l (locale element)))
                                 (cons (%ascii-downcase (%tag l)) l)))
                             available))
         (ranges (etypecase preferences
                   (string (%header-ranges preferences))
                   (list (mapcar (lambda (p) (cons (%ascii-downcase (locale-tag p)) 1000))
                                 preferences))))
         (ranges (stable-sort (remove 0 ranges :key #'cdr) #'> :key #'cdr))
         (hit (or (%lookup ranges candidates) (%filter ranges candidates))))
    (cond (hit (cdr hit))
          (default (locale default))
          (t nil))))
