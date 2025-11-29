#!/bin/bash

###############################################################################
# Build and Deploy - Keycloak com Custom Param Mapper
# 
# Este script automatiza todo o processo de build e deploy do Keycloak
# com o provider customizado.
###############################################################################

set -e

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_ROOT"

echo "=========================================="
echo "🚀 Keycloak Build & Deploy"
echo "=========================================="
echo ""

# Função para exibir mensagens coloridas
print_success() {
    echo "✅ $1"
}

print_error() {
    echo "❌ $1"
}

print_info() {
    echo "ℹ️  $1"
}

print_step() {
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "📌 $1"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
}

# Verificar pré-requisitos
print_step "Verificando pré-requisitos"

# jar (vem com JDK)
if ! command -v jar &> /dev/null; then
    print_error "jar command não está instalado (necessário JDK)"
    echo "Instale com: brew install openjdk"
    exit 1
else
    print_success "jar command instalado: $(which jar)"
fi

# Podman
if ! command -v podman &> /dev/null; then
    print_error "Podman não está instalado"
    echo "Instale com: brew install podman"
    exit 1
else
    print_success "Podman instalado: $(podman --version)"
fi

# Verificar se Podman machine está rodando
if ! podman machine list | grep -q "Currently running"; then
    print_error "Podman machine não está rodando"
    echo "Inicie com: podman machine start"
    exit 1
else
    print_success "Podman machine rodando"
fi

# Build do Custom Provider
print_step "Compilando Custom Provider (Custom Param Mapper)"

cd providers/param-mapper

print_info "Executando build do JAR..."
./build-java.sh > /dev/null 2>&1

JAR_FILE="target/custom-param-mapper-1.0.0.jar"
if [ -f "$JAR_FILE" ]; then
    print_success "JAR criado: $JAR_FILE"
    JAR_SIZE=$(du -h "$JAR_FILE" | cut -f1)
    print_info "Tamanho: $JAR_SIZE"
else
    print_error "Falha ao criar JAR"
    exit 1
fi

cd "$PROJECT_ROOT"

# Parar containers existentes
print_step "Parando containers existentes"

if podman ps -a | grep -q "keycloak"; then
    print_info "Parando containers..."
    podman-compose down
    print_success "Containers parados"
else
    print_info "Nenhum container rodando"
fi

# Build da imagem Docker
print_step "Build da imagem Docker do Keycloak"

print_info "Isso pode levar alguns minutos..."
podman-compose build --no-cache

print_success "Imagem construída com sucesso"

# Iniciar containers
print_step "Iniciando containers"

print_info "Subindo Keycloak e PostgreSQL..."
podman-compose up -d

print_success "Containers iniciados"

# Aguardar Keycloak inicializar
print_step "Aguardando Keycloak inicializar"

print_info "Isso pode levar 30-60 segundos..."

MAX_WAIT=120
ELAPSED=0
while [ $ELAPSED -lt $MAX_WAIT ]; do
    if podman logs keycloak 2>&1 | grep -q "Listening on:"; then
        print_success "Keycloak iniciado com sucesso!"
        break
    fi
    
    sleep 2
    ELAPSED=$((ELAPSED + 2))
    echo -n "."
done

echo ""

if [ $ELAPSED -ge $MAX_WAIT ]; then
    print_error "Timeout aguardando Keycloak iniciar"
    echo ""
    echo "Verifique os logs com: podman logs keycloak"
    exit 1
fi

# Verificar se o provider foi carregado
print_step "Verificando provider customizado"

if podman exec keycloak ls /opt/keycloak/providers/custom-param-mapper-1.0.0.jar &> /dev/null; then
    print_success "JAR do provider encontrado no container"
else
    print_error "JAR do provider NÃO encontrado no container"
    exit 1
fi

# Verificar features habilitadas
print_info "Verificando features habilitadas..."
FEATURES=$(podman exec keycloak env | grep KC_FEATURES || echo "")
if echo "$FEATURES" | grep -q "token-exchange"; then
    print_success "Feature 'token-exchange' habilitada: $FEATURES"
else
    print_error "Feature 'token-exchange' NÃO habilitada"
    echo "Features atuais: $FEATURES"
fi

# Informações finais
print_step "Deploy Completo! 🎉"

echo ""
echo "📋 Informações de Acesso:"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Admin Console: http://localhost:8080/admin"
echo "Usuário:       admin"
echo "Senha:         admin"
echo ""
echo "PostgreSQL:    localhost:5432"
echo "Database:      keycloak"
echo "User:          keycloak"
echo "Password:      keycloak_password"
echo ""
echo "📝 Próximos Passos:"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "1. Acesse o Admin Console"
echo "2. Crie um Realm e Client"
echo "3. Configure o Custom Param Mapper"
echo "4. Teste com os exemplos em examples/custom-param-mapper/"
echo ""
echo "🔍 Ver logs:"
echo "   podman logs -f keycloak"
echo ""
echo "🔍 Ver logs do mapper:"
echo "   podman logs -f keycloak | grep 'CustomParamMapper'"
echo ""
echo "🛑 Parar:"
echo "   podman-compose down"
echo ""
print_success "Tudo pronto! 🚀"
echo ""
