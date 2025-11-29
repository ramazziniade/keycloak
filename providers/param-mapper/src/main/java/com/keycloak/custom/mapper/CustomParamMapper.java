package com.keycloak.custom.mapper;

import org.keycloak.models.ClientSessionContext;
import org.keycloak.models.KeycloakSession;
import org.keycloak.models.ProtocolMapperModel;
import org.keycloak.models.UserSessionModel;
import org.keycloak.protocol.oidc.mappers.*;
import org.keycloak.provider.ProviderConfigProperty;
import org.keycloak.representations.IDToken;

import java.util.ArrayList;
import java.util.List;

/**
 * Custom Protocol Mapper genérico para capturar parâmetros customizados
 * de múltiplas fontes e adicioná-los como claims no token JWT.
 *
 * Ordem de prioridade:
 * 1. Form parameters (request body)
 * 2. Query parameters
 * 3. Header HTTP
 * 4. User session note
 * 5. User attribute
 */
public class CustomParamMapper extends AbstractOIDCProtocolMapper
        implements OIDCAccessTokenMapper, OIDCIDTokenMapper, UserInfoTokenMapper {

    public static final String PROVIDER_ID = "custom-param-mapper";

    private static final List<ProviderConfigProperty> configProperties = new ArrayList<>();

    static {
        // Configuração: Nome do parâmetro a ser capturado
        ProviderConfigProperty paramNameProperty = new ProviderConfigProperty();
        paramNameProperty.setName("param.name");
        paramNameProperty.setLabel("Parameter Name");
        paramNameProperty.setHelpText("Nome do parâmetro a ser capturado da requisição (ex: account_id, tenant_id, custom_field)");
        paramNameProperty.setType(ProviderConfigProperty.STRING_TYPE);
        paramNameProperty.setDefaultValue("custom_param");
        configProperties.add(paramNameProperty);

        // Configuração: Nome do claim de destino
        ProviderConfigProperty claimNameProperty = new ProviderConfigProperty();
        claimNameProperty.setName("claim.name");
        claimNameProperty.setLabel("Token Claim Name");
        claimNameProperty.setHelpText("Nome do claim no token JWT (ex: account_id, tenant_id, custom_field)");
        claimNameProperty.setType(ProviderConfigProperty.STRING_TYPE);
        claimNameProperty.setDefaultValue("custom_claim");
        configProperties.add(claimNameProperty);

        // Configuração: Nome do header HTTP (opcional)
        ProviderConfigProperty headerNameProperty = new ProviderConfigProperty();
        headerNameProperty.setName("header.name");
        headerNameProperty.setLabel("HTTP Header Name");
        headerNameProperty.setHelpText("Nome do header HTTP a ser verificado (ex: X-Account-Id, X-Tenant-Id). Deixe em branco para usar 'X-{Parameter Name}'");
        headerNameProperty.setType(ProviderConfigProperty.STRING_TYPE);
        configProperties.add(headerNameProperty);

        OIDCAttributeMapperHelper.addIncludeInTokensConfig(configProperties, CustomParamMapper.class);
    }

    @Override
    public String getDisplayCategory() {
        return TOKEN_MAPPER_CATEGORY;
    }

    @Override
    public String getDisplayType() {
        return "Custom Param Mapper";
    }

    @Override
    public String getHelpText() {
        return "Captura parâmetros customizados de form parameters, query string, headers HTTP, session notes ou user attributes";
    }

    @Override
    public List<ProviderConfigProperty> getConfigProperties() {
        return configProperties;
    }

    @Override
    public String getId() {
        return PROVIDER_ID;
    }

    @Override
    protected void setClaim(IDToken token, ProtocolMapperModel mappingModel,
                            UserSessionModel userSession, KeycloakSession keycloakSession,
                            ClientSessionContext clientSessionCtx) {

        // Obter configurações do mapper
        String paramName = mappingModel.getConfig().getOrDefault("param.name", "custom_param");
        String claimName = mappingModel.getConfig().getOrDefault("claim.name", "custom_claim");
        String headerName = mappingModel.getConfig().get("header.name");
        
        // Se header name não foi especificado, usar padrão X-{ParamName}
        if (headerName == null || headerName.isEmpty()) {
            headerName = "X-" + toPascalCase(paramName);
        }

        String paramValue = extractParameter(keycloakSession, userSession, paramName, headerName);

        if (paramValue != null && !paramValue.isEmpty()) {
            token.getOtherClaims().put(claimName, paramValue);
            System.out.println("[CustomParamMapper] " + paramName + " -> " + claimName + ": " + paramValue);
        } else {
            System.out.println("[CustomParamMapper] Nenhum valor encontrado para: " + paramName);
        }
    }

    /**
     * Converte snake_case ou camelCase para PascalCase
     */
    private String toPascalCase(String input) {
        if (input == null || input.isEmpty()) {
            return input;
        }
        
        String[] parts = input.split("[_-]");
        StringBuilder result = new StringBuilder();
        
        for (String part : parts) {
            if (!part.isEmpty()) {
                result.append(Character.toUpperCase(part.charAt(0)));
                if (part.length() > 1) {
                    result.append(part.substring(1).toLowerCase());
                }
            }
        }
        
        return result.toString();
    }

    /**
     * Extrai o parâmetro de várias fontes possíveis
     */
    private String extractParameter(KeycloakSession session, UserSessionModel userSession, 
                                     String paramName, String headerName) {
        String paramValue = null;

        try {
            var httpRequest = session.getContext().getHttpRequest();

            // 1. Tentar obter do corpo (form parameters)
            if (httpRequest != null && paramValue == null) {
                System.out.println("[CustomParamMapper] Tentando obter '" + paramName + "' de form parameters");
                var formParams = httpRequest.getDecodedFormParameters();
                if (formParams != null && formParams.containsKey(paramName)) {
                    paramValue = formParams.getFirst(paramName);
                    if (paramValue != null) {
                        System.out.println("[CustomParamMapper] Encontrado em form parameters: " + paramValue);
                    }
                }
            }

            // 2. Tentar obter da query string
            if (httpRequest != null && paramValue == null) {
                System.out.println("[CustomParamMapper] Tentando obter '" + paramName + "' de query parameters");
                var uriInfo = httpRequest.getUri();
                if (uriInfo != null) {
                    var queryParams = uriInfo.getQueryParameters();
                    if (queryParams != null && queryParams.containsKey(paramName)) {
                        paramValue = queryParams.getFirst(paramName);
                        if (paramValue != null) {
                            System.out.println("[CustomParamMapper] Encontrado em query parameters: " + paramValue);
                        }
                    }
                }
            }

            // 3. Tentar obter do header HTTP
            if (paramValue == null) {
                System.out.println("[CustomParamMapper] Tentando obter de header: " + headerName);
                var headers = session.getContext().getRequestHeaders();
                if (headers != null) {
                    var headerVals = headers.getRequestHeader(headerName);
                    if (headerVals != null && !headerVals.isEmpty()) {
                        paramValue = headerVals.get(0);
                        if (paramValue != null) {
                            System.out.println("[CustomParamMapper] Encontrado em header: " + paramValue);
                        }
                    }
                }
            }

            // 4. Tentar obter da nota da sessão do usuário
            if (paramValue == null && userSession != null) {
                String sessionNoteKey = "selected-" + paramName.replace("_", "-");
                System.out.println("[CustomParamMapper] Tentando obter de user session note: " + sessionNoteKey);
                paramValue = userSession.getNote(sessionNoteKey);
                if (paramValue != null) {
                    System.out.println("[CustomParamMapper] Encontrado em session note: " + paramValue);
                }
            }

            // 5. Fallback: obter do atributo do usuário
            if (paramValue == null && userSession != null && userSession.getUser() != null) {
                String userAttrKey = "default_" + paramName;
                System.out.println("[CustomParamMapper] Tentando obter de user attribute: " + userAttrKey);
                var user = userSession.getUser();
                var defaultAttr = user.getFirstAttribute(userAttrKey);
                if (defaultAttr != null) {
                    paramValue = defaultAttr;
                    System.out.println("[CustomParamMapper] Encontrado em user attribute: " + paramValue);
                }
            }

        } catch (Exception e) {
            System.err.println("[CustomParamMapper] ERRO ao extrair '" + paramName + "': " + e.getMessage());
            e.printStackTrace();
        }

        if (paramValue != null) {
            System.out.println("[CustomParamMapper] Valor final de '" + paramName + "': " + paramValue);
        } else {
            System.out.println("[CustomParamMapper] Nenhum valor encontrado para '" + paramName + "' em nenhuma fonte");
        }

        return paramValue;
    }
}
