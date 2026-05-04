(ns graph
  (:require [parser :as p]
            [clojure.string :as str]))

(defn build-nodes [concepts]
  (into {} (map (fn [c] [(:id c) c]) concepts)))

(defn build-edges [concepts]
  (let [known-ids (set (map :id concepts))]
    (for [concept concepts
          link    (:links concept)
          :let    [target (keyword (str/lower-case (str/trim link)))]
          :when   (contains? known-ids target)]
      {:from (:id concept)
       :to   target
       :label link})))

(defn build-graph [dir]
  (let [concepts (p/parse-all dir)]
    {:nodes (build-nodes concepts)
     :edges (vec (build-edges concepts))}))

(defn -main [& _]
  (let [graph (build-graph "definitions")]
    (println "=== NODES ===")
    (doseq [[id node] (:nodes graph)]
      (println (str "  " id " -> " (:label node))))
    (println)
    (println "=== EDGES ===")
    (if (empty? (:edges graph))
      (println "  (no edges between known concepts yet)")
      (doseq [edge (:edges graph)]
        (println (str "  " (:from edge) " -> " (:to edge)))))
    (println)
    (println "=== RAW GRAPH ===")
    (println graph)))
