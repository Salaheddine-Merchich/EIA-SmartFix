#!/usr/bin/env bash
# ===========================================================================
# EIA SmartFix — RAG Benchmark Script
# Mesure : temps de réponse, qualité de recherche (Precision@3), taille base
# Prérequis : Docker Compose up + Ollama + backend Spring Boot opérationnel
# Usage    : bash scripts/benchmark-rag.sh
# ===========================================================================
set -euo pipefail

API="http://127.0.0.1:18080/api/v1"
# Credentials for JWT token
USERNAME="admin@ocp.ma"
PASSWORD="Password123!"
TOTAL_RUNS=15     # nombre d'essais par question pour le temps de réponse
TOP_K=3           # nombre de résultats à considérer pour Precision@K

# ---- Couleurs ----
GREEN='\033[0;32m'; RED='\033[0;31m'; YELLOW='\033[1;33m'; NC='\033[0m'

# ---- 1) Obtenir un JWT ----
echo -e "${YELLOW}[1/4] Authentification...${NC}"
TOKEN=$(curl -s -X POST "$API/auth/login" \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"$USERNAME\",\"password\":\"$PASSWORD\"}" \
  | grep -o '"accessToken":"[^"]*' | grep -o '[^"]*$')

if [ -z "$TOKEN" ]; then
  echo -e "${RED}Échec auth — vérifiez que le backend est démarré et les credentials.${NC}"
  exit 1
fi
echo -e "${GREEN}Token JWT obtenu ✓${NC}"

AUTH="Authorization: Bearer $TOKEN"

# ---- 2) Taille de la base (pgvector) ----
echo -e "\n${YELLOW}[2/4] Mesure de la taille de la base vectorielle...${NC}"
EMBED_COUNT=$(docker exec eia-postgres psql -U eia_user -d eia_smartfix -tAc \
  "SELECT COUNT(*) FROM intervention_embeddings;")
KNOWLEDGE_EMBED_COUNT=$(docker exec eia-postgres psql -U eia_user -d eia_smartfix -tAc \
  "SELECT COUNT(*) FROM knowledge_document_embeddings;")
INTERVENTION_COUNT=$(docker exec eia-postgres psql -U eia_user -d eia_smartfix -tAc \
  "SELECT COUNT(*) FROM interventions WHERE statut_validation = 'VALIDEE';")
KNOWLEDGE_DOC_COUNT=$(docker exec eia-postgres psql -U eia_user -d eia_smartfix -tAc \
  "SELECT COUNT(*) FROM knowledge_documents WHERE active = true;")

echo "  Embeddings interventions : $EMBED_COUNT"
echo "  Embeddings knowledge docs: $KNOWLEDGE_EMBED_COUNT"
echo "  Interventions validées   : $INTERVENTION_COUNT"
echo "  Documents connaissances  : $KNOWLEDGE_DOC_COUNT"
echo "  Total embeddings (pgvector): $((EMBED_COUNT + KNOWLEDGE_EMBED_COUNT))"

# ---- 3) Temps de réponse moyen (/api/v1/ai/assist) ----
echo -e "\n${YELLOW}[3/4] Mesure du temps de réponse ($TOTAL_RUNS essais)...${NC}"
QUESTIONS=(
  "E21 surchauffe variateur Hitachi SJ200"
  "Surintensite sortie Overcurrent filature ABB"
  "Surtension bus CC DC link overvoltage"
  "Perte phase entree variateur ABB"
  "Surchauffe IGBT module puissance"
  "Defaut terre moteur Earth leakage"
  "OUt1 protection phase U Goodrive"
  "Surcharge moteur convoyeur"
  "Ventilateur variateur bloque"
  "Moteur ne demarre plus convoyeur Hitachi"
  "Pompe PV ne démarre plus station solaire"
  "Sens rotation inverse moteur"
  "Court-circuit sortie variateur"
  "Sous-tension bus CC variateur"
  "Erreur communication fieldbus variateur"
)

TOTAL_MS=0
MIN_MS=999999
MAX_MS=0

for i in $(seq 1 $TOTAL_RUNS); do
  Q="${QUESTIONS[$(( (i-1) % ${#QUESTIONS[@]} ))]}"
  START=$(date +%s%3N)
  RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "$API/ai/assist" \
    -H "Content-Type: application/json" \
    -H "$AUTH" \
    -d "{\"description\":\"$Q\", \"topK\":$TOP_K}")
  END=$(date +%s%3N)
  
  HTTP_CODE=$(echo "$RESPONSE" | tail -1)
  ELAPSED=$((END - START))
  
  if [ "$HTTP_CODE" = "200" ]; then
    echo -e "  Essai $i: ${GREEN}${ELAPSED} ms${NC} (HTTP 200) — \"$Q\""
    TOTAL_MS=$((TOTAL_MS + ELAPSED))
    [ $ELAPSED -lt $MIN_MS ] && MIN_MS=$ELAPSED
    [ $ELAPSED -gt $MAX_MS ] && MAX_MS=$ELAPSED
  else
    echo -e "  Essai $i: ${RED}ERREUR HTTP $HTTP_CODE${NC} — \"$Q\""
  fi
done

AVG_MS=$((TOTAL_MS / TOTAL_RUNS))
echo -e "\n  ${GREEN}Résultats temps de réponse:${NC}"
echo "    Moyenne  : ${AVG_MS} ms"
echo "    Min      : ${MIN_MS} ms"
echo "    Max      : ${MAX_MS} ms"

# ---- 4) Qualité de recherche — Precision@3 ----
echo -e "\n${YELLOW}[4/4] Évaluation qualité de recherche (Precision@3)...${NC}"

# 20 questions avec l'UUID de l'intervention attendue (ground truth du seed V23)
declare -A EVAL_CASES
EVAL_CASES["E21 surchauffe variateur Hitachi SJ200"]="d0410001-0001-0001-0001-000000000041"
EVAL_CASES["OUt1 protection phase U Goodrive"]="d0770001-0001-0001-0001-000000000077"
EVAL_CASES["2310 surintensité ABB filature"]="d0010001-0001-0001-0001-000000000001"
EVAL_CASES["Surintensite deceleration Hitachi"]="d0280001-0001-0001-0001-000000000028"
EVAL_CASES["Surcharge moteur convoyeur Hitachi"]="d0310001-0001-0001-0001-000000000031"
EVAL_CASES["Erreur EEPROM variateur Hitachi"]="d0340001-0001-0001-0001-000000000034"
EVAL_CASES["Sous-tension bus CC variateur ABB"]="d0070001-0001-0001-0001-000000000007"
EVAL_CASES["Court-circuit Short circuit ABB"]="d0020001-0001-0001-0001-000000000002"
EVAL_CASES["Defaut terre Earth leakage ABB"]="d0030001-0001-0001-0001-000000000003"
EVAL_CASES["Surchauffe IGBT module puissance ABB"]="d0050001-0001-0001-0001-000000000005"
EVAL_CASES["Surtension bus CC DC link overvoltage ABB"]="d0060001-0001-0001-0001-000000000006"
EVAL_CASES["Perte phase entree Input phase loss ABB"]="d0080001-0001-0001-0001-000000000008"
EVAL_CASES["Ventilateur principal bloque ABB"]="d0130001-0001-0001-0001-000000000013"
EVAL_CASES["Moteur bloque Motor stall ABB"]="d0140001-0001-0001-0001-000000000014"
EVAL_CASES["Arret urgence Off2 Emergency stop ABB"]="d0110001-0001-0001-0001-000000000011"
EVAL_CASES["Safe Torque Off STO ABB"]="d0210001-0001-0001-0001-000000000021"
EVAL_CASES["Surtension acceleration Goodrive"]="d0520001-0001-0001-0001-000000000052"
EVAL_CASES["Surcharge variateur Goodrive"]="d0600001-0001-0001-0001-000000000060"
EVAL_CASES["Surchauffe variateur Goodrive"]="d0620001-0001-0001-0001-000000000062"
EVAL_CASES["Pompe PV ne démarre plus variateur en veille"]="d0750001-0001-0001-0001-000000000075"

HITS=0
TOTAL_EVAL=${#EVAL_CASES[@]}

for QUESTION in "${!EVAL_CASES[@]}"; do
  EXPECTED="${EVAL_CASES[$QUESTION]}"
  
  BODY=$(curl -s -X POST "$API/ai/assist" \
    -H "Content-Type: application/json" \
    -H "$AUTH" \
    -d "{\"description\":\"$QUESTION\", \"topK\":$TOP_K}")
  
  # Chercher l'UUID attendu dans les interventions retournées
  if echo "$BODY" | grep -qi "$EXPECTED"; then
    echo -e "  ${GREEN}✓ HIT${NC}  — \"$QUESTION\""
    HITS=$((HITS + 1))
  else
    echo -e "  ${RED}✗ MISS${NC} — \"$QUESTION\" (attendu: $EXPECTED)"
  fi
done

PRECISION=$(echo "scale=1; $HITS * 100 / $TOTAL_EVAL" | bc)
echo -e "\n  ${GREEN}Résultats Precision@3:${NC}"
echo "    Hits : $HITS / $TOTAL_EVAL"
echo "    Score: ${PRECISION}%"

# ---- Résumé final ----
echo -e "\n${YELLOW}═══════════════════════════════════════════════════════${NC}"
echo -e "${YELLOW}   RAPPORT BENCHMARK EIA SmartFix RAG${NC}"
echo -e "${YELLOW}═══════════════════════════════════════════════════════${NC}"
echo ""
echo "  Base vectorielle:"
echo "    Embeddings interventions   : $EMBED_COUNT"
echo "    Embeddings documents       : $KNOWLEDGE_EMBED_COUNT"
echo "    Total embeddings (pgvector): $((EMBED_COUNT + KNOWLEDGE_EMBED_COUNT))"
echo ""
echo "  Temps de réponse (${TOTAL_RUNS} essais, Ollama local):"
echo "    Moyenne : ${AVG_MS} ms"
echo "    Min/Max : ${MIN_MS} ms / ${MAX_MS} ms"
echo ""
echo "  Qualité de recherche (Precision@3):"
echo "    Score : $HITS / $TOTAL_EVAL (${PRECISION}%)"
echo ""
echo -e "${YELLOW}═══════════════════════════════════════════════════════${NC}"
