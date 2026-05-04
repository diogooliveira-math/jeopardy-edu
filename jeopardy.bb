#!/usr/bin/env bb
;; name: jeopardy
;; description: Servidor HTTP para o Jeopardy do professor — multi-turma, liga, sessões
;; usage: bb jeopardy.bb [--port 7777]

(require '[org.httpkit.server :as srv]
         '[cheshire.core :as json]
         '[clojure.java.io :as io]
         '[clojure.string :as str])

;; ── Config ────────────────────────────────────────────────────────────────

(def port
  (let [args *command-line-args*
        idx  (.indexOf (vec args) "--port")]
    (if (>= idx 0) (Integer/parseInt (nth args (inc idx))) 7777)))

(def base-dir (.getAbsolutePath (io/file ".")))
(def data-path  (str base-dir "/jeopardy-data.json"))
(def graph-path (str base-dir "/output/graph.json"))
(def questions-dir (str base-dir "/questions"))

;; ── Persistência ──────────────────────────────────────────────────────────

(defn load-data []
  (if (.exists (io/file data-path))
    (json/parse-string (slurp data-path) true)
    {:turmas {}}))

(defn save-data! [data]
  (spit data-path (json/generate-string data {:pretty true})))

(def state (atom (load-data)))

(defn persist! []
  (save-data! (dissoc @state :active-game)))

;; ── Parser de questões .org ────────────────────────────────────────────────
;; Formato esperado:
;;   * Nome do Desafio
;;   ** Categoria
;;   *** 100
;;   Pista: texto da pista
;;   Resposta: texto da resposta
;;   Conceito: id_conceito   (opcional — liga ao knowledge-graph)

(defn parse-question-block [lines]
  (let [get-field (fn [prefix lines]
                    (some #(when (str/starts-with? (str/lower-case %) (str/lower-case prefix))
                             (str/trim (subs % (count prefix))))
                          lines))]
    {:clue    (get-field "Pista:" lines)
     :answer  (get-field "Resposta:" lines)
     :concept (get-field "Conceito:" lines)}))

(defn parse-org-questions [content]
  (let [lines   (str/split-lines content)
        questions (atom [])
        cur-cat   (atom nil)
        cur-pts   (atom nil)
        cur-lines (atom [])]
    (doseq [line lines]
      (cond
        ;; nível 2: categoria
        (re-matches #"^\*\* .+" line)
        (do ;; FLUSH do bloco anterior antes de mudar de categoria
            (when (and @cur-pts (seq @cur-lines))
              (let [q (parse-question-block @cur-lines)]
                (when (:clue q)
                  (swap! questions conj
                         (assoc q
                                :id       (str (str/lower-case (str/replace (or @cur-cat "x") #"\s+" "_")) "_" @cur-pts)
                                :category @cur-cat
                                :points   (Integer/parseInt @cur-pts))))))
            (reset! cur-cat (str/trim (subs line 3)))
            (reset! cur-pts nil)
            (reset! cur-lines []))
        ;; nível 3: pontuação
        (re-matches #"^\*\*\* \d+" line)
        (do (when (and @cur-pts (seq @cur-lines))
              (let [q (parse-question-block @cur-lines)]
                (when (:clue q)
                  (swap! questions conj
                         (assoc q
                                :id       (str (str/lower-case (str/replace (or @cur-cat "x") #"\s+" "_")) "_" @cur-pts)
                                :category @cur-cat
                                :points   (Integer/parseInt @cur-pts))))))
            (reset! cur-pts (str/trim (subs line 4)))
            (reset! cur-lines []))
        ;; conteúdo
        :else
        (when @cur-pts
          (swap! cur-lines conj line))))
    ;; flush último bloco
    (when (and @cur-pts (seq @cur-lines))
      (let [q (parse-question-block @cur-lines)]
        (when (:clue q)
          (swap! questions conj
                 (assoc q
                        :id       (str (str/lower-case (str/replace (or @cur-cat "x") #"\s+" "_")) "_" @cur-pts)
                        :category @cur-cat
                        :points   (Integer/parseInt @cur-pts))))))
    @questions))

(defn list-question-sets []
  (when (.exists (io/file questions-dir))
    (->> (.listFiles (io/file questions-dir))
         (filter #(str/ends-with? (.getName %) ".org"))
         (map #(let [name (str/replace (.getName %) ".org" "")]
                 {:id name :label (str/replace name "_" " ")})))))

(defn load-question-set [id]
  (let [f (io/file (str questions-dir "/" id ".org"))]
    (when (.exists f)
      (parse-org-questions (slurp f)))))

;; ── Knowledge-graph ───────────────────────────────────────────────────────

(defn load-graph []
  (try (json/parse-string (slurp graph-path) true)
       (catch Exception _ {:nodes [] :edges []})))

(defn node-by-id [graph id]
  (let [id-str (if (keyword? id) (name id) (str id))]
    (first (filter #(= (:id %) id-str) (:nodes graph)))))

;; ── Lógica do jogo ────────────────────────────────────────────────────────

(defn new-game [questions]
  {:questions questions
   :revealed  #{}
   :scores    {}})

(defn active-game [] (:active-game @state))

;; ── Helpers JSON ──────────────────────────────────────────────────────────

(defn log-sep [] (println (str "\n" (apply str (repeat 70 "─")))))
(defn log-info [& msgs] (println (str "ℹ️  " (str/join " " msgs))))
(defn log-action [& msgs] (println (str "▶️  " (str/join " " msgs))))
(defn log-question [category pts clue answer]
  (log-sep)
  (println (str "❓ PERGUNTA ABERTA"))
  (println (str "   Categoria: " category))
  (println (str "   Pontos: " pts))
  (println (str "   Pista: " clue))
  (println (str "\n   ✅ RESPOSTA: " answer))
  (log-sep))
(defn log-score [equipa pts total]
  (println (str "🎯 " equipa " ganhou " (if (pos? pts) (str "+" pts) pts) " pts → Total: " total)))

(defn json-ok [body]
  {:status  200
   :headers {"Content-Type"                "application/json; charset=utf-8"
             "Access-Control-Allow-Origin" "*"}
   :body    (json/generate-string body)})

(defn json-err [msg & [status]]
  {:status  (or status 400)
   :headers {"Content-Type"                "application/json; charset=utf-8"
             "Access-Control-Allow-Origin" "*"}
   :body    (json/generate-string {:error msg})})

(defn body->map [req]
  (try (json/parse-string (slurp (:body req)) true)
       (catch Exception _ {})))

;; ── Handlers: gestão de turmas ────────────────────────────────────────────

(defn handle-list-turmas [_]
  (json-ok {:turmas (keys (:turmas @state))}))

(defn handle-create-turma [req]
  (let [{:keys [turma]} (body->map req)]
    (if (str/blank? turma)
      (json-err "turma em branco")
      (do (swap! state assoc-in [:turmas (keyword turma)]
                 {:equipas {} :sessoes [] :liga {}})
          (persist!)
          (json-ok {:ok true :turma turma})))))

(defn handle-get-turma [req]
  (let [turma (keyword (get-in req [:params :turma]))]
    (if-let [t (get-in @state [:turmas turma])]
      (json-ok (assoc t :turma (name turma)))
      (json-err "turma não encontrada" 404))))

;; ── Handlers: equipas ─────────────────────────────────────────────────────

(defn handle-save-equipa [req]
  (let [turma  (keyword (get-in req [:params :turma]))
        {:keys [nome membros]} (body->map req)]
    (if (str/blank? nome)
      (json-err "nome em branco")
      (do (swap! state assoc-in [:turmas turma :equipas (keyword nome)]
                 {:membros (or membros []) :cor nil})
          (persist!)
          (json-ok {:ok true})))))

(defn handle-delete-equipa [req]
  (let [turma  (keyword (get-in req [:params :turma]))
        equipa (keyword (get-in req [:params :equipa]))]
    (swap! state update-in [:turmas turma :equipas] dissoc equipa)
    (persist!)
    (json-ok {:ok true})))

;; ── Handlers: jogo ────────────────────────────────────────────────────────

(defn handle-list-sets [_]
  (json-ok {:sets (or (list-question-sets) [])}))

(defn handle-start-game [req]
  (let [{:keys [turma set-id]} (body->map req)
        questions (or (load-question-set set-id) [])]
    (if (empty? questions)
      (json-err "conjunto de questões não encontrado ou vazio")
      (let [turma-kw (keyword turma)
            equipas  (keys (get-in @state [:turmas turma-kw :equipas]))
            game     (assoc (new-game questions)
                            :turma   turma
                            :set-id  set-id
                            :scores  (into {} (map (fn [e] [e 0]) equipas)))]
        (log-sep)
        (log-action "NOVO JOGO INICIADO")
        (log-info "Turma:" turma)
        (log-info "Conjunto:" set-id)
        (log-info "Questões:" (count questions))
        (log-info "Equipas:" (str/join ", " (map name equipas)))
        (log-sep)
        (swap! state assoc :active-game game)
        (json-ok {:ok true :questions (count questions) :equipas (map name equipas)})))))

(defn handle-game-state [_]
  (if-let [g (active-game)]
    (json-ok {:questions (map #(dissoc % :answer :concept) (:questions g))
              :revealed  (vec (:revealed g))
              :scores    (into {} (map (fn [[k v]] [(name k) v]) (:scores g)))
              :turma     (:turma g)
              :set-id    (:set-id g)})
    (json-ok {:active false})))

(defn handle-reveal [req]
  (let [g (active-game)]
    (if-not g
      (json-err "nenhum jogo activo")
      (let [{:keys [id]} (body->map req)
            q (first (filter #(= (:id %) id) (:questions g)))]
        (if-not q
          (json-err "questão não encontrada" 404)
          (do 
              ;; Log da pergunta e resposta para o professor
              (log-question (:category q) (:points q) (:clue q) (:answer q))
              (swap! state update-in [:active-game :revealed] conj id)
              (let [graph (load-graph)
                    node  (when (:concept q) (node-by-id graph (:concept q)))]
                (json-ok {:answer  (:answer q)
                          :concept (when node {:label (:label node)
                                               :text  (:text node)})}))))))))

(defn handle-score [req]
  (if-not (active-game)
    (json-err "nenhum jogo activo")
    (let [{:keys [equipa points]} (body->map req)
          eq-kw (keyword equipa)]
      (swap! state update-in [:active-game :scores eq-kw] (fnil + 0) points)
      (let [new-total (get-in @state [:active-game :scores eq-kw])]
        (log-score equipa points new-total)
        (json-ok {:scores (into {} (map (fn [[k v]] [(name k) v])
                                        (get-in @state [:active-game :scores])))})))))


(defn handle-end-game [req]
  (if-let [g (active-game)]
    (let [turma-kw (keyword (:turma g))
          scores   (:scores g)
          date     (str (java.time.LocalDate/now))
          sessao   {:data    date
                    :set-id  (:set-id g)
                    :scores  (into {} (map (fn [[k v]] [(name k) v]) scores))}]
      ;; Guardar sessão
      (swap! state update-in [:turmas turma-kw :sessoes] (fnil conj []) sessao)
      ;; Actualizar liga (total acumulado)
      (doseq [[equipa pts] scores]
        (swap! state update-in [:turmas turma-kw :liga equipa] (fnil + 0) pts))
      (swap! state dissoc :active-game)
      (persist!)
      
      ;; Log do fim do jogo
      (log-sep)
      (log-action "JOGO TERMINADO")
      (log-info "Turma:" (:turma g))
      (println "\n📊 RESULTADOS FINAIS:")
      (let [sorted (sort-by (fn [[_ pts]] (- pts)) scores)]
        (doseq [[eq pts] sorted]
          (println (str "   " (name eq) ": " pts " pts"))))
      (println "\n🏆 LIGA ATUALIZADA:")
      (let [liga (get-in @state [:turmas turma-kw :liga])
            sorted-liga (sort-by (fn [[_ pts]] (- pts)) liga)]
        (doseq [[eq pts] sorted-liga]
          (println (str "   " (name eq) ": " pts " pts (total)"))))
      (log-sep)
      
      (json-ok {:sessao sessao
                :liga   (into {} (map (fn [[k v]] [(name k) v])
                                      (get-in @state [:turmas turma-kw :liga])))}))
    (json-err "nenhum jogo activo")))

(defn handle-reset-game [_]
  (swap! state dissoc :active-game)
  (json-ok {:ok true}))

(defn handle-liga [req]
  (let [turma-kw (keyword (get-in req [:params :turma]))]
    (if-let [t (get-in @state [:turmas turma-kw])]
      (json-ok {:liga    (into {} (map (fn [[k v]] [(name k) v]) (:liga t)))
                :sessoes (:sessoes t)
                :equipas (into {} (map (fn [[k v]] [(name k) v]) (:equipas t)))})
      (json-err "turma não encontrada" 404))))

(defn handle-index [_]
  {:status  200
   :headers {"Content-Type" "text/html; charset=utf-8"}
   :body    (slurp (str base-dir "/jeopardy.html"))})

;; ── Router ────────────────────────────────────────────────────────────────

(defn parse-params [uri]
  ;; extrai :turma e :equipa de URIs como /api/turmas/11M/equipas/GrupoA
  (let [parts (str/split uri #"/")]
    (cond-> {}
      (> (count parts) 3) (assoc :turma  (nth parts 3 nil))
      (> (count parts) 5) (assoc :equipa (nth parts 5 nil)))))

(defn router [req]
  (let [method (:request-method req)
        uri    (:uri req)
        req    (assoc req :params (parse-params uri))]
    (cond
      ;; Index
      (or (= uri "/") (= uri "/index.html"))                     (handle-index req)

      ;; Turmas
      (and (= method :get)  (= uri "/api/turmas"))               (handle-list-turmas req)
      (and (= method :post) (= uri "/api/turmas"))               (handle-create-turma req)
      (and (= method :get)  (re-matches #"/api/turmas/[^/]+" uri))  (handle-get-turma req)

      ;; Equipas
      (and (= method :post) (re-matches #"/api/turmas/[^/]+/equipas" uri))         (handle-save-equipa req)
      (and (= method :delete) (re-matches #"/api/turmas/[^/]+/equipas/[^/]+" uri)) (handle-delete-equipa req)

      ;; Liga
      (and (= method :get) (re-matches #"/api/turmas/[^/]+/liga" uri)) (handle-liga req)

      ;; Jogo
      (and (= method :get)  (= uri "/api/sets"))                 (handle-list-sets req)
      (and (= method :post) (= uri "/api/game/start"))           (handle-start-game req)
      (and (= method :get)  (= uri "/api/game/state"))           (handle-game-state req)
      (and (= method :post) (= uri "/api/game/reveal"))          (handle-reveal req)
      (and (= method :post) (= uri "/api/game/score"))           (handle-score req)
      (and (= method :post) (= uri "/api/game/end"))             (handle-end-game req)
      (and (= method :post) (= uri "/api/game/reset"))           (handle-reset-game req)

      :else {:status 404 :headers {"Content-Type" "text/plain"} :body "not found"})))

;; ── Main ──────────────────────────────────────────────────────────────────

(println (str "Jeopardy server a arrancar na porta " port "..."))
(println (str "Abre no browser Windows: http://localhost:" port))
(println "Ctrl+C para parar.")

(srv/run-server router {:port port})
@(promise)
