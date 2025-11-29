#!/bin/bash

###############################################################################
# Build Script para Custom Param Mapper (Java Provider)
# 
# Este script compila o Java Protocol Mapper customizado e genérico
###############################################################################

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=========================================="
echo "Building Custom Param Mapper JAR (Java)"
echo "=========================================="

# Verificar se Maven está instalado
if ! command -v mvn &> /dev/null; then
    echo "ERROR: Maven não está instalado."
    echo "Instale com: brew install maven"
    exit 1
fi

echo ""
echo "✅ Maven encontrado: $(mvn -version | head -n 1)"

# Limpar builds anteriores
echo ""
echo "Limpando builds anteriores..."
rm -rf target/

# Build do JAR
echo ""
echo "Compilando JAR com Maven..."
mvn clean package

# Verificar se o JAR foi criado
JAR_FILE="target/custom-param-mapper-1.0.0.jar"
if [ -f "$JAR_FILE" ]; then
    echo ""
    echo "=========================================="
    echo "✅ BUILD SUCCESSFUL!"
    echo "=========================================="
    echo ""
    echo "JAR criado em: $JAR_FILE"
    JAR_SIZE=$(du -h "$JAR_FILE" | cut -f1)
    echo "Tamanho: $JAR_SIZE"
    echo ""
    echo "Conteúdo do JAR:"
    jar -tf "$JAR_FILE"
    echo ""
    echo "Para instalar no Keycloak:"
    echo "1. Copie o JAR para /opt/keycloak/providers/"
    echo "2. Reinicie o Keycloak"
    echo ""
    echo "No Docker/Podman, adicione ao Dockerfile:"
    echo "  COPY providers/param-mapper/target/custom-param-mapper-1.0.0.jar /opt/keycloak/providers/"
    echo ""
else
    echo ""
    echo "=========================================="
    echo "❌ BUILD FAILED"
    echo "=========================================="
    exit 1
fi
