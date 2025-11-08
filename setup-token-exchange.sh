#!/bin/bash

# Script para configurar Token Exchange entre RealmA e RealmB
# RealmA (Identity Provider) -> RealmB (Service Provider)
# Usuário do RealmA pode trocar token para acessar RealmB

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

# ==========================================
# CONFIGURAR REALMA (Identity Provider)
# ==========================================

echo "📦 Configurando RealmA (Identity Provider)..."
echo ""

# Criar client no RealmA para ser usado como broker no RealmB
echo "  → Criando client 'realmb-broker' no RealmA..."

CLIENT_A_RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "${KEYCLOAK_URL}/admin/realms/RealmA/clients" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "clientId": "realmb-broker",
    "name": "RealmB Broker Client",
    "description": "Client usado pelo RealmB para broker/token exchange",
    "enabled": true,
    "clientAuthenticatorType": "client-secret",
    "secret": "realmb-broker-secret",
    "redirectUris": ["'${KEYCLOAK_URL}'/realms/RealmB/broker/realma-idp/endpoint/*"],
    "webOrigins": ["*"],
    "protocol": "openid-connect",
    "publicClient": false,
    "bearerOnly": false,
    "standardFlowEnabled": true,
    "directAccessGrantsEnabled": true,
    "serviceAccountsEnabled": false
  }')

HTTP_CODE=$(echo "$CLIENT_A_RESPONSE" | tail -n1)
if [ "$HTTP_CODE" -eq 201 ] || [ "$HTTP_CODE" -eq 409 ]; then
  echo "  ✅ Client 'realmb-broker' criado no RealmA"
else
  echo "  ⚠️  Status HTTP: $HTTP_CODE"
fi

# Criar usuário de teste no RealmA
echo "  → Criando usuário de teste no RealmA..."

USER_A_RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "${KEYCLOAK_URL}/admin/realms/RealmA/users" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "username": "user-realm-a",
    "enabled": true,
    "email": "user-a@example.com",
    "emailVerified": true,
    "firstName": "User",
    "lastName": "RealmA",
    "credentials": [{
      "type": "password",
      "value": "password123",
      "temporary": false
    }]
  }')

HTTP_CODE=$(echo "$USER_A_RESPONSE" | tail -n1)
if [ "$HTTP_CODE" -eq 201 ] || [ "$HTTP_CODE" -eq 409 ]; then
  echo "  ✅ Usuário 'user-realm-a' criado no RealmA (senha: password123)"
else
  echo "  ⚠️  Status HTTP: $HTTP_CODE"
fi

echo ""

# ==========================================
# CONFIGURAR REALMB (Service Provider)
# ==========================================

echo "📦 Configurando RealmB (Service Provider)..."
echo ""

# Criar Identity Provider no RealmB apontando para RealmA
echo "  → Criando Identity Provider 'realma-idp' no RealmB..."

IDP_RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "${KEYCLOAK_URL}/admin/realms/RealmB/identity-provider/instances" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "alias": "realma-idp",
    "displayName": "RealmA Identity Provider",
    "providerId": "keycloak-oidc",
    "enabled": true,
    "trustEmail": true,
    "storeToken": true,
    "addReadTokenRoleOnCreate": false,
    "authenticateByDefault": false,
    "linkOnly": false,
    "firstBrokerLoginFlowAlias": "first broker login",
    "config": {
      "authorizationUrl": "'${KEYCLOAK_URL}'/realms/RealmA/protocol/openid-connect/auth",
      "tokenUrl": "'${KEYCLOAK_URL}'/realms/RealmA/protocol/openid-connect/token",
      "logoutUrl": "'${KEYCLOAK_URL}'/realms/RealmA/protocol/openid-connect/logout",
      "userInfoUrl": "'${KEYCLOAK_URL}'/realms/RealmA/protocol/openid-connect/userinfo",
      "clientId": "realmb-broker",
      "clientSecret": "realmb-broker-secret",
      "defaultScope": "openid profile email",
      "validateSignature": "true",
      "useJwksUrl": "true",
      "jwksUrl": "'${KEYCLOAK_URL}'/realms/RealmA/protocol/openid-connect/certs"
    }
  }')

HTTP_CODE=$(echo "$IDP_RESPONSE" | tail -n1)
if [ "$HTTP_CODE" -eq 201 ] || [ "$HTTP_CODE" -eq 409 ]; then
  echo "  ✅ Identity Provider 'realma-idp' criado no RealmB"
else
  echo "  ⚠️  Status HTTP: $HTTP_CODE"
fi

# Criar client no RealmB para token exchange
echo "  → Criando client 'token-exchange-client' no RealmB..."

CLIENT_B_RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "${KEYCLOAK_URL}/admin/realms/RealmB/clients" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "clientId": "token-exchange-client",
    "name": "Token Exchange Client",
    "description": "Client para realizar token exchange",
    "enabled": true,
    "clientAuthenticatorType": "client-secret",
    "secret": "token-exchange-secret",
    "redirectUris": ["*"],
    "webOrigins": ["*"],
    "protocol": "openid-connect",
    "publicClient": false,
    "bearerOnly": false,
    "standardFlowEnabled": true,
    "directAccessGrantsEnabled": true,
    "serviceAccountsEnabled": true,
    "attributes": {
      "oauth2.device.authorization.grant.enabled": "false",
      "oidc.ciba.grant.enabled": "false"
    }
  }')

HTTP_CODE=$(echo "$CLIENT_B_RESPONSE" | tail -n1)
RESPONSE_BODY=$(echo "$CLIENT_B_RESPONSE" | sed '$d')

if [ "$HTTP_CODE" -eq 201 ] || [ "$HTTP_CODE" -eq 409 ]; then
  echo "  ✅ Client 'token-exchange-client' criado no RealmB"
else
  echo "  ⚠️  Status HTTP: $HTTP_CODE"
fi

# Obter ID do client token-exchange-client
echo "  → Obtendo ID do client 'token-exchange-client'..."

CLIENT_ID=$(curl -s -X GET "${KEYCLOAK_URL}/admin/realms/RealmB/clients?clientId=token-exchange-client" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" | grep -o '"id":"[^"]*' | head -1 | cut -d'"' -f4)

if [ -z "$CLIENT_ID" ]; then
  echo "  ❌ Erro ao obter ID do client"
  exit 1
fi

echo "  ✅ Client ID: $CLIENT_ID"

# Obter service account user do client
echo "  → Obtendo service account do client..."

SERVICE_ACCOUNT_USER=$(curl -s -X GET "${KEYCLOAK_URL}/admin/realms/RealmB/clients/${CLIENT_ID}/service-account-user" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" | grep -o '"id":"[^"]*' | head -1 | cut -d'"' -f4)

if [ -z "$SERVICE_ACCOUNT_USER" ]; then
  echo "  ❌ Erro ao obter service account user"
  exit 1
fi

echo "  ✅ Service Account User ID: $SERVICE_ACCOUNT_USER"

# Obter ID do Identity Provider
echo "  → Obtendo ID do Identity Provider..."

IDP_ID=$(curl -s -X GET "${KEYCLOAK_URL}/admin/realms/RealmB/identity-provider/instances/realma-idp" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" | grep -o '"internalId":"[^"]*' | cut -d'"' -f4)

if [ -z "$IDP_ID" ]; then
  echo "  ⚠️  Não foi possível obter IDP ID, tentando usar alias..."
  IDP_ID="realma-idp"
fi

echo "  ✅ Identity Provider ID: $IDP_ID"

# Configurar token exchange permission policy no RealmB
echo "  → Configurando permissões de token exchange..."

# Criar política de permissão para o client
PERMISSION_RESPONSE=$(curl -s -w "\n%{http_code}" -X PUT "${KEYCLOAK_URL}/admin/realms/RealmB/clients/${CLIENT_ID}/management/permissions" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "enabled": true
  }')

HTTP_CODE=$(echo "$PERMISSION_RESPONSE" | tail -n1)
echo "  ✅ Permissões habilitadas (HTTP $HTTP_CODE)"

# Obter client scope ID para token-exchange
echo "  → Configurando token-exchange scope..."

TOKEN_EXCHANGE_SCOPE=$(curl -s -X GET "${KEYCLOAK_URL}/admin/realms/RealmB/client-scopes" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" | grep -o '"name":"token-exchange"[^}]*"id":"[^"]*' | grep -o '"id":"[^"]*' | cut -d'"' -f4)

if [ -n "$TOKEN_EXCHANGE_SCOPE" ]; then
  echo "  ✅ Token Exchange Scope encontrado: $TOKEN_EXCHANGE_SCOPE"
fi

echo ""
echo "🎉 Configuração concluída!"
echo ""
echo "═══════════════════════════════════════════════════════════════"
echo "CONFIGURAÇÃO DE TOKEN EXCHANGE"
echo "═══════════════════════════════════════════════════════════════"
echo ""
echo "📍 RealmA (Identity Provider):"
echo "  - Client: realmb-broker"
echo "  - Client Secret: realmb-broker-secret"
echo "  - Usuário de teste: user-realm-a"
echo "  - Senha: password123"
echo ""
echo "📍 RealmB (Service Provider):"
echo "  - Identity Provider: realma-idp (conectado ao RealmA)"
echo "  - Client: token-exchange-client"
echo "  - Client Secret: token-exchange-secret"
echo ""
echo "═══════════════════════════════════════════════════════════════"
echo "TESTE DE TOKEN EXCHANGE"
echo "═══════════════════════════════════════════════════════════════"
echo ""
echo "1️⃣  Obter token do usuário no RealmA:"
echo ""
echo "curl -X POST '${KEYCLOAK_URL}/realms/RealmA/protocol/openid-connect/token' \\"
echo "  -H 'Content-Type: application/x-www-form-urlencoded' \\"
echo "  -d 'client_id=realmb-broker' \\"
echo "  -d 'client_secret=realmb-broker-secret' \\"
echo "  -d 'username=user-realm-a' \\"
echo "  -d 'password=password123' \\"
echo "  -d 'grant_type=password'"
echo ""
echo "2️⃣  Fazer token exchange no RealmB:"
echo ""
echo "curl -X POST '${KEYCLOAK_URL}/realms/RealmB/protocol/openid-connect/token' \\"
echo "  -H 'Content-Type: application/x-www-form-urlencoded' \\"
echo "  -d 'client_id=token-exchange-client' \\"
echo "  -d 'client_secret=token-exchange-secret' \\"
echo "  -d 'grant_type=urn:ietf:params:oauth:grant-type:token-exchange' \\"
echo "  -d 'subject_token=\${REALM_A_TOKEN}' \\"
echo "  -d 'subject_token_type=urn:ietf:params:oauth:token-type:access_token' \\"
echo "  -d 'subject_issuer=realma-idp'"
echo ""
echo "═══════════════════════════════════════════════════════════════"
echo ""
echo "⚠️  IMPORTANTE: Para finalizar a configuração de token exchange,"
echo "você precisa configurar as permissões manualmente no Admin Console:"
echo ""
echo "1. Acesse: ${KEYCLOAK_URL}/admin/master/console/#/RealmB/clients/${CLIENT_ID}/authorization/permissions"
echo "2. Em 'token-exchange', adicione o Identity Provider 'realma-idp'"
echo "3. Conceda a permissão de token exchange"
echo ""
echo "Ou execute o seguinte comando (requer configuração adicional):"
echo ""
echo "# Este passo pode precisar ser feito via Admin Console UI"
echo ""
