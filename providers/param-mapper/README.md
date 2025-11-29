# Custom Param Mapper - Java Protocol Mapper

Provider customizado e genérico que captura parâmetros de múltiplas fontes e os adiciona como claims nos tokens JWT do Keycloak.

---

## 📖 [← Voltar para README Principal](../../README.md) | [Ver Exemplos de Uso](../../examples/custom-param-mapper/README.md)

---

## 🎯 O Que Faz?

O **Custom Param Mapper** é um Protocol Mapper genérico que captura qualquer parâmetro customizado das seguintes fontes (por ordem de prioridade):

1. **Form parameters** (application/x-www-form-urlencoded) - usado em token exchange e direct grant
2. **Query string parameters** - usado em authorization endpoint
3. **Header HTTP** - customizável (ex: `X-AccountId`, `X-TenantId`)
4. **User session note** - armazenado na sessão (ex: `selected-account-id`)
5. **User attribute** - atributo do usuário (ex: `default_account_id`)

### Diferença da Versão Anterior

**⚠️ IMPORTANTE**: Esta é uma implementação Java pura. Keycloak 26.x **não suporta mais JavaScript Script Providers** (removido desde v25.x por questões de segurança).

---

## 🏗️ Estrutura do Projeto

```
providers/param-mapper/
├── src/
│   └── main/
│       ├── java/com/keycloak/custom/mapper/
│       │   └── CustomParamMapper.java          # Implementação Java
│       └── resources/META-INF/services/
│           └── org.keycloak.protocol.ProtocolMapper  # SPI registration
├── pom.xml                   # Configuração Maven
├── build-java.sh             # Script de build
├── .gitignore                # Ignora target/ e builds
└── README.md                 # Este arquivo
```

---

## ⚙️ Configurações do Mapper

O mapper possui 3 configurações que você define no Admin Console:

### 1. **Parameter Name**
- Nome do parâmetro a ser capturado da requisição
- Exemplos: `account_id`, `tenant_id`, `organization_id`, `custom_field`
- Usado para buscar em form params, query params, session notes e user attributes

### 2. **Token Claim Name**
- Nome do claim no token JWT de destino
- Exemplos: `account_id`, `tenant_id`, `org_id`
- Este será o nome do campo no payload do token

### 3. **HTTP Header Name** (opcional)
- Nome do header HTTP a ser verificado
- Se deixado em branco, usa automaticamente: `X-{ParameterName}` em PascalCase
- Exemplos:
  - `account_id` → `X-AccountId`
  - `tenant_id` → `X-TenantId`
  - `custom_field` → `X-CustomField`

---

## 🚀 Build do JAR

### Pré-requisitos

- **Maven** instalado: `brew install maven`
- **JDK 17+**: `brew install openjdk@17`

### Compilar

```bash
cd providers/param-mapper
./build-java.sh
```

Isso irá gerar: `target/custom-param-mapper-1.0.0.jar` (~6KB)

---

## 📦 Instalação no Keycloak

### Opção 1: Via Dockerfile (Recomendado)

O `Dockerfile` do projeto já está configurado:

```dockerfile
# Copia o provider customizado
COPY --chown=keycloak:keycloak providers/param-mapper/target/custom-param-mapper-1.0.0.jar /opt/keycloak/providers/

# Build otimizado do Keycloak
RUN /opt/keycloak/bin/kc.sh build
```

**Para aplicar:**

```bash
# 1. Build do JAR
cd providers/param-mapper
./build-java.sh

# 2. Build da imagem Docker
cd ../..
podman build -t keycloak-custom:latest .

# 3. Restart do container
podman-compose down
podman-compose up -d
```

### Opção 2: Manualmente no Container

```bash
# Copiar JAR para dentro do container
podman cp providers/param-mapper/target/custom-param-mapper-1.0.0.jar keycloak:/opt/keycloak/providers/

# Rebuild do Keycloak
podman exec -it keycloak /opt/keycloak/bin/kc.sh build

# Reiniciar o container
podman restart keycloak
```

---

## ⚙️ Configuração no Keycloak Admin Console

### Passo 1: Acesse o Client Scope

1. **Admin Console** → **Clients** → Selecione seu client (ex: `backend-app`)
2. **Client scopes** → Clique no scope dedicado (ex: `backend-app-dedicated`)
3. **Mappers** → **Add mapper** → **By configuration**
4. Selecione **Custom Param Mapper**

### Passo 2: Configure o Mapper

Exemplo para capturar `account_id`:

| Campo | Valor |
|-------|-------|
| **Name** | `account-id-mapper` |
| **Parameter Name** | `account_id` |
| **Token Claim Name** | `account_id` |
| **HTTP Header Name** | *(deixe em branco para usar X-AccountId)* |
| **Add to ID token** | ON |
| **Add to access token** | ON |
| **Add to userinfo** | ON |

### Passo 3: Salvar

Clique em **Save**

---

## 🧪 Testando

### Exemplo 1: Direct Grant com Form Parameter

```bash
curl -X POST "http://localhost:8080/realms/demo/protocol/openid-connect/token" \
  -d "grant_type=password" \
  -d "client_id=backend-app" \
  -d "client_secret=backend-secret-123" \
  -d "username=testuser" \
  -d "password=password123" \
  -d "account_id=conta-selecionada-789"
```

### Exemplo 2: Token Exchange com Custom Param

```bash
# 1. Obter token inicial
TOKEN=$(curl -s -X POST "http://localhost:8080/realms/demo/protocol/openid-connect/token" \
  -d "grant_type=password" \
  -d "client_id=backend-app" \
  -d "client_secret=backend-secret-123" \
  -d "username=testuser" \
  -d "password=password123" | jq -r '.access_token')

# 2. Fazer token exchange adicionando account_id
NEW_TOKEN=$(curl -s -X POST "http://localhost:8080/realms/demo/protocol/openid-connect/token" \
  -d "grant_type=urn:ietf:params:oauth:grant-type:token-exchange" \
  -d "client_id=backend-app" \
  -d "client_secret=backend-secret-123" \
  -d "subject_token=$TOKEN" \
  -d "requested_token_type=urn:ietf:params:oauth:token-type:access_token" \
  -d "audience=backend-app" \
  -d "account_id=conta-enriquecida-999" | jq -r '.access_token')

# 3. Validar
echo $NEW_TOKEN | jq -R 'split(".") | .[1] | @base64d | fromjson'
```

### Exemplo 3: Via Header HTTP

```bash
curl -X POST "http://localhost:8080/realms/demo/protocol/openid-connect/token" \
  -H "X-AccountId: conta-via-header-555" \
  -d "grant_type=password" \
  -d "client_id=backend-app" \
  -d "client_secret=backend-secret-123" \
  -d "username=testuser" \
  -d "password=password123"
```

### Validar o Token

Decodifique o `access_token` retornado:

```bash
# Usando jq
echo "$TOKEN" | jq -R 'split(".") | .[1] | @base64d | fromjson'

# Ou usando jwt.io
echo $TOKEN
# Cole em https://jwt.io
```

Verifique se o claim está presente:

```json
{
  "sub": "user-id",
  "email": "testuser@example.com",
  "account_id": "conta-selecionada-789",
  ...
}
```

---

## 🔍 Debug e Logs

### Ver logs do provider

```bash
podman logs -f keycloak | grep "CustomParamMapper"
```

Você verá mensagens como:

```
[CustomParamMapper] Tentando obter 'account_id' de form parameters
[CustomParamMapper] Encontrado em form parameters: conta-selecionada-789
[CustomParamMapper] Valor final de 'account_id': conta-selecionada-789
[CustomParamMapper] account_id -> account_id: conta-selecionada-789
```

### Ver providers carregados

```bash
podman logs keycloak | grep "custom-param-mapper"
```

Deve aparecer:

```
custom-param-mapper (com.keycloak.custom.mapper.CustomParamMapper)
```

---

## 🔧 Troubleshooting

### Provider não aparece no Admin Console

**Causa**: JAR não foi copiado ou Keycloak não foi rebuilt

**Solução**:
```bash
# Verificar se o JAR existe no container
podman exec keycloak ls -lh /opt/keycloak/providers/

# Rebuild do Keycloak
podman exec keycloak /opt/keycloak/bin/kc.sh build
podman restart keycloak
```

---

### Claim não aparece no token

**Causa**: Mapper não está no client scope correto

**Solução**:
1. Verifique se o mapper está adicionado ao **client scope dedicado** do client
2. Confirme que "Add to access token" está ON
3. Verifique os logs para ver se o parâmetro está sendo capturado

---

### Parâmetro sempre null/não encontrado

**Causa**: Parâmetro não está sendo enviado em nenhuma das fontes

**Solução**:
1. Veja os logs detalhados (`podman logs -f keycloak | grep CustomParamMapper`)
2. Confirme que está enviando o parâmetro com o nome correto
3. Teste adicionar um atributo `default_{param_name}` ao usuário como fallback

Exemplo:
```bash
# Via Admin Console ou API
User → Attributes → Add:
  Key: default_account_id
  Value: conta-padrao-123
```

---

## 📊 Casos de Uso

### 1. Multi-Account System
- Usuário tem múltiplas contas
- Frontend envia `account_id` no login
- Backend recebe token com contexto da conta

### 2. Multi-Tenancy
- Aplicação serve múltiplos tenants
- Capture `tenant_id` e adicione ao token
- Backend usa o claim para filtrar dados

### 3. Token Exchange (Self Enrichment)
- Frontend faz login simples
- Backend determina `account_id` por lógica de negócio
- Backend faz token exchange consigo mesmo para adicionar claim

### 4. Custom Business Context
- Capture qualquer informação customizada: `organization_id`, `department_id`, `project_id`
- Configure múltiplos mappers para diferentes parâmetros

---

## 🏗️ Arquitetura Técnica

### Como Funciona

```
1. Usuário faz requisição de token
   ↓
2. Keycloak processa a requisição
   ↓
3. CustomParamMapper.setClaim() é chamado
   ↓
4. extractParameter() busca o valor em:
   - Form parameters
   - Query parameters  
   - HTTP headers
   - User session notes
   - User attributes
   ↓
5. Claim é adicionado ao token
   ↓
6. Token é retornado com o claim
```

### Implementação

O provider implementa as seguintes interfaces do Keycloak SPI:

- `OIDCAccessTokenMapper` - adiciona ao access token
- `OIDCIDTokenMapper` - adiciona ao ID token
- `UserInfoTokenMapper` - adiciona ao userinfo endpoint

---

## 📚 Recursos Adicionais

- **[README Principal](../../README.md)** - Visão geral do projeto
- **[Exemplos de Uso](../../examples/custom-param-mapper/README.md)** - Scripts cURL e Postman collection
- **[Token Exchange Guide](../../examples/custom-param-mapper/TOKEN-EXCHANGE.md)** - Guia de Self Token Exchange
- **[Keycloak Protocol Mappers](https://www.keycloak.org/docs/latest/server_admin/#_protocol-mappers)** - Documentação oficial
- **[Keycloak SPI](https://www.keycloak.org/docs/latest/server_development/)** - Server Development Guide

---

**Desenvolvido com ❤️ para facilitar integrações customizadas com Keycloak**
