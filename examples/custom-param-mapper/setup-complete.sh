#!/bin/bash

###############################################################################
# Setup Completo - Custom Param Mapper com Token Exchange
# 
# Este script configura um ambiente completo de teste para o Custom Param Mapper
# incluindo realm, clients, usuários e token exchange
###############################################################################

set -e

KEYCLOAK_URL="http://localhost:8080"
ADMIN_USER="admin"
ADMIN_PASSWORD="admin"
REALM_NAME="demo"

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "=========================================="
echo "🚀 Setup Custom Param Mapper - Token Exchange"
echo "=========================================="
echo ""

# Função para exibir mensagens
print_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

print_info() {
    echo -e "${YELLOW}ℹ️  $1${NC}"
}

print_step() {
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "📌 $1"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
}

# Passo 1: Obter Admin Token
print_step "1. Obtendo Admin Token"

ADMIN_TOKEN=$(curl -s -X POST "${KEYCLOAK_URL}/realms/master/protocol/openid-connect/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "username=${ADMIN_USER}" \
  -d "password=${ADMIN_PASSWORD}" \
  -d "grant_type=password" \
  -d "client_id=admin-cli" \
  | jq -r '.access_token')

if [ -z "$ADMIN_TOKEN" ] || [ "$ADMIN_TOKEN" == "null" ]; then
    print_error "Falha ao obter admin token"
    exit 1
fi

print_success "Admin token obtido"

# Passo 2: Criar Realm
print_step "2. Criando Realm '${REALM_NAME}'"

curl -s -X POST "${KEYCLOAK_URL}/admin/realms" \
  -H "Authorization: Bearer ${ADMIN_TOKEN}" \
  -H "Content-Type: application/json" \
  -d "{
    \"realm\": \"${REALM_NAME}\",
    \"enabled\": true,
    \"displayName\": \"Demo Realm\",
    \"accessTokenLifespan\": 300,
    \"ssoSessionIdleTimeout\": 1800,
    \"ssoSessionMaxLifespan\": 36000,
    \"offlineSessionIdleTimeout\": 2592000,
    \"accessCodeLifespan\": 60,
    \"accessCodeLifespanUserAction\": 300,
    \"accessCodeLifespanLogin\": 1800
  }" > /dev/null

print_success "Realm '${REALM_NAME}' criado"

# Passo 3: Criar Client Backend
print_step "3. Criando Client 'backend-app'"

curl -s -X POST "${KEYCLOAK_URL}/admin/realms/${REALM_NAME}/clients" \
  -H "Authorization: Bearer ${ADMIN_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "clientId": "backend-app",
    "name": "Backend Application",
    "enabled": true,
    "publicClient": false,
    "serviceAccountsEnabled": true,
    "directAccessGrantsEnabled": true,
    "standardFlowEnabled": false,
    "implicitFlowEnabled": false,
    "secret": "backend-secret-123",
    "attributes": {
      "access.token.lifespan": "300"
    }
  }' > /dev/null

print_success "Client 'backend-app' criado"

# Passo 4: Criar Client Frontend (para token exchange)
print_step "4. Criando Client 'frontend-app'"

curl -s -X POST "${KEYCLOAK_URL}/admin/realms/${REALM_NAME}/clients" \
  -H "Authorization: Bearer ${ADMIN_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "clientId": "frontend-app",
    "name": "Frontend Application", 
    "enabled": true,
    "publicClient": false,
    "serviceAccountsEnabled": true,
    "directAccessGrantsEnabled": true,
    "standardFlowEnabled": false,
    "implicitFlowEnabled": false,
    "secret": "frontend-secret-456"
  }' > /dev/null

print_success "Client 'frontend-app' criado"

# Passo 5: Obter IDs dos clients
print_step "5. Obtendo IDs dos Clients"

BACKEND_UUID=$(curl -s "${KEYCLOAK_URL}/admin/realms/${REALM_NAME}/clients?clientId=backend-app" \
  -H "Authorization: Bearer ${ADMIN_TOKEN}" \
  | jq -r '.[0].id')

FRONTEND_UUID=$(curl -s "${KEYCLOAK_URL}/admin/realms/${REALM_NAME}/clients?clientId=frontend-app" \
  -H "Authorization: Bearer ${ADMIN_TOKEN}" \
  | jq -r '.[0].id')

print_success "Backend UUID: ${BACKEND_UUID}"
print_success "Frontend UUID: ${FRONTEND_UUID}"

# Passo 6: Configurar Token Exchange Permissions
print_step "6. Habilitando Token Exchange"

# Habilitar fine-grained permissions para backend-app
curl -s -X PUT "${KEYCLOAK_URL}/admin/realms/${REALM_NAME}/clients/${BACKEND_UUID}/management/permissions" \
  -H "Authorization: Bearer ${ADMIN_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{"enabled": true}' > /dev/null

print_success "Fine-grained permissions habilitadas para backend-app"

# Obter service account do frontend-app
FRONTEND_SERVICE_ACCOUNT=$(curl -s "${KEYCLOAK_URL}/admin/realms/${REALM_NAME}/clients/${FRONTEND_UUID}/service-account-user" \
  -H "Authorization: Bearer ${ADMIN_TOKEN}" \
  | jq -r '.id')

print_success "Frontend Service Account ID: ${FRONTEND_SERVICE_ACCOUNT}"

# Obter ID da permission policy
PERMISSION_ID=$(curl -s "${KEYCLOAK_URL}/admin/realms/${REALM_NAME}/clients/${BACKEND_UUID}/authz/resource-server/policy?name=token-exchange.permission.client.${BACKEND_UUID}" \
  -H "Authorization: Bearer ${ADMIN_TOKEN}" \
  | jq -r '.[0].id')

if [ -z "$PERMISSION_ID" ] || [ "$PERMISSION_ID" == "null" ]; then
    print_info "Permission policy não encontrada, será criada automaticamente"
else
    print_success "Permission Policy ID: ${PERMISSION_ID}"
fi

# Criar policy para permitir token exchange do frontend para backend
curl -s -X POST "${KEYCLOAK_URL}/admin/realms/${REALM_NAME}/clients/${BACKEND_UUID}/authz/resource-server/policy/client" \
  -H "Authorization: Bearer ${ADMIN_TOKEN}" \
  -H "Content-Type: application/json" \
  -d "{
    \"name\": \"allow-frontend-to-backend\",
    \"clients\": [\"${FRONTEND_UUID}\"]
  }" > /dev/null

print_success "Policy criada: allow-frontend-to-backend"

# Passo 7: Adicionar Custom Param Mapper no backend-app
print_step "7. Adicionando Custom Param Mapper"

# Obter client scope dedicated do backend-app
BACKEND_SCOPE=$(curl -s "${KEYCLOAK_URL}/admin/realms/${REALM_NAME}/clients/${BACKEND_UUID}/default-client-scopes" \
  -H "Authorization: Bearer ${ADMIN_TOKEN}" \
  | jq -r '.[] | select(.name | contains("backend-app-dedicated")) | .id')

if [ -z "$BACKEND_SCOPE" ] || [ "$BACKEND_SCOPE" == "null" ]; then
    print_error "Client scope dedicated não encontrado"
    exit 1
fi

print_success "Backend Dedicated Scope ID: ${BACKEND_SCOPE}"

# Adicionar Custom Param Mapper
curl -s -X POST "${KEYCLOAK_URL}/admin/realms/${REALM_NAME}/client-scopes/${BACKEND_SCOPE}/protocol-mappers/models" \
  -H "Authorization: Bearer ${ADMIN_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "name": "custom-param-mapper-instance",
    "protocol": "openid-connect",
    "protocolMapper": "custom-param-mapper",
    "consentRequired": false,
    "config": {
      "param.name": "account_id",
      "claim.name": "account_id",
      "header.name": "",
      "access.token.claim": "true",
      "id.token.claim": "true",
      "userinfo.token.claim": "true"
    }
  }' > /dev/null

print_success "Custom Param Mapper 'custom-param-mapper-instance' adicionado"

# Passo 8: Criar Usuário de Teste
print_step "8. Criando Usuário de Teste"

curl -s -X POST "${KEYCLOAK_URL}/admin/realms/${REALM_NAME}/users" \
  -H "Authorization: Bearer ${ADMIN_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "username": "testuser",
    "email": "testuser@example.com",
    "firstName": "Test",
    "lastName": "User",
    "enabled": true,
    "emailVerified": true,
    "credentials": [{
      "type": "password",
      "value": "password123",
      "temporary": false
    }],
    "attributes": {
      "default_account_id": ["conta-default-999"]
    }
  }' > /dev/null

print_success "Usuário 'testuser' criado"
print_info "Username: testuser"
print_info "Password: password123"
print_info "Default account_id: conta-default-999"

# Passo 9: Salvar informações em arquivo
print_step "9. Salvando Configurações"

cat > config.env << EOF
# Configurações do Keycloak Demo
KEYCLOAK_URL=${KEYCLOAK_URL}
REALM_NAME=${REALM_NAME}

# Backend Client
BACKEND_CLIENT_ID=backend-app
BACKEND_CLIENT_SECRET=backend-secret-123
BACKEND_UUID=${BACKEND_UUID}

# Frontend Client  
FRONTEND_CLIENT_ID=frontend-app
FRONTEND_CLIENT_SECRET=frontend-secret-456
FRONTEND_UUID=${FRONTEND_UUID}

# Test User
TEST_USERNAME=testuser
TEST_PASSWORD=password123
TEST_EMAIL=testuser@example.com

# Service Account
FRONTEND_SERVICE_ACCOUNT=${FRONTEND_SERVICE_ACCOUNT}
EOF

print_success "Configurações salvas em config.env"

# Resumo Final
print_step "✅ Setup Completo!"

echo ""
echo "📋 Resumo da Configuração:"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Realm:            ${REALM_NAME}"
echo "Backend Client:   backend-app (secret: backend-secret-123)"
echo "Frontend Client:  frontend-app (secret: frontend-secret-456)"
echo "Test User:        testuser / password123"
echo "Mapper:           custom-param-mapper-instance (Custom Param Mapper)"
echo ""
echo "🧪 Próximos Passos:"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "1. Testar login: ./test-login.sh"
echo "2. Testar token exchange: ./test-token-exchange.sh"
echo "3. Testar com múltiplos parâmetros: ./test-multiple-params.sh"
echo ""
echo "📂 Arquivos criados:"
echo "- config.env (variáveis de ambiente)"
echo ""
print_success "Tudo pronto para testes! 🚀"
