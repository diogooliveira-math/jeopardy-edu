# Issues Descobertos - Jeopardy System

## 🔴 Críticos

### #1 - Validação de Equipas Inexistentes
**Data:** 2026-05-04  
**Componente:** `/api/game/score`

**Descrição:**  
O endpoint aceita qualquer nome de equipa, mesmo que não exista na turma. Equipas fantasma são persistidas na liga.

**Reprodução:**
```bash
curl -X POST http://localhost:7777/api/game/score \
  -H "Content-Type: application/json" \
  -d '{"equipa":"EQUIPA_FANTASMA","points":999}'
```

**Impacto:**  
- Polui dados da liga permanentemente
- Dificulta leitura de resultados

**Correção Sugerida:**
```clojure
(defn handle-score [req]
  (if-not (active-game)
    (json-err "nenhum jogo activo")
    (let [{:keys [equipa points]} (body->map req)
          eq-kw (keyword equipa)
          turma-kw (keyword (:turma (active-game)))
          equipas-validas (set (keys (get-in @state [:turmas turma-kw :equipas])))]
      (if-not (contains? equipas-validas eq-kw)
        (json-err "equipa não encontrada nesta turma")
        ;; ... continuar com lógica normal
        ))))
```

---

## ⚠️ Comportamentos Questionáveis

### #2 - Pontos Negativos Permitidos
**Data:** 2026-05-04  
**Componente:** `/api/game/score`

**Descrição:**  
Sistema aceita valores negativos em `points` sem validação.

**Decisão Necessária:**  
- Se for feature intencional (penalidades): documentar
- Se não: adicionar validação `(when (neg? points) (json-err ...))`

---

### #3 - Scores Desvinculados de Perguntas
**Data:** 2026-05-04  
**Componente:** `/api/game/score`

**Descrição:**  
Permite atribuir pontos sem ter revelado nenhuma pergunta. Não há tracking de qual pergunta gerou os pontos.

**Impacto:**  
- Impossível análise posterior (quais perguntas mais difíceis?)
- Professor pode dar pontos bónus arbitrários

**Decisão Necessária:**  
Definir se é intencional ou adicionar tracking pergunta→pontos.

---

---

## 🖥️ Terminal/Logging

### #4 - Equipas Fantasma Aparecem na Liga do Terminal
**Data:** 2026-05-04  
**Componente:** Logging de fim de jogo  
**Severidade:** MÉDIA (visual)

**Descrição:**  
Consequência do bug #1. Equipas inválidas adicionadas aos scores aparecem
no terminal do professor ao mostrar a liga atualizada.

**Impacto:**  
- Confunde o professor visualmente
- Polui a exibição da liga

**Correção:**  
Será resolvido automaticamente ao corrigir #1, ou filtrar no logging:
```clojure
(let [equipas-validas (set (keys (get-in @state [:turmas turma-kw :equipas])))
      liga-filtrada (select-keys liga equipas-validas)]
  ...)
```

---

## 📋 Metadata
- **Última atualização:** 2026-05-04 17:00
- **Issues abertos:** 4
- **Issues críticos:** 1
- **Debug reports:** TERMINAL_DEBUG_REPORT.md
