targetScope = 'subscription'

param environmentName string
param location string
param resourceGroupName string
param datadogSite string
@minLength(1)
param webImage string
@secure()
param datadogApiKey string = ''

resource resourceGroup 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: resourceGroupName
  location: location
  tags: {
    'azd-env-name': environmentName
  }
}

module app 'app.bicep' = {
  scope: resourceGroup
  name: 'express-datadog'
  params: {
    environmentName: environmentName
    location: location
    datadogSite: datadogSite
    datadogApiKey: datadogApiKey
    webImage: webImage
  }
}

output AZURE_RESOURCE_GROUP string = resourceGroup.name
output SERVICE_WEB_ENDPOINT_URL string = app.outputs.endpoint
