# Keycloak com Token Exchange + PostgreSQL

Configuração do Keycloak com a feature de Token Exchange habilitada, usando Podman e PostgreSQL.

## 📋 Pré-requisitos

- Podman instalado (já configurado na versão 4.6.2)
- macOS

## 🚀 Iniciando o Ambiente

### 1. Iniciar a máquina virtual do Podman

```bash
podman machine start
```

Aguarde até que a máquina esteja completamente iniciada. Você pode verificar o status com:

```bash
podman machine list
```

### 2. Construir e iniciar os containers

```bash
podman-compose up -d --build
```

Ou, se preferir usar o comando nativo do Podman:

```bash
podman compose up -d --build
```

**Flags:**
- `-d`: Executa em background (modo detached)
- `--build`: Reconstrói a imagem do Keycloak

### 3. Verificar se os containers estão rodando

```bash
podman ps
```

Você deve ver dois containers:
- `keycloak` (porta 8080)
- `keycloak-postgres` (porta 5432)

### 4. Acompanhar os logs

```bash
# Todos os containers
podman-compose logs -f

# Apenas o Keycloak
podman logs -f keycloak

# Apenas o PostgreSQL
podman logs -f keycloak-postgres
```

## 🔑 Acessando o Keycloak

Aguarde alguns segundos até o Keycloak inicializar completamente. Depois acesse:

**URL:** http://localhost:8080

**Credenciais de Admin:**
- Usuário: `admin`
- Senha: `admin`

### Console de Administração

Acesse: http://localhost:8080/admin

## 🔄 Token Exchange

A feature de Token Exchange já está habilitada! Para configurá-la:

1. Acesse o Admin Console
2. Selecione seu realm
3. Vá em **Clients** → Selecione o client
4. Em **Settings**, habilite **Service Accounts Enabled**
5. Em **Service Account Roles**, adicione as roles necessárias para token exchange

## 🗄️ PostgreSQL

**Conexão local:**
- Host: `localhost`
- Porta: `5432`
- Database: `keycloak`
- Usuário: `keycloak`
- Senha: `keycloak_password`

**Conectar via linha de comando:**

```bash
podman exec -it keycloak-postgres psql -U keycloak -d keycloak
```

## 🛠️ Comandos Úteis

### Parar os containers (sem remover)

```bash
podman-compose stop
```

### Reiniciar os containers

```bash
podman-compose restart
```

### Ver logs em tempo real

```bash
podman-compose logs -f
```

### Reconstruir e reiniciar

```bash
podman-compose up -d --build --force-recreate
```

### Acessar shell do Keycloak

```bash
podman exec -it keycloak bash
```

## 🧹 Destruindo o Ambiente

### Opção 1: Parar e remover containers (mantém volumes)

```bash
podman-compose down
```

### Opção 2: Remover tudo incluindo volumes (APAGA DADOS)

```bash
podman-compose down -v
```

**Flags:**
- `-v` ou `--volumes`: Remove os volumes (apaga o banco de dados)

### Opção 3: Limpeza completa do sistema

```bash
# Remove todos os containers parados
podman container prune -f

# Remove todas as imagens não utilizadas
podman image prune -a -f

# Remove todos os volumes não utilizados
podman volume prune -f

# Remove todas as networks não utilizadas
podman network prune -f
```

### Parar a máquina virtual do Podman

```bash
podman machine stop
```

## 🔧 Troubleshooting

### Container não inicia

```bash
# Ver logs detalhados
podman logs keycloak

# Verificar saúde do PostgreSQL
podman exec keycloak-postgres pg_isready -U keycloak
```

### Porta já em uso

Se a porta 8080 ou 5432 já estiver em uso, edite o `docker-compose.yml` e altere as portas:

```yaml
ports:
  - "8081:8080"  # Para Keycloak
  # ou
  - "5433:5432"  # Para PostgreSQL
```

### Resetar completamente

```bash
podman-compose down -v
podman system prune -a -f --volumes
podman-compose up -d --build
```

### Problemas com Podman Machine

```bash
# Reiniciar a máquina
podman machine stop
podman machine start

# Se persistir, recriar a máquina (CUIDADO: perde todos os dados)
podman machine stop
podman machine rm
podman machine init
podman machine start
```

## 📚 Referências

- [Keycloak Documentation](https://www.keycloak.org/documentation)
- [Token Exchange Documentation](https://www.keycloak.org/docs/latest/securing_apps/#_token-exchange)
- [Podman Documentation](https://docs.podman.io/)

## 📝 Notas

- Os dados do PostgreSQL são persistidos no volume `postgres_data`
- Em ambiente de produção, altere as senhas padrão
- Use `start` ao invés de `start-dev` para modo de produção
- Configure HTTPS para produção
