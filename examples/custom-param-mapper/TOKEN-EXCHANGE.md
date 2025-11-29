# Token Exchange com Custom Param Mapper

Guia completo para fazer **Self Token Exchange** - o backend troca um token com ele mesmo para adicionar claims customizados.

---

## 📖 [← Voltar para Exemplos](./README.md) | [Ver README Principal](../../README.md)

---

## 🎯 O Que é Self Token Exchange?

**Self Token Exchange** é quando um client troca um token **consigo mesmo** para adicionar ou modificar informações (claims) no token.

### Por Que Usar?

1. **Enriquecer tokens** - Adicionar contexto dinâmico (account_id, tenant_id, etc.)
2. **Separação de responsabilidades** - Frontend faz login simples, backend adiciona contexto
3. **Flexibilidade** - Adicionar claims baseado em lógica de negócio

### Fluxo Completo

```
1. Usuario → Backend: Login (username + password)
   Backend → Keycloak: Direct Grant
   Keycloak → Backend: Token A (SEM account_id)

2. Backend determina account_id (lógica de negócio)

3. Backend → Keycloak: Token Exchange
   - subject_token: Token A
   - audience: backend-app (ele mesmo)
   - account_id: conta-123
   
4. Keycloak → Backend: Token B (COM account_id)

5. Backend → Usuario: Token B
```

---

## 🔧 Configuração

### Pré-requisitos

- Keycloak rodando com Custom Param Mapper
- Client configurado (ex: `backend-app`)
- Fine-grained permissions habilitadas

### Habilitar Self Token Exchange

```bash
source config.env

# Obter admin token
ADMIN_TOKEN=$(curl -s -X POST "${KEYCLOAK_URL}/realms/master/protocol/openid-connect/token" \
  -d "username=admin" \
  -d "password=admin" \
  -d "grant_type=password" \
  -d "client_id=admin-cli" | jq -r '.access_token')

# Habilitar fine-grained permissions
curl -X PUT "${KEYCLOAK_URL}/admin/realms/${REALM_NAME}/clients/${BACKEND_UUID}/management/permissions" \
  -H "Authorization: Bearer ${ADMIN_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{"enabled": true}'

# Criar policy permitindo self-exchange
curl -X POST "${KEYCLOAK_URL}/admin/realms/${REALM_NAME}/clients/${BACKEND_UUID}/authz/resource-server/policy/client" \
  -H "Authorization: Bearer ${ADMIN_TOKEN}" \
  -H "Content-Type: application/json" \
  -d "{
    \"name\": \"allow-self-exchange\",
    \"clients\": [\"${BACKEND_UUID}\"]
  }"
```

---

## 🧪 Teste com cURL

### Passo 1: Login Normal (sem account_id)

```bash
source config.env

# Usuario faz login normalmente
ORIGINAL_TOKEN=$(curl -s -X POST "${KEYCLOAK_URL}/realms/${REALM_NAME}/protocol/openid-connect/token" \
  -d "grant_type=password" \
  -d "client_id=${BACKEND_CLIENT_ID}" \
  -d "client_secret=${BACKEND_CLIENT_SECRET}" \
  -d "username=${TEST_USERNAME}" \
  -d "password=${TEST_PASSWORD}" \
  | jq -r '.access_token')

echo "Token original obtido"
```

### Passo 2: Token Exchange (adicionar account_id)

```bash
# Backend faz token exchange CONSIGO MESMO
ENRICHED_TOKEN=$(curl -s -X POST "${KEYCLOAK_URL}/realms/${REALM_NAME}/protocol/openid-connect/token" \
  -d "grant_type=urn:ietf:params:oauth:grant-type:token-exchange" \
  -d "client_id=${BACKEND_CLIENT_ID}" \
  -d "client_secret=${BACKEND_CLIENT_SECRET}" \
  -d "subject_token=${ORIGINAL_TOKEN}" \
  -d "requested_token_type=urn:ietf:params:oauth:token-type:access_token" \
  -d "audience=${BACKEND_CLIENT_ID}" \
  -d "account_id=conta-enriquecida-123" \
  | jq -r '.access_token')

echo "Token enriquecido obtido"
```

### Passo 3: Verificar Claim

```bash
# Decodificar e verificar
python3 -c "
import sys, json, base64
payload = sys.argv[1].split('.')[1]
payload += '=' * (4 - len(payload) % 4)
decoded = json.loads(base64.urlsafe_b64decode(payload))
print('account_id:', decoded.get('account_id', 'NÃO ENCONTRADO'))
" "$ENRICHED_TOKEN"
```

---

## 💻 Implementação no Backend .NET

### Service de Token Enrichment

```csharp
public class TokenEnrichmentService
{
    private readonly HttpClient _httpClient;
    private readonly IConfiguration _config;

    public async Task<string> EnrichTokenWithAccountIdAsync(
        string originalToken, 
        string accountId)
    {
        var tokenEndpoint = _config["Keycloak:TokenEndpoint"];
        var clientId = _config["Keycloak:ClientId"];
        var clientSecret = _config["Keycloak:ClientSecret"];

        var parameters = new Dictionary<string, string>
        {
            { "grant_type", "urn:ietf:params:oauth:grant-type:token-exchange" },
            { "client_id", clientId },
            { "client_secret", clientSecret },
            { "subject_token", originalToken },
            { "requested_token_type", "urn:ietf:params:oauth:token-type:access_token" },
            { "audience", clientId }, // Self-exchange!
            { "account_id", accountId } // Custom param
        };

        var content = new FormUrlEncodedContent(parameters);
        var response = await _httpClient.PostAsync(tokenEndpoint, content);

        if (!response.IsSuccessStatusCode)
        {
            throw new Exception("Falha no token exchange");
        }

        var responseContent = await response.Content.ReadAsStringAsync();
        var tokenResponse = JsonSerializer.Deserialize<TokenResponse>(responseContent);

        return tokenResponse.AccessToken;
    }
}
```

### Controller com Token Enrichment

```csharp
[HttpPost("login-with-account")]
public async Task<ActionResult> LoginWithAccount([FromBody] LoginRequest request)
{
    // 1. Login normal
    var loginResponse = await _authService.LoginAsync(new LoginRequest
    {
        Username = request.Username,
        Password = request.Password
    });

    // 2. Backend determina account_id (lógica de negócio)
    var accountId = await _businessLogic.DetermineAccountIdAsync(request.Username);

    // 3. Enriquecer token com account_id
    var enrichedToken = await _enrichmentService.EnrichTokenWithAccountIdAsync(
        loginResponse.AccessToken,
        accountId
    );

    // 4. Retornar token enriquecido
    return Ok(new
    {
        access_token = enrichedToken,
        account_id = accountId
    });
}
```

---

## 📊 Comparação: Direct Grant vs Token Exchange

| Aspecto | Direct Grant com Param | Token Exchange |
|---------|------------------------|----------------|
| **Quando adiciona claim** | No login inicial | Depois do login |
| **Flexibilidade** | Frontend envia param | Backend decide dinamicamente |
| **Complexidade** | Simples | Requer configuração extra |
| **Casos de uso** | Parâmetro conhecido no login | Parâmetro determinado por lógica |

---

## ✅ Quando Usar Cada Abordagem

### Use Direct Grant com Param (Simples)

```bash
# Usuario seleciona conta no frontend
curl -d "account_id=conta-selecionada" ...
```

**Quando:**
- Usuario escolhe o parâmetro
- Valor conhecido no momento do login
- Fluxo mais simples

### Use Token Exchange (Avançado)

```bash
# Backend determina conta baseado em regras
TOKEN=$(curl login...) 
NEW_TOKEN=$(curl exchange -d "account_id=$calculated_id" ...)
```

**Quando:**
- Backend precisa determinar o valor
- Lógica de negócio complexa
- Múltiplas fontes de dados
- Contexto dinâmico

---

## 🔍 Debug e Troubleshooting

### Ver logs do Token Exchange

```bash
podman logs -f keycloak | grep -E "exchange|CustomParamMapper"
```

### Erros Comuns

**Erro:** `invalid_client` ou `access_denied`

**Causa:** Fine-grained permissions não habilitadas ou policy não configurada

**Solução:** Execute os comandos de configuração acima

---

**Erro:** Token exchange retorna token SEM account_id

**Causa:** Custom Param Mapper não está configurado no client scope

**Solução:** Adicione o mapper manualmente no Admin Console

---

## 📚 Links Relacionados

- [← README dos Exemplos](./README.md)
- [← README Principal](../../README.md)
- [← Documentação do Provider](../../providers/param-mapper/README.md)

---

**Desenvolvido com ❤️ para facilitar integrações com Keycloak**
