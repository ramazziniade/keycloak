#!/bin/bash

# Script para configurar permissões de token exchange no RealmB
# Deve ser executado após o setup-token-exchange.sh

set -e

# Configurações
KEYCLOAK_URL="http://localhost:8080"
ADMIN_USER="admin"
ADMIN_PASSWORD="admin"

echo "🔐 Obtendo token de acesso do admin..."

# Obter token de acesso
TOKEN_RESPONSE=$(curl -s -X POST "${KEYCLOAK_URL}/realms/master/protocol/openid-connect/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "username=${ADMIN_USER}" \
  -d "password=${ADMIN_PASSWORD}" \
  -d "grant_type=password" \
  -d "client_id=admin-cli")

ACCESS_TOKEN=$(echo "$TOKEN_RESPONSE" | grep -o '"access_token":"[^"]*' | cut -d'"' -f4)

if [ -z "$ACCESS_TOKEN" ]; then
  echo "❌ Erro ao obter token de acesso"
  exit 1
fi

echo "✅ Token obtido com sucesso"
echo ""

# Obter ID do client token-exchange-client
echo "📦 Obtendo informações do client..."

CLIENT_ID=$(curl -s -X GET "${KEYCLOAK_URL}/admin/realms/RealmB/clients?clientId=token-exchange-client" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" | grep -o '"id":"[^"]*' | head -1 | cut -d'"' -f4)

if [ -z "$CLIENT_ID" ]; then
  echo "❌ Client 'token-exchange-client' não encontrado"
  exit 1
fi

echo "✅ Client ID: $CLIENT_ID"

# Obter internal ID do Identity Provider
IDP_INTERNAL_ID=$(curl -s -X GET "${KEYCLOAK_URL}/admin/realms/RealmB/identity-provider/instances/realma-idp" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" | grep -o '"internalId":"[^"]*' | cut -d'"' -f4)

if [ -z "$IDP_INTERNAL_ID" ]; then
  echo "❌ Identity Provider 'realma-idp' não encontrado"
  exit 1
fi

echo "✅ IDP Internal ID: $IDP_INTERNAL_ID"
echo ""

# Obter o resource ID de token-exchange
echo "🔍 Procurando resource de token-exchange..."

RESOURCES=$(curl -s -X GET "${KEYCLOAK_URL}/admin/realms/RealmB/clients/${CLIENT_ID}/authz/resource-server/resource?max=100" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json")

TOKEN_EXCHANGE_RESOURCE=$(echo "$RESOURCES" | grep -o '"name":"token-exchange"[^}]*"_id":"[^"]*' | grep -o '"_id":"[^"]*' | cut -d'"' -f4)

if [ -z "$TOKEN_EXCHANGE_RESOURCE" ]; then
  echo "⚠️  Resource 'token-exchange' não encontrado, tentando criar..."
  
  # Criar resource de token-exchange
  CREATE_RESOURCE=$(curl -s -w "\n%{http_code}" -X POST "${KEYCLOAK_URL}/admin/realms/RealmB/clients/${CLIENT_ID}/authz/resource-server/resource" \
    -H "Authorization: Bearer ${ACCESS_TOKEN}" \
    -H "Content-Type: application/json" \
    -d '{
      "name": "token-exchange",
      "displayName": "Token Exchange",
      "type": "urn:token-exchange",
      "ownerManagedAccess": false,
      "attributes": {}
    }')
  
  HTTP_CODE=$(echo "$CREATE_RESOURCE" | tail -n1)
  if [ "$HTTP_CODE" -eq 201 ]; then
    echo "  ✅ Resource criado"
    TOKEN_EXCHANGE_RESOURCE=$(echo "$CREATE_RESOURCE" | sed '$d' | grep -o '"_id":"[^"]*' | cut -d'"' -f4)
  fi
fi

echo "✅ Token Exchange Resource ID: $TOKEN_EXCHANGE_RESOURCE"
echo ""

# Criar política para o Identity Provider
echo "📝 Criando política para Identity Provider..."

POLICY_RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "${KEYCLOAK_URL}/admin/realms/RealmB/clients/${CLIENT_ID}/authz/resource-server/policy/client" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "type": "client",
    "logic": "POSITIVE",
    "decisionStrategy": "UNANIMOUS",
    "name": "allow-realma-idp-policy",
    "description": "Permite token exchange do RealmA IDP",
    "clients": ["'${IDP_INTERNAL_ID}'"]
  }')

HTTP_CODE=$(echo "$POLICY_RESPONSE" | tail -n1)
RESPONSE_BODY=$(echo "$POLICY_RESPONSE" | sed '$d')

if [ "$HTTP_CODE" -eq 201 ] || [ "$HTTP_CODE" -eq 409 ]; then
  echo "✅ Política criada com sucesso"
  POLICY_ID=$(echo "$RESPONSE_BODY" | grep -o '"id":"[^"]*' | head -1 | cut -d'"' -f4)
  echo "  Policy ID: $POLICY_ID"
elif [ "$HTTP_CODE" -eq 400 ] || [ "$HTTP_CODE" -eq 404 ]; then
  echo "⚠️  Não foi possível criar política automaticamente (HTTP $HTTP_CODE)"
  echo "  Resposta: $RESPONSE_BODY"
  echo ""
  echo "  Você precisará configurar manualmente via Admin Console:"
  echo "  ${KEYCLOAK_URL}/admin/master/console/#/RealmB/clients/${CLIENT_ID}/authorization"
else
  echo "⚠️  Status HTTP: $HTTP_CODE"
  echo "  Resposta: $RESPONSE_BODY"
fi

echo ""

# Criar permissão de token-exchange
echo "🔑 Criando permissão de token-exchange..."

if [ -n "$POLICY_ID" ] && [ -n "$TOKEN_EXCHANGE_RESOURCE" ]; then
  PERMISSION_RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "${KEYCLOAK_URL}/admin/realms/RealmB/clients/${CLIENT_ID}/authz/resource-server/permission/scope" \
    -H "Authorization: Bearer ${ACCESS_TOKEN}" \
    -H "Content-Type: application/json" \
    -d '{
      "type": "scope",
      "logic": "POSITIVE",
      "decisionStrategy": "UNANIMOUS",
      "name": "token-exchange-permission",
      "description": "Permissão para token exchange",
      "resources": ["'${TOKEN_EXCHANGE_RESOURCE}'"],
      "policies": ["'${POLICY_ID}'"]
    }')
  
  HTTP_CODE=$(echo "$PERMISSION_RESPONSE" | tail -n1)
  if [ "$HTTP_CODE" -eq 201 ] || [ "$HTTP_CODE" -eq 409 ]; then
    echo "✅ Permissão criada com sucesso"
  else
    echo "⚠️  Status HTTP: $HTTP_CODE"
    RESPONSE_BODY=$(echo "$PERMISSION_RESPONSE" | sed '$d')
    echo "  Resposta: $RESPONSE_BODY"
  fi
else
  echo "⚠️  Não foi possível criar permissão (Policy ID ou Resource ID ausentes)"
fi

echo ""
echo "🎉 Configuração de permissões concluída!"
echo ""
echo "═══════════════════════════════════════════════════════════════"
echo "TESTE COMPLETO DE TOKEN EXCHANGE"
echo "═══════════════════════════════════════════════════════════════"
echo ""
echo "Execute os comandos abaixo para testar:"
echo ""
echo "# 1. Obter token do RealmA"
echo "REALM_A_TOKEN=\$(curl -s -X POST '${KEYCLOAK_URL}/realms/RealmA/protocol/openid-connect/token' \\"
echo "  -H 'Content-Type: application/x-www-form-urlencoded' \\"
echo "  -d 'client_id=realmb-broker' \\"
echo "  -d 'client_secret=realmb-broker-secret' \\"
echo "  -d 'username=user-realm-a' \\"
echo "  -d 'password=password123' \\"
echo "  -d 'grant_type=password' | grep -o '\"access_token\":\"[^\"]*' | cut -d'\"' -f4)"
echo ""
echo "# 2. Fazer token exchange no RealmB"
echo "curl -s -X POST '${KEYCLOAK_URL}/realms/RealmB/protocol/openid-connect/token' \\"
echo "  -H 'Content-Type: application/x-www-form-urlencoded' \\"
echo "  -d 'client_id=token-exchange-client' \\"
echo "  -d 'client_secret=token-exchange-secret' \\"
echo "  -d 'grant_type=urn:ietf:params:oauth:grant-type:token-exchange' \\"
echo "  -d \"subject_token=\${REALM_A_TOKEN}\" \\"
echo "  -d 'subject_token_type=urn:ietf:params:oauth:token-type:access_token' \\"
echo "  -d 'subject_issuer=realma-idp' | jq"
echo ""
