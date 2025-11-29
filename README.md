# Keycloak com Custom Param Mapper

Implementação customizada do Keycloak 26.4.4 com **Custom Param Mapper** - um Protocol Mapper genérico que captura parâmetros customizados de múltiplas fontes e os adiciona como claims no token JWT.

## 📋 Índice

- [Visão Geral](#visão-geral)
- [Início Rápido](#início-rápido)
- [Arquitetura](#arquitetura)
- [Documentação](#documentação)
- [Estrutura do Projeto](#estrutura-do-projeto)

---

## 🎯 Visão Geral

Este projeto fornece:

1. **Keycloak Containerizado** - Imagem Docker customizada com PostgreSQL
2. **Custom Param Mapper** - Provider Java para mapear parâmetros customizados em claims
3. **Token Exchange** - Configurado para self-exchange e enrichment de tokens
4. **Exemplos Práticos** - Scripts e collection Postman para testes

### O Que é o Custom Param Mapper?

Um **Protocol Mapper genérico** que permite capturar **qualquer parâmetro** de múltiplas fontes e adicioná-lo como claim no token JWT.

**Fontes de captura (ordem de prioridade):**
1. Form parameters (body da requisição)
2. Query parameters (URL)
3. HTTP Headers
4. User session notes
5. User attributes (fallback)

**Exemplo de uso:**
```bash
# Enviar account_id no login
curl -d "account_id=conta-123" ... → Token contém: { "account_id": "conta-123" }

# Enviar via header
curl -H "X-AccountId: conta-456" ... → Token contém: { "account_id": "conta-456" }

# Sem enviar nada, usa user attribute (fallback)
curl ... → Token contém: { "account_id": "conta-default" }
```

---

## 🚀 Início Rápido

### Pré-requisitos

- Docker ou Podman instalado
- Maven instalado (para compilar o provider)
- JDK 17+ instalado
- (Opcional) jq para testes via cURL

### 1. Clone e Build

```bash
# Clone o repositório
cd keycloak

# Compile o Custom Param Mapper
cd providers/param-mapper
./build-java.sh

# Volte para a raiz
cd ../..
```

### 2. Inicie o Keycloak

```bash
# Com Docker Compose
docker-compose up -d --build

# Ou com Podman Compose
podman-compose up -d --build
```

**Aguarde ~30-60 segundos** para o Keycloak inicializar.

### 3. Acesse o Admin Console

```
URL: http://localhost:8080/admin
Usuário: admin
Senha: admin
```

### 4. Configure o Mapper

Siga o [Guia de Configuração do Provider](./providers/param-mapper/README.md) para adicionar o Custom Param Mapper ao seu client.

### 5. Teste

```bash
# Execute os exemplos
cd examples/custom-param-mapper
./setup-complete.sh
```

---

## 🏗️ Arquitetura

### Componentes

```
┌─────────────────────────────────────────────────────────────┐
│                         Docker Host                         │
│                                                             │
│  ┌──────────────────────┐      ┌──────────────────────┐   │
│  │   PostgreSQL 15      │      │   Keycloak 26.4.4    │   │
│  │   (Database)         │◄─────┤   + Custom Provider  │   │
│  │   Port: 5432         │      │   Port: 8080         │   │
│  └──────────────────────┘      └──────────────────────┘   │
│                                          │                  │
│                                          │                  │
│                                 ┌────────▼─────────┐       │
│                                 │ Custom Param     │       │
│                                 │ Mapper Provider  │       │
│                                 │ (JAR)            │       │
│                                 └──────────────────┘       │
└─────────────────────────────────────────────────────────────┘
```

### Fluxo de Token com Custom Param

```
1. Cliente → POST /token
   Body: account_id=conta-123
   
2. Keycloak → Custom Param Mapper
   ├─ Busca "account_id" em form parameters ✓
   ├─ Adiciona ao token como claim
   
3. Keycloak → Cliente
   Token: { "account_id": "conta-123", ... }
```

---

## 📚 Documentação

### Documentação Principal

- **[Guia do Custom Param Mapper](./providers/param-mapper/README.md)** - Documentação completa do provider
- **[Exemplos de Uso](./examples/custom-param-mapper/README.md)** - Exemplos práticos e testes
- **[Guia de Token Exchange](./examples/custom-param-mapper/TOKEN-EXCHANGE.md)** - Self-exchange para enrichment

### Guias Rápidos

- [Como adicionar o mapper no Admin Console](./providers/param-mapper/README.md#configuração-no-keycloak-admin-console)
- [Casos de uso reais](./providers/param-mapper/README.md#casos-de-uso)
- [Troubleshooting](./providers/param-mapper/README.md#troubleshooting)

---

## 📂 Estrutura do Projeto

```
keycloak/
├── README.md                          # Este arquivo
├── Dockerfile                         # Imagem Keycloak customizada
├── docker-compose.yml                 # Orquestração de containers
│
├── providers/                         # Custom providers
│   └── param-mapper/
│       ├── README.md                  # Documentação do provider
│       ├── src/                       # Código Java
│       │   └── main/java/com/keycloak/custom/mapper/
│       │       └── CustomParamMapper.java
│       ├── pom.xml                    # Maven config
│       ├── build-java.sh              # Script de build
│       └── target/                    # JAR compilado
│           └── custom-param-mapper-1.0.0.jar
│
└── examples/                          # Exemplos práticos
    └── custom-param-mapper/
        ├── README.md                  # Guia de exemplos
        ├── TOKEN-EXCHANGE.md          # Guia de token exchange
        ├── setup-complete.sh          # Setup automatizado
        ├── Keycloak-Custom-Param-Mapper.postman_collection.json
        └── config.env                 # Configurações (gerado)
```

---

## 🐳 Docker & Docker Compose

### Dockerfile

Cria uma imagem customizada do Keycloak com:
- Base: `quay.io/keycloak/keycloak:latest` (26.4.4)
- Features habilitadas: `token-exchange`
- Database: PostgreSQL
- Provider customizado: `custom-param-mapper-1.0.0.jar` incluído

**Build manual:**
```bash
docker build -t custom-keycloak .
```

### Docker Compose

Define 2 serviços:

**1. PostgreSQL:**
- Imagem: `postgres:15-alpine`
- Port: `5432:5432`
- Credenciais: `keycloak` / `keycloak_password`
- Volume persistente: `postgres_data`

**2. Keycloak:**
- Build: Custom Dockerfile
- Port: `8080:8080`
- Mode: `start-dev` (desenvolvimento)
- Admin: `admin` / `admin`

**Comandos úteis:**
```bash
# Iniciar
docker-compose up -d

# Ver logs
docker-compose logs -f keycloak

# Parar
docker-compose down

# Rebuild completo
docker-compose down && docker-compose up -d --build
```

---

## 🔧 Configuração do Custom Param Mapper

### 1. Via Admin Console (Manual)

Veja o [guia completo aqui](./providers/param-mapper/README.md#configuração-no-keycloak-admin-console).

**Resumo:**
1. Clients → Seu Client → Client scopes
2. Clique no scope dedicated
3. Add mapper → By configuration → **Custom Param Mapper**
4. Configure:
   - **Parameter Name**: `account_id` (ou qualquer nome)
   - **Token Claim Name**: `account_id` (nome no token)
   - **HTTP Header Name**: *(opcional)*

### 2. Via Script Automatizado

```bash
cd examples/custom-param-mapper
./setup-complete.sh
```

Cria automaticamente:
- Realm `demo`
- Clients `backend-app` e `frontend-app`
- Usuário `testuser`
- Mapper configurado

---

## 🧪 Testes e Exemplos

### Teste Rápido com cURL

```bash
# 1. Faça login com account_id
curl -X POST "http://localhost:8080/realms/demo/protocol/openid-connect/token" \
  -d "grant_type=password" \
  -d "client_id=backend-app" \
  -d "client_secret=backend-secret-123" \
  -d "username=testuser" \
  -d "password=password123" \
  -d "account_id=minha-conta-123" | jq

# 2. Decodifique o token em https://jwt.io
# Procure pelo claim: "account_id": "minha-conta-123"
```

### Collection Postman

Importe a collection em `examples/custom-param-mapper/Keycloak-Custom-Param-Mapper.postman_collection.json`

**Requests incluídas:**
1. Login com account_id
2. Login sem account_id (usa fallback)
3. Login com header HTTP
4. Token exchange

Cada request tem **testes automatizados** que validam os claims.

---

## 📖 Casos de Uso

### 1. Multi-Account Selection

Usuário tem múltiplas contas e seleciona qual usar:

```bash
# Frontend envia qual conta o usuário selecionou
-d "account_id=conta-empresa-123"

# Token recebido contém
{ "account_id": "conta-empresa-123" }
```

### 2. Multi-Tenancy SaaS

Aplicação SaaS com múltiplos tenants:

```bash
# Backend adiciona tenant_id ao token
-d "tenant_id=tenant-acme-corp"

# Token contém
{ "tenant_id": "tenant-acme-corp" }
```

### 3. Token Exchange Self

Backend enriquece token adicionando contexto:

```bash
# 1. Usuario faz login normal
TOKEN=$(curl ... | jq -r '.access_token')

# 2. Backend faz token exchange adicionando account_id
NEW_TOKEN=$(curl -d "grant_type=urn:ietf:params:oauth:grant-type:token-exchange" \
  -d "subject_token=$TOKEN" \
  -d "account_id=enriched-123" ...)

# 3. Novo token contém account_id
```

Veja o [guia completo de Token Exchange](./examples/custom-param-mapper/TOKEN-EXCHANGE.md).

---

## 🔍 Troubleshooting

### Mapper não aparece na lista

**Problema:** Custom Param Mapper não aparece em "Add mapper → By configuration"

**Solução:**
```bash
# 1. Verificar se JAR está no container
docker exec keycloak ls -la /opt/keycloak/providers/

# 2. Verificar logs
docker logs keycloak | grep -i custom

# 3. Rebuild se necessário
docker-compose down && docker-compose up -d --build
```

### Token não contém o claim

**Problema:** Token não contém `account_id`

**Checklist:**
- [ ] Mapper foi adicionado ao Client Scope?
- [ ] "Add to access token" está ON?
- [ ] Você está enviando o parâmetro na request?
- [ ] Logs mostram execução do mapper?

**Debug:**
```bash
# Ver logs do mapper
docker logs -f keycloak | grep CustomParamMapper
```

### Mais troubleshooting

Veja a [seção completa de troubleshooting](./providers/param-mapper/README.md#troubleshooting).

---

## 🎯 Próximos Passos

Depois de subir o Keycloak:

1. ✅ [Adicionar o Custom Param Mapper](./providers/param-mapper/README.md#configuração-no-keycloak-admin-console)
2. ✅ [Testar com os exemplos](./examples/custom-param-mapper/README.md)
3. ✅ [Configurar Token Exchange](./examples/custom-param-mapper/TOKEN-EXCHANGE.md)
4. ✅ Integrar com seu backend .NET
5. ✅ Configurar para produção

---

## 📄 Licença

Este projeto é fornecido como exemplo educacional.

---

## 🤝 Contribuindo

Para melhorias ou correções:
1. Fork o projeto
2. Crie uma branch com sua feature
3. Commit suas mudanças
4. Push para a branch
5. Abra um Pull Request

---

## 📧 Suporte

Para dúvidas ou problemas:
- Veja a documentação em `/providers/param-mapper/README.md`
- Consulte os exemplos em `/examples/custom-param-mapper/README.md`
- Abra uma issue no repositório

---

**Desenvolvido com ❤️ para facilitar integrações com Keycloak**
