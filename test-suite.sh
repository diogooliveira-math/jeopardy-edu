#!/bin/bash

# ════════════════════════════════════════════════════════════════════
#  JEOPARDY TEST SUITE - Regression & Feature Testing
# ════════════════════════════════════════════════════════════════════
#
# Propósito: Garantir que alterações não quebram funcionalidades existentes
# Uso: ./test-suite.sh [--verbose]
#

set -e  # Exit on error

VERBOSE=false
if [[ "$1" == "--verbose" ]]; then
    VERBOSE=true
fi

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Contadores
TESTS_TOTAL=0
TESTS_PASSED=0
TESTS_FAILED=0

# ────────────────────────────────────────────────────────────────────
# Helpers
# ────────────────────────────────────────────────────────────────────

log_test() {
    TESTS_TOTAL=$((TESTS_TOTAL + 1))
    echo -e "${BLUE}[TEST $TESTS_TOTAL]${NC} $1"
}

log_pass() {
    TESTS_PASSED=$((TESTS_PASSED + 1))
    echo -e "${GREEN}  ✓${NC} $1"
}

log_fail() {
    TESTS_FAILED=$((TESTS_FAILED + 1))
    echo -e "${RED}  ✗${NC} $1"
    if [[ "$VERBOSE" == "true" ]]; then
        echo -e "${YELLOW}    Details: $2${NC}"
    fi
}

log_warn() {
    echo -e "${YELLOW}  ⚠${NC} $1"
}

assert_equals() {
    local expected="$1"
    local actual="$2"
    local msg="$3"
    
    if [[ "$expected" == "$actual" ]]; then
        log_pass "$msg"
        return 0
    else
        log_fail "$msg" "Expected: $expected, Got: $actual"
        return 1
    fi
}

assert_contains() {
    local haystack="$1"
    local needle="$2"
    local msg="$3"
    
    if echo "$haystack" | grep -q "$needle"; then
        log_pass "$msg"
        return 0
    else
        log_fail "$msg" "String not found: $needle"
        return 1
    fi
}

assert_http_ok() {
    local status="$1"
    local msg="$2"
    
    if [[ "$status" == "200" ]]; then
        log_pass "$msg"
        return 0
    else
        log_fail "$msg" "HTTP status: $status"
        return 1
    fi
}

api_post() {
    local endpoint="$1"
    local data="$2"
    curl -s -w "\n%{http_code}" -X POST "http://localhost:7777$endpoint" \
        -H "Content-Type: application/json" \
        -d "$data"
}

api_get() {
    local endpoint="$1"
    curl -s -w "\n%{http_code}" "http://localhost:7777$endpoint"
}

# ────────────────────────────────────────────────────────────────────
# Setup
# ────────────────────────────────────────────────────────────────────

echo "════════════════════════════════════════════════════════════════════"
echo "  JEOPARDY TEST SUITE"
echo "════════════════════════════════════════════════════════════════════"
echo ""

# Verificar se servidor está rodando
log_test "Verificar servidor está online"
if curl -s http://localhost:7777 >/dev/null 2>&1; then
    log_pass "Servidor respondendo"
else
    log_fail "Servidor não está rodando" "Inicie com: bb jeopardy.bb --port 7777"
    echo ""
    echo "ABORTANDO: Servidor não disponível"
    exit 1
fi

echo ""
echo "────────────────────────────────────────────────────────────────────"
echo "  CATEGORIA: API Endpoints Básicos"
echo "────────────────────────────────────────────────────────────────────"
echo ""

# ────────────────────────────────────────────────────────────────────
# Teste 1: GET /
# ────────────────────────────────────────────────────────────────────
log_test "GET / retorna HTML"
RESPONSE=$(api_get "/")
BODY=$(echo "$RESPONSE" | head -n -1)
STATUS=$(echo "$RESPONSE" | tail -1)

assert_http_ok "$STATUS" "Status 200"
assert_contains "$BODY" "<!DOCTYPE html>" "Retorna HTML válido"

# ────────────────────────────────────────────────────────────────────
# Teste 2: POST /api/game/start
# ────────────────────────────────────────────────────────────────────
log_test "POST /api/game/start - iniciar jogo válido"
RESPONSE=$(api_post "/api/game/start" '{"turma":"11M","set-id":"modelos_discretos_11M"}')
BODY=$(echo "$RESPONSE" | head -n -1)
STATUS=$(echo "$RESPONSE" | tail -1)

assert_http_ok "$STATUS" "Status 200"
assert_contains "$BODY" '"ok":true' "Resposta contém ok:true"
assert_contains "$BODY" '"questions":12' "12 questões carregadas"
assert_contains "$BODY" '"equipas"' "Equipas presentes"

# ────────────────────────────────────────────────────────────────────
# Teste 3: POST /api/game/start - conjunto inexistente
# ────────────────────────────────────────────────────────────────────
log_test "POST /api/game/start - conjunto inexistente (deve falhar)"
RESPONSE=$(api_post "/api/game/start" '{"turma":"11M","set-id":"nao_existe"}')
BODY=$(echo "$RESPONSE" | head -n -1)
STATUS=$(echo "$RESPONSE" | tail -1)

# Deve retornar erro
assert_contains "$BODY" "erro" "Retorna mensagem de erro"

echo ""
echo "────────────────────────────────────────────────────────────────────"
echo "  CATEGORIA: Fluxo Completo de Jogo"
echo "────────────────────────────────────────────────────────────────────"
echo ""

# ────────────────────────────────────────────────────────────────────
# Teste 4: GET /api/game/state - com jogo ativo
# ────────────────────────────────────────────────────────────────────
log_test "GET /api/game/state - verificar jogo ativo"
RESPONSE=$(api_get "/api/game/state")
BODY=$(echo "$RESPONSE" | head -n -1)
STATUS=$(echo "$RESPONSE" | tail -1)

assert_http_ok "$STATUS" "Status 200"
assert_contains "$BODY" '"turma":"11M"' "Turma registrada"
assert_contains "$BODY" '"scores"' "Scores inicializados"

# ────────────────────────────────────────────────────────────────────
# Teste 5: POST /api/game/reveal - pergunta válida
# ────────────────────────────────────────────────────────────────────
log_test "POST /api/game/reveal - revelar pergunta válida"
RESPONSE=$(api_post "/api/game/reveal" '{"id":"progressão_aritmética_100"}')
BODY=$(echo "$RESPONSE" | head -n -1)
STATUS=$(echo "$RESPONSE" | tail -1)

assert_http_ok "$STATUS" "Status 200"
assert_contains "$BODY" '"answer"' "Resposta presente"
assert_contains "$BODY" 'razão' "Conteúdo da resposta correto"

# ────────────────────────────────────────────────────────────────────
# Teste 6: POST /api/game/reveal - pergunta inexistente
# ────────────────────────────────────────────────────────────────────
log_test "POST /api/game/reveal - pergunta inexistente (deve falhar)"
RESPONSE=$(api_post "/api/game/reveal" '{"id":"questao_invalida_xyz"}')
BODY=$(echo "$RESPONSE" | head -n -1)

assert_contains "$BODY" "erro" "Retorna erro para pergunta inexistente"

# ────────────────────────────────────────────────────────────────────
# Teste 7: POST /api/game/reveal - mesma pergunta 2x
# ────────────────────────────────────────────────────────────────────
log_test "POST /api/game/reveal - revelar mesma pergunta 2x"
RESPONSE=$(api_post "/api/game/reveal" '{"id":"progressão_aritmética_100"}')
BODY=$(echo "$RESPONSE" | head -n -1)
STATUS=$(echo "$RESPONSE" | tail -1)

# Deve permitir (não é erro)
assert_http_ok "$STATUS" "Permite revelar novamente"

# ────────────────────────────────────────────────────────────────────
# Teste 8: Verificar pergunta foi adicionada a revealed
# ────────────────────────────────────────────────────────────────────
log_test "Verificar pergunta em lista de reveladas"
RESPONSE=$(api_get "/api/game/state")
BODY=$(echo "$RESPONSE" | head -n -1)

assert_contains "$BODY" '"revealed"' "Campo revealed existe"
assert_contains "$BODY" 'progressão_aritmética_100' "Pergunta na lista"

# ────────────────────────────────────────────────────────────────────
# Teste 9: POST /api/game/score - atribuir pontos
# ────────────────────────────────────────────────────────────────────
log_test "POST /api/game/score - atribuir pontos válidos"
RESPONSE=$(api_post "/api/game/score" '{"equipa":"S.D.G.M.A.","points":100}')
BODY=$(echo "$RESPONSE" | head -n -1)
STATUS=$(echo "$RESPONSE" | tail -1)

assert_http_ok "$STATUS" "Status 200"
assert_contains "$BODY" '"S.D.G.M.A.":100' "Pontos atribuídos corretamente"

# ────────────────────────────────────────────────────────────────────
# Teste 10: Atribuir mais pontos (acumular)
# ────────────────────────────────────────────────────────────────────
log_test "POST /api/game/score - acumular pontos"
api_post "/api/game/score" '{"equipa":"S.D.G.M.A.","points":50}' >/dev/null
RESPONSE=$(api_get "/api/game/state")
BODY=$(echo "$RESPONSE" | head -n -1)

assert_contains "$BODY" '"S.D.G.M.A.":150' "Pontos acumulados (100+50=150)"

# ────────────────────────────────────────────────────────────────────
# Teste 11: POST /api/game/score - sem jogo ativo
# ────────────────────────────────────────────────────────────────────
# Primeiro terminar o jogo
api_post "/api/game/end" '{}' >/dev/null

log_test "POST /api/game/score - sem jogo ativo (deve falhar)"
RESPONSE=$(api_post "/api/game/score" '{"equipa":"S.D.G.M.A.","points":100}')
BODY=$(echo "$RESPONSE" | head -n -1)

assert_contains "$BODY" "erro" "Retorna erro quando não há jogo"

# ────────────────────────────────────────────────────────────────────
# Teste 12: POST /api/game/end - terminar jogo
# ────────────────────────────────────────────────────────────────────
# Reiniciar jogo para testar o end
api_post "/api/game/start" '{"turma":"11M","set-id":"modelos_discretos_11M"}' >/dev/null
api_post "/api/game/score" '{"equipa":"M.A.T.W.L.","points":200}' >/dev/null

log_test "POST /api/game/end - terminar jogo"
RESPONSE=$(api_post "/api/game/end" '{}')
BODY=$(echo "$RESPONSE" | head -n -1)
STATUS=$(echo "$RESPONSE" | tail -1)

assert_http_ok "$STATUS" "Status 200"
assert_contains "$BODY" '"liga"' "Liga retornada"
assert_contains "$BODY" '"sessao"' "Sessão salva"

# ────────────────────────────────────────────────────────────────────
# Teste 13: Verificar jogo foi desativado
# ────────────────────────────────────────────────────────────────────
log_test "Verificar jogo desativado após end"
RESPONSE=$(api_get "/api/game/state")
BODY=$(echo "$RESPONSE" | head -n -1)

assert_contains "$BODY" '"active":false' "Jogo não está mais ativo"

echo ""
echo "────────────────────────────────────────────────────────────────────"
echo "  CATEGORIA: Persistência de Dados"
echo "────────────────────────────────────────────────────────────────────"
echo ""

# ────────────────────────────────────────────────────────────────────
# Teste 14: GET /api/turmas/:turma/liga
# ────────────────────────────────────────────────────────────────────
log_test "GET /api/turmas/11M/liga - verificar liga persistida"
RESPONSE=$(api_get "/api/turmas/11M/liga")
BODY=$(echo "$RESPONSE" | head -n -1)
STATUS=$(echo "$RESPONSE" | tail -1)

assert_http_ok "$STATUS" "Status 200"
assert_contains "$BODY" '"M.A.T.W.L."' "Equipas na liga"

# ────────────────────────────────────────────────────────────────────
# Teste 15B: GET /api/turmas - listar turmas
# ────────────────────────────────────────────────────────────────────
log_test "GET /api/turmas - listar turmas"
RESPONSE=$(api_get "/api/turmas")
BODY=$(echo "$RESPONSE" | head -n -1)
STATUS=$(echo "$RESPONSE" | tail -1)

assert_http_ok "$STATUS" "Status 200"
assert_contains "$BODY" '"11M"' "Turma 11M presente"

echo ""
echo "────────────────────────────────────────────────────────────────────"
echo "  CATEGORIA: Feature /api/game/select (Professor Cheatsheet)"
echo "────────────────────────────────────────────────────────────────────"
echo ""

# ────────────────────────────────────────────────────────────────────
# Teste 16: Iniciar novo jogo para testar select
# ────────────────────────────────────────────────────────────────────
log_test "Setup: iniciar jogo para testar /api/game/select"
api_post "/api/game/start" '{"turma":"11M","set-id":"modelos_discretos_11M"}' >/dev/null
log_pass "Jogo iniciado"

# ────────────────────────────────────────────────────────────────────
# Teste 17: POST /api/game/select - selecionar pergunta válida
# ────────────────────────────────────────────────────────────────────
log_test "POST /api/game/select - selecionar pergunta válida"
RESPONSE=$(api_post "/api/game/select" '{"id":"progressão_aritmética_100"}')
BODY=$(echo "$RESPONSE" | head -n -1)
STATUS=$(echo "$RESPONSE" | tail -1)

assert_http_ok "$STATUS" "Status 200"
assert_contains "$BODY" '"ok":true' "Seleção confirmada"

# CRÍTICO: NÃO deve retornar a resposta ao frontend
if echo "$BODY" | grep -q '"answer"'; then
    log_fail "Resposta NÃO deve vazar para frontend" "Campo 'answer' encontrado no JSON"
else
    log_pass "Resposta não vazou para frontend (segurança OK)"
fi

# ────────────────────────────────────────────────────────────────────
# Teste 18: POST /api/game/select - pergunta inexistente
# ────────────────────────────────────────────────────────────────────
log_test "POST /api/game/select - pergunta inexistente (deve falhar)"
RESPONSE=$(api_post "/api/game/select" '{"id":"questao_invalida_xyz"}')
BODY=$(echo "$RESPONSE" | head -n -1)

assert_contains "$BODY" "erro" "Retorna erro para pergunta inexistente"

# ────────────────────────────────────────────────────────────────────
# Teste 19: POST /api/game/select - sem jogo ativo
# ────────────────────────────────────────────────────────────────────
api_post "/api/game/end" '{}' >/dev/null
log_test "POST /api/game/select - sem jogo ativo (deve falhar)"
RESPONSE=$(api_post "/api/game/select" '{"id":"progressão_aritmética_100"}')
BODY=$(echo "$RESPONSE" | head -n -1)

assert_contains "$BODY" "erro" "Retorna erro quando não há jogo ativo"

# ────────────────────────────────────────────────────────────────────
# Teste 20: Integração select + reveal
# ────────────────────────────────────────────────────────────────────
log_test "Integração: select + reveal da mesma pergunta"
api_post "/api/game/start" '{"turma":"11M","set-id":"modelos_discretos_11M"}' >/dev/null

# Select (não revela)
SELECT_RESP=$(api_post "/api/game/select" '{"id":"sucessões_200"}')
SELECT_BODY=$(echo "$SELECT_RESP" | head -n -1)

if echo "$SELECT_BODY" | grep -q '"answer"'; then
    log_fail "Select não deve retornar resposta" ""
else
    log_pass "Select: resposta oculta"
fi

# Reveal (revela)
REVEAL_RESP=$(api_post "/api/game/reveal" '{"id":"sucessões_200"}')
REVEAL_BODY=$(echo "$REVEAL_RESP" | head -n -1)

if echo "$REVEAL_BODY" | grep -q '"answer"'; then
    log_pass "Reveal: resposta revelada"
else
    log_fail "Reveal deveria retornar resposta" ""
fi

# ────────────────────────────────────────────────────────────────────
# Teste 21: Select da mesma pergunta 2x (deve permitir)
# ────────────────────────────────────────────────────────────────────
log_test "POST /api/game/select - mesma pergunta 2x (deve permitir)"
api_post "/api/game/select" '{"id":"sucessões_200"}' >/dev/null
RESPONSE=$(api_post "/api/game/select" '{"id":"sucessões_200"}')
BODY=$(echo "$RESPONSE" | head -n -1)
STATUS=$(echo "$RESPONSE" | tail -1)

assert_http_ok "$STATUS" "Permite selecionar novamente"
assert_contains "$BODY" '"ok":true' "Confirmação retornada"

# Cleanup: terminar jogo
api_post "/api/game/end" '{}' >/dev/null

echo ""
echo "────────────────────────────────────────────────────────────────────"
echo "  CATEGORIA: Edge Cases & Validação"
echo "────────────────────────────────────────────────────────────────────"
echo ""

# ────────────────────────────────────────────────────────────────────
# Teste 22: Revelar sem jogo ativo
# ────────────────────────────────────────────────────────────────────
log_test "POST /api/game/reveal - sem jogo ativo (deve falhar)"
RESPONSE=$(api_post "/api/game/reveal" '{"id":"progressão_aritmética_100"}')
BODY=$(echo "$RESPONSE" | head -n -1)

assert_contains "$BODY" "erro" "Erro ao revelar sem jogo"

# ────────────────────────────────────────────────────────────────────
# Teste 17: Payload JSON inválido
# ────────────────────────────────────────────────────────────────────
log_test "POST com JSON malformado (deve falhar gracefully)"
RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "http://localhost:7777/api/game/start" \
    -H "Content-Type: application/json" \
    -d '{invalid json}' 2>&1 || echo -e "\n500")
BODY=$(echo "$RESPONSE" | head -n -1)
STATUS=$(echo "$RESPONSE" | tail -1)

# Deve retornar erro, não crash
if [[ "$STATUS" != "200" ]]; then
    log_pass "Servidor não crashou com JSON inválido"
else
    log_warn "Servidor aceitou JSON inválido (pode ser problema)"
fi

# ────────────────────────────────────────────────────────────────────
# Teste 18: CORS headers presentes
# ────────────────────────────────────────────────────────────────────
log_test "Verificar CORS headers"
HEADERS=$(curl -s -I http://localhost:7777/api/game/state 2>/dev/null)

if echo "$HEADERS" | grep -qi "Access-Control-Allow-Origin"; then
    log_pass "CORS headers presentes"
else
    log_warn "CORS headers não encontrados (pode causar problemas no browser)"
fi

# ════════════════════════════════════════════════════════════════════
# Relatório Final
# ════════════════════════════════════════════════════════════════════

echo ""
echo "════════════════════════════════════════════════════════════════════"
echo "  RELATÓRIO FINAL"
echo "════════════════════════════════════════════════════════════════════"
echo ""
echo "  Total de testes: $TESTS_TOTAL"
echo -e "  ${GREEN}Passaram: $TESTS_PASSED${NC}"
echo -e "  ${RED}Falharam: $TESTS_FAILED${NC}"
echo ""

if [[ $TESTS_FAILED -eq 0 ]]; then
    echo -e "${GREEN}✓ TODOS OS TESTES PASSARAM!${NC}"
    echo ""
    echo "O sistema está estável. Seguro para adicionar novas features."
    exit 0
else
    echo -e "${RED}✗ ALGUNS TESTES FALHARAM${NC}"
    echo ""
    echo "Revise os erros acima antes de fazer alterações."
    exit 1
fi
