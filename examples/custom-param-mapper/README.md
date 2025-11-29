# Custom Param Mapper - Exemplos Completos

Exemplos práticos para testar o Custom Param Mapper com Token Exchange no Keycloak.

## 📋 Pré-requisitos

- Keycloak rodando em `http://localhost:8080`
- Credenciais admin: `admin` / `admin`
- `jq` instalado: `brew install jq`
- Postman (opcional, para usar a coleção)

## 🚀 Setup Rápido

### 1. Executar Setup Automático

```bash
cd examples/custom-param-mapper
./setup-complete.sh
```

Este script irá:
- ✅ Criar realm `demo`
- ✅ Criar clients `backend-app` e `frontend-app`
- ✅ Configurar token exchange
- ✅ Adicionar Custom Param Mapper
- ✅ Criar usuário de teste `testuser`
- ✅ Salvar configurações em `config.env`

### 2. Verificar Configuração

```bash
source config.env
echo "Realm: $REALM_NAME"
echo "Backend Client: $BACKEND_CLIENT_ID"
echo "Test User: $TEST_USERNAME"
```

## 🧪 Testes com cURL

### Teste 1: Login com account_id

```bash
source config.env

curl -X POST "${KEYCLOAK_URL}/realms/${REALM_NAME}/protocol/openid-connect/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "grant_type=password" \
  -d "client_id=${BACKEND_CLIENT_ID}" \
  -d "client_secret=${BACKEND_CLIENT_SECRET}" \
  -d "username=${TEST_USERNAME}" \
  -d "password=${TEST_PASSWORD}" \
  -d "account_id=conta-empresa-123" \
  | jq -r '.access_token' | cut -d'.' -f2 | base64 -d | jq '.account_id'
```

**Resultado esperado:** `"conta-empresa-123"`

---

### Teste 2: Login sem account_id (usa fallback)

```bash
curl -X POST "${KEYCLOAK_URL}/realms/${REALM_NAME}/protocol/openid-connect/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "grant_type=password" \
  -d "client_id=${BACKEND_CLIENT_ID}" \
  -d "client_secret=${BACKEND_CLIENT_SECRET}" \
  -d "username=${TEST_USERNAME}" \
  -d "password=${TEST_PASSWORD}" \
  | jq -r '.access_token' | cut -d'.' -f2 | base64 -d | jq '.account_id'
```

**Resultado esperado:** `"conta-default-999"` (do user attribute)

---

### Teste 3: Login com Header HTTP

```bash
curl -X POST "${KEYCLOAK_URL}/realms/${REALM_NAME}/protocol/openid-connect/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -H "X-AccountId: conta-header-456" \
  -d "grant_type=password" \
  -d "client_id=${BACKEND_CLIENT_ID}" \
  -d "client_secret=${BACKEND_CLIENT_SECRET}" \
  -d "username=${TEST_USERNAME}" \
  -d "password=${TEST_PASSWORD}" \
  | jq -r '.access_token' | cut -d'.' -f2 | base64 -d | jq '.account_id'
```

**Resultado esperado:** `"conta-header-456"`

---

### Teste 4: Token Exchange

**Passo 1:** Obter token do frontend

```bash
FRONTEND_TOKEN=$(curl -s -X POST "${KEYCLOAK_URL}/realms/${REALM_NAME}/protocol/openid-connect/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "grant_type=client_credentials" \
  -d "client_id=${FRONTEND_CLIENT_ID}" \
  -d "client_secret=${FRONTEND_CLIENT_SECRET}" \
  | jq -r '.access_token')

echo "Frontend token obtido"
```

**Passo 2:** Fazer token exchange com account_id

```bash
curl -X POST "${KEYCLOAK_URL}/realms/${REALM_NAME}/protocol/openid-connect/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "grant_type=urn:ietf:params:oauth:grant-type:token-exchange" \
  -d "client_id=${FRONTEND_CLIENT_ID}" \
  -d "client_secret=${FRONTEND_CLIENT_SECRET}" \
  -d "subject_token=${FRONTEND_TOKEN}" \
  -d "requested_token_type=urn:ietf:params:oauth:token-type:access_token" \
  -d "audience=${BACKEND_CLIENT_ID}" \
  -d "account_id=exchanged-account-789" \
  | jq -r '.access_token' | cut -d'.' -f2 | base64 -d | jq '.account_id'
```

**Resultado esperado:** `"exchanged-account-789"`

## 📮 Testes com Postman

### Importar Coleção

1. Abra o Postman
2. File → Import
3. Selecione: `Keycloak-Custom-Param-Mapper.postman_collection.json`
4. A coleção virá com variáveis pré-configuradas

### Executar Testes

Execute as requests na ordem:

1. **Login com account_id** - Testa parâmetro no body
2. **Login sem account_id** - Testa fallback para user attribute
3. **Login com Header** - Testa parâmetro no header HTTP
4. **Frontend - Get Token** - Obtém token para exchange
5. **Token Exchange** - Troca token com account_id customizado

Cada request tem **testes automáticos** que validam:
- Status code 200
- Token contém `account_id`
- Valor do `account_id` está correto

## 📊 Estrutura Criada

```
Realm: demo
├── Clients:
│   ├── backend-app (confidential)
│   │   ├── Direct Access Grants: ON
│   │   ├── Service Accounts: ON
│   │   └── Custom Param Mapper: Configurado
│   └── frontend-app (confidential)
│       ├── Service Accounts: ON
│       └── Token Exchange: Permitido para backend-app
└── Users:
    └── testuser
        ├── Password: password123
        └── Attribute: default_account_id = conta-default-999
```

## 🔍 Ver Logs do Mapper

```bash
podman logs -f keycloak | grep CustomParamMapper
```

**Output esperado:**
```
[CustomParamMapper] Tentando obter 'account_id' de form parameters
[CustomParamMapper] Encontrado em form parameters: conta-empresa-123
[CustomParamMapper] account_id -> account_id: conta-empresa-123
```

## 🎯 Casos de Uso Demonstrados

### 1. Multi-Account Selection
Usuário seleciona qual conta usar no login:
```bash
-d "account_id=conta-empresa-123"
```

### 2. Fallback para Conta Padrão
Se não enviar account_id, usa o padrão do usuário:
```bash
# Sem account_id → usa "conta-default-999"
```

### 3. Header HTTP
Backend pode enviar via header:
```bash
-H "X-AccountId: conta-header-456"
```

### 4. Token Exchange com Contexto
Frontend troca token incluindo contexto customizado:
```bash
-d "account_id=exchanged-account-789"
```

## 🔧 Troubleshooting

### Setup falha ao criar realm

**Erro:** Realm já existe

**Solução:**
```bash
# Deletar realm existente
curl -X DELETE "${KEYCLOAK_URL}/admin/realms/demo" \
  -H "Authorization: Bearer ${ADMIN_TOKEN}"

# Executar setup novamente
./setup-complete.sh
```

### Token não contém account_id

**Verificar:**
1. Mapper está configurado?
```bash
curl -s "${KEYCLOAK_URL}/admin/realms/demo/clients/${BACKEND_UUID}/default-client-scopes" \
  -H "Authorization: Bearer ${ADMIN_TOKEN}" | jq
```

2. Ver logs do Keycloak
```bash
podman logs keycloak | grep -i custom
```

### Token Exchange falha

**Erro:** `invalid_client` ou `access_denied`

**Verificar permissões:**
```bash
# Verificar se fine-grained permissions estão habilitadas
curl -s "${KEYCLOAK_URL}/admin/realms/demo/clients/${BACKEND_UUID}/management/permissions" \
  -H "Authorization: Bearer ${ADMIN_TOKEN}" | jq
```

## 📚 Arquivos Incluídos

- `setup-complete.sh` - Setup automatizado completo
- `Keycloak-Custom-Param-Mapper.postman_collection.json` - Coleção Postman
- `README.md` - Este arquivo
- `config.env` - Gerado pelo setup com variáveis

## 🎉 Próximos Passos

Depois de testar:

1. ✅ Entender como o mapper funciona
2. ✅ Adaptar para seu caso de uso específico
3. ✅ Adicionar mais mappers se necessário
4. ✅ Integrar com seu backend .NET
5. ✅ Configurar para produção

---

**Dúvidas?** Veja a documentação principal em `CUSTOM-PARAM-MAPPER-GUIA.md`
