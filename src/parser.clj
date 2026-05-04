(ns parser
  (:require [clojure.string :as str]
            [clojure.java.io :as io]))

(defn parse-file [file]
  (let [lines (str/split-lines (slurp file :encoding "UTF-8"))
        ;; Split into "header lines" and "text block"
        ;; text: starts a multiline block, everything after it until next key is the text
        get-val   (fn [key lines]
                    (some #(when (str/starts-with? % (str key ": "))
                              (str/trim (subs % (+ 2 (count key)))))
                          lines))
        text-block (->> lines
                        (drop-while #(not (str/starts-with? % "text:")))
                        rest
                        (take-while #(not (str/starts-with? % "links:")))
                        (str/join " ")
                        str/trim)
        split-csv  (fn [s]
                     (when s
                       (mapv str/trim (str/split s #","))))]
    {:id       (keyword (get-val "id" lines))
     :label    (get-val "label" lines)
     :keywords (split-csv (get-val "keywords" lines))
     :text     text-block
     :links    (split-csv (get-val "links" lines))}))

(defn parse-all [dir]
  (let [files (->> (file-seq (io/file dir))
                   (filter #(and (str/ends-with? (.getName %) ".txt")
                                 (not (str/starts-with? (.getName %) "#"))
                                 (not (str/starts-with? (.getName %) ".")))))]
    (mapv parse-file files)))

(defn -main [& _]
  (let [results (parse-all "definitions")]
    (doseq [r results]
      (println r)
      (println))))
