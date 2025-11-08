#!/bin/bash

# Script para criar RealmA e RealmB no Keycloak
# Uso: ./create-realms.sh

set -e

# Configurações
KEYCLOAK_URL="http://localhost:8080"
ADMIN_USER="admin"
ADMIN_PASSWORD="admin"

echo "🔐 Obtendo token de acesso do admin..."

# Obter token de acesso usando admin-cli
TOKEN_RESPONSE=$(curl -s -X POST "${KEYCLOAK_URL}/realms/master/protocol/openid-connect/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "username=${ADMIN_USER}" \
  -d "password=${ADMIN_PASSWORD}" \
  -d "grant_type=password" \
  -d "client_id=admin-cli")

ACCESS_TOKEN=$(echo "$TOKEN_RESPONSE" | grep -o '"access_token":"[^"]*' | cut -d'"' -f4)

if [ -z "$ACCESS_TOKEN" ]; then
  echo "❌ Erro ao obter token de acesso"
  echo "Resposta: $TOKEN_RESPONSE"
  exit 1
fi

echo "✅ Token obtido com sucesso"

# Criar RealmA
echo ""
echo "📦 Criando RealmA..."

REALM_A_RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "${KEYCLOAK_URL}/admin/realms" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "realm": "RealmA",
    "enabled": true,
    "displayName": "Realm A",
    "registrationAllowed": false,
    "loginWithEmailAllowed": true,
    "duplicateEmailsAllowed": false,
    "resetPasswordAllowed": true,
    "editUsernameAllowed": false,
    "bruteForceProtected": true
  }')

HTTP_CODE_A=$(echo "$REALM_A_RESPONSE" | tail -n1)
RESPONSE_BODY_A=$(echo "$REALM_A_RESPONSE" | sed '$d')

if [ "$HTTP_CODE_A" -eq 201 ]; then
  echo "✅ RealmA criado com sucesso"
elif [ "$HTTP_CODE_A" -eq 409 ]; then
  echo "⚠️  RealmA já existe"
else
  echo "❌ Erro ao criar RealmA (HTTP $HTTP_CODE_A)"
  echo "Resposta: $RESPONSE_BODY_A"
fi

# Criar RealmB
echo ""
echo "📦 Criando RealmB..."

REALM_B_RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "${KEYCLOAK_URL}/admin/realms" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "realm": "RealmB",
    "enabled": true,
    "displayName": "Realm B",
    "registrationAllowed": false,
    "loginWithEmailAllowed": true,
    "duplicateEmailsAllowed": false,
    "resetPasswordAllowed": true,
    "editUsernameAllowed": false,
    "bruteForceProtected": true
  }')

HTTP_CODE_B=$(echo "$REALM_B_RESPONSE" | tail -n1)
RESPONSE_BODY_B=$(echo "$REALM_B_RESPONSE" | sed '$d')

if [ "$HTTP_CODE_B" -eq 201 ]; then
  echo "✅ RealmB criado com sucesso"
elif [ "$HTTP_CODE_B" -eq 409 ]; then
  echo "⚠️  RealmB já existe"
else
  echo "❌ Erro ao criar RealmB (HTTP $HTTP_CODE_B)"
  echo "Resposta: $RESPONSE_BODY_B"
fi

# Verificar realms criados
echo ""
echo "📋 Verificando realms criados..."
echo ""

REALMS=$(curl -s -X GET "${KEYCLOAK_URL}/admin/realms" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json")

echo "$REALMS" | grep -o '"realm":"[^"]*' | cut -d'"' -f4 | while read -r realm; do
  echo "  ✓ $realm"
done

echo ""
echo "🎉 Processo concluído!"
echo ""
echo "Acesse os realms em:"
echo "  - RealmA: ${KEYCLOAK_URL}/realms/RealmA/account"
echo "  - RealmB: ${KEYCLOAK_URL}/realms/RealmB/account"
echo ""
echo "Admin Console:"
echo "  - RealmA: ${KEYCLOAK_URL}/admin/master/console/#/RealmA"
echo "  - RealmB: ${KEYCLOAK_URL}/admin/master/console/#/RealmB"
