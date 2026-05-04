(ns render
  (:require [graph :as g]
            [clojure.string :as str]
            [clojure.java.io :as io]
            [clojure.data.json :as json]))

(defn link->anchor [label]
  (let [id (keyword (str/lower-case (str/trim label)))]
    (str "<a href=\"#" (name id) "\">" label "</a>")))

(defn render-node [node]
  (let [links-html (str/join ", " (map link->anchor (:links node)))]
    (str
     "<section id=\"" (name (:id node)) "\">\n"
     "  <h2>" (:label node) "</h2>\n"
     "  <p>" (:text node) "</p>\n"
     "  <p><strong>Palavras-chave:</strong> " (str/join ", " (:keywords node)) "</p>\n"
     "  <p><strong>Ligações:</strong> " links-html "</p>\n"
     "</section>\n")))

(defn render-html [graph]
  (let [nodes    (vals (:nodes graph))
        sections (str/join "\n" (map render-node nodes))]
    (str
     "<!DOCTYPE html>\n"
     "<html lang=\"pt\">\n"
     "<head>\n"
     "  <meta charset=\"UTF-8\">\n"
     "  <meta name=\"viewport\" content=\"width=device-width, initial-scale=1.0\">\n"
     "  <title>Grafo de Conhecimento — Modelos Discretos</title>\n"
     "  <style>\n"
     "    body { font-family: sans-serif; max-width: 900px; margin: 2rem auto; padding: 0 1rem; background: #fafafa; }\n"
     "    h1 { border-bottom: 2px solid #333; padding-bottom: 0.5rem; }\n"
     "    section { border: 1px solid #ddd; border-radius: 6px; padding: 1rem; margin-bottom: 1.5rem; background: #fff; }\n"
     "    h2 { margin-top: 0; color: #222; }\n"
     "    a { color: #0066cc; }\n"
     "    .keywords { font-size: 0.85rem; color: #666; }\n"
     "    .links { font-size: 0.9rem; }\n"
     "  </style>\n"
     "</head>\n"
     "<body>\n"
     "<h1>Grafo de Conhecimento — Modelos Discretos</h1>\n\n"
     sections
     "</body>\n"
     "</html>\n")))

;; ── JSON export (consumed by Jeopardy back-end) ─────────────────────────────

(defn node->json-map [node]
  {:id       (name (:id node))
   :label    (:label node)
   :keywords (:keywords node)
   :text     (:text node)
   :links    (:links node)})

(defn render-json [graph]
  (let [nodes (map node->json-map (vals (:nodes graph)))
        edges (map (fn [e] {:from (name (:from e))
                             :to   (name (:to e))
                             :label (:label e)})
                   (:edges graph))]
    (json/write-str {:nodes (vec nodes) :edges (vec edges)})))

;; ── Main ─────────────────────────────────────────────────────────────────────

(defn -main [& _]
  (let [graph    (g/build-graph "definitions")
        html     (render-html graph)
        html-out "output/index.html"
        json-out "output/graph.json"]
    (io/make-parents html-out)
    (spit html-out html :encoding "UTF-8")
    (println (str "HTML gerado em: " html-out))
    (spit json-out (render-json graph) :encoding "UTF-8")
    (println (str "JSON gerado em: " json-out))))
