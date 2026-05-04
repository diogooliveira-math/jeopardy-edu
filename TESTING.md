# Testing Strategy - Jeopardy Game System

## Overview

Este documento descreve a estratégia de testes para garantir que novas features não quebram funcionalidades existentes.

## Test Suite

**Localização**: `test-suite.sh`  
**Comando**: `./test-suite.sh` ou `./test-suite.sh --verbose`  
**Pré-requisito**: Servidor deve estar rodando em `http://localhost:7777`

### Cobertura Atual (19 testes, 32 asserções)

#### 1. API Endpoints Básicos
- ✓ GET / retorna HTML
- ✓ POST /api/game/start com dados válidos
- ✓ POST /api/game/start com conjunto inexistente (erro esperado)

#### 2. Fluxo Completo de Jogo
- ✓ GET /api/game/state com jogo ativo
- ✓ POST /api/game/reveal para pergunta válida
- ✓ POST /api/game/reveal para pergunta inexistente (erro esperado)
- ✓ POST /api/game/reveal permite revelar mesma pergunta 2x
- ✓ Pergunta revelada é adicionada ao array `revealed`
- ✓ POST /api/game/score atribui pontos corretamente
- ✓ POST /api/game/score acumula pontos (soma)
- ✓ POST /api/game/score sem jogo ativo (erro esperado)
- ✓ POST /api/game/end termina jogo e retorna liga
- ✓ Jogo desativado após /api/game/end

#### 3. Persistência de Dados
- ✓ GET /api/turmas/:turma/liga retorna dados persistidos
- ✓ GET /api/turmas lista turmas registradas

#### 4. Edge Cases & Validação
- ✓ Revelar pergunta sem jogo ativo (erro esperado)
- ✓ Servidor não crasha com JSON malformado
- ⚠ CORS headers (warning apenas)

## Workflow de Desenvolvimento

### ANTES de adicionar nova feature:

```bash
# 1. Executar suite de testes
./test-suite.sh

# 2. Verificar que TODOS os testes passam
# Se algum teste falhar, investigar e corrigir ANTES de continuar
```

### AO adicionar nova feature:

```bash
# 3. Implementar a feature
# ... editar código ...

# 4. Adicionar testes para a nova feature em test-suite.sh
# Ver seção "Como Adicionar Novos Testes" abaixo

# 5. Executar suite completa novamente
./test-suite.sh

# 6. Verificar que:
#    - Testes antigos continuam passando (regression)
#    - Novos testes passam (feature funciona)
```

### DEPOIS de adicionar feature:

```bash
# 7. Fazer commit incluindo os novos testes
git add test-suite.sh jeopardy.bb jeopardy.html
git commit -m "Feature X: descrição + testes de regressão"
```

## Como Adicionar Novos Testes

### Estrutura de um teste:

```bash
# ────────────────────────────────────────────────────────────────────
# Teste N: Descrição clara
# ────────────────────────────────────────────────────────────────────
log_test "Descrição que aparece no output"
RESPONSE=$(api_post "/endpoint" '{"key":"value"}')  # ou api_get
BODY=$(echo "$RESPONSE" | head -n -1)
STATUS=$(echo "$RESPONSE" | tail -1)

assert_http_ok "$STATUS" "Status 200"
assert_contains "$BODY" '"expected_field"' "Campo esperado presente"
assert_equals "valor_esperado" "$(echo $BODY | jq -r .campo)" "Valor correto"
```

### Helpers disponíveis:

- `log_test "descrição"` — Inicia novo teste
- `log_pass "mensagem"` — Marca asserção como passou
- `log_fail "mensagem" "detalhes"` — Marca asserção como falhou
- `log_warn "mensagem"` — Warning (não falha teste)
- `assert_equals expected actual msg` — Compara valores
- `assert_contains haystack needle msg` — Verifica substring
- `assert_http_ok status msg` — Verifica status 200
- `api_post endpoint json_data` — POST request
- `api_get endpoint` — GET request

### Exemplo completo:

```bash
echo ""
echo "────────────────────────────────────────────────────────────────────"
echo "  CATEGORIA: Nova Feature"
echo "────────────────────────────────────────────────────────────────────"
echo ""

log_test "POST /api/game/select - selecionar pergunta sem revelar"
RESPONSE=$(api_post "/api/game/select" '{"id":"progressão_aritmética_100"}')
BODY=$(echo "$RESPONSE" | head -n -1)
STATUS=$(echo "$RESPONSE" | tail -1)

assert_http_ok "$STATUS" "Status 200"
assert_contains "$BODY" '"ok":true' "Seleção confirmada"
# Importante: NÃO deve conter a resposta
if echo "$BODY" | grep -q '"answer"'; then
    log_fail "Não deve retornar resposta ao frontend" ""
else
    log_pass "Resposta não vazou para frontend"
fi
```

## Testes Específicos para Feature /api/game/select

Quando implementar o endpoint `/api/game/select`, adicionar estes testes:

### 1. Teste básico - selecionar pergunta válida
- Deve retornar status 200
- Deve retornar `{"ok": true}`
- NÃO deve retornar campo `answer`
- Deve fazer log no terminal (verificar manualmente ou via arquivo de log)

### 2. Teste de erro - selecionar sem jogo ativo
- Deve retornar erro com mensagem apropriada

### 3. Teste de erro - selecionar pergunta inexistente
- Deve retornar erro 404 ou mensagem de "questão não encontrada"

### 4. Teste de integração - select seguido de reveal
- Selecionar pergunta (select)
- Verificar que resposta NÃO foi enviada
- Revelar pergunta (reveal)
- Verificar que resposta FOI enviada
- Verificar que ambas operações estão em `revealed`

### 5. Teste de duplicação - select da mesma pergunta 2x
- Deve permitir (não é erro)
- Deve fazer log 2x no terminal

## Debugging de Testes Falhando

### Ver detalhes de falhas:
```bash
./test-suite.sh --verbose
```

### Testar endpoint individual:
```bash
# Start game
curl -X POST http://localhost:7777/api/game/start \
  -H "Content-Type: application/json" \
  -d '{"turma":"11M","set-id":"modelos_discretos_11M"}'

# Test specific endpoint
curl -X POST http://localhost:7777/api/game/reveal \
  -H "Content-Type: application/json" \
  -d '{"id":"progressão_aritmética_100"}'
```

### Verificar estado do servidor:
```bash
curl http://localhost:7777/api/game/state | jq
```

## Manutenção da Suite

### Quando refatorar código:
1. Executar suite ANTES do refactor
2. Fazer refactor
3. Executar suite DEPOIS
4. Garantir que mesmo número de testes passa

### Quando remover feature:
1. Remover código
2. Remover testes correspondentes
3. Atualizar este documento

### Quando encontrar bug via testes:
1. Criar teste que FALHA e reproduz o bug
2. Corrigir o bug
3. Verificar que teste agora PASSA
4. Manter teste (prevenção de regressão)

## Métricas de Qualidade

**Meta**: 100% dos testes passando SEMPRE antes de commit.

**Status atual**:
- ✓ 19 testes
- ✓ 32 asserções
- ✓ 0 falhas
- ⚠ 1 warning (CORS headers)

## Conhecidos Issues (Não Bloqueantes)

1. **CORS headers ausentes**: Warning apenas, funciona em localhost
2. **Validação de equipas**: Ver ISSUES.md #1-#4 (bugs conhecidos documentados)

## Comandos Úteis

```bash
# Executar suite completa
./test-suite.sh

# Executar com detalhes de falhas
./test-suite.sh --verbose

# Ver apenas testes que falharam (se houver)
./test-suite.sh 2>&1 | grep -A2 "✗"

# Contar número de testes
./test-suite.sh 2>&1 | grep "Total de testes"

# Verificar servidor antes de testar
curl -s http://localhost:7777 >/dev/null && echo "OK" || echo "SERVIDOR OFFLINE"
```

## Próximos Passos

- [ ] Adicionar testes para `/api/game/select` (nova feature)
- [ ] Adicionar testes para bugs conhecidos (ISSUES.md #1-#4)
- [ ] Adicionar teste de performance (tempo de resposta)
- [ ] Adicionar teste de concorrência (múltiplos jogos)
- [ ] Adicionar validação de schema JSON (JSON Schema)

---

**Última atualização**: 2026-05-04  
**Mantido por**: Hermes Agent + Diogo F. Oliveira
