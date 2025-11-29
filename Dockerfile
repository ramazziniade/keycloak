FROM quay.io/keycloak/keycloak:latest

# Habilita a feature de token exchange
ENV KC_FEATURES=token-exchange

# Configura o Keycloak para modo de produção
ENV KC_DB=postgres
ENV KC_HEALTH_ENABLED=true
ENV KC_METRICS_ENABLED=true

# Copia o provider customizado (custom-param-mapper)
COPY --chown=keycloak:keycloak providers/param-mapper/target/custom-param-mapper-1.0.0.jar /opt/keycloak/providers/

# Copia configurações customizadas se necessário
# COPY --chown=keycloak:keycloak themes/ /opt/keycloak/themes/

# Build otimizado do Keycloak
RUN /opt/keycloak/bin/kc.sh build

# Entrypoint
ENTRYPOINT ["/opt/keycloak/bin/kc.sh"]
