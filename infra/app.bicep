param environmentName string
param location string
param datadogSite string
param webImage string
@secure()
param datadogApiKey string

var suffix = uniqueString(resourceGroup().id, environmentName)
var shipLogs = !empty(datadogApiKey)
var tags = {
  'azd-env-name': environmentName
}

resource environment 'Microsoft.App/managedEnvironments@2026-07-01' = {
  name: 'cae-dd-${suffix}'
  location: location
  tags: tags
  properties: {
    environmentMode: 'Express'
  }
}

resource app 'Microsoft.App/containerApps@2026-07-01' = {
  name: 'ca-dd-${suffix}'
  location: location
  tags: union(tags, {
    'azd-service-name': 'web'
  })
  properties: {
    environmentId: environment.id
    configuration: {
      ingress: {
        external: true
        targetPort: 8000
      }
      secrets: shipLogs ? [
        {
          name: 'datadog-api-key'
          value: datadogApiKey
        }
      ] : []
    }
    template: {
      containers: [
        {
          name: 'web'
          image: webImage
          resources: {
            cpu: json('0.25')
            memory: '0.5Gi'
          }
          env: concat([
            {
              name: 'DD_LOGS_ENABLED'
              value: shipLogs ? 'true' : 'false'
            }
            {
              name: 'DD_SITE'
              value: datadogSite
            }
            {
              name: 'DD_SERVICE'
              value: 'aca-express-datadog'
            }
            {
              name: 'DD_SOURCE'
              value: 'python'
            }
          ], shipLogs ? [
            {
              name: 'DD_API_KEY'
              secretRef: 'datadog-api-key'
            }
          ] : [])
        }
      ]
      scale: {
        minReplicas: 0
        maxReplicas: 1
      }
    }
  }
}

output endpoint string = 'https://${app.properties.configuration.ingress.fqdn}'
