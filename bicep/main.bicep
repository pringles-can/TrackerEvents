@description('The location for all resources')
param location string = resourceGroup().location

@description('The name of the application')
param applicationName string = 'WorkAssignmentTracker'

@description('Environment name (e.g., dev, staging, prod)')
param environment string = 'dev'

@description('Administrator login for Azure SQL Server')
@secure()
param sqlAdministratorLogin string

@description('Administrator password for Azure SQL Server')
@secure()
param sqlAdministratorPassword string

@description('Azure Maps subscription key (will be stored in Key Vault)')
@secure()
param azureMapsSubscriptionKey string

@description('Tags to apply to all resources')
param tags object = {}

var resourcePrefix = '${applicationName}-${environment}'
var sqlServerName = '${resourcePrefix}-sql'
var sqlDatabaseName = '${resourcePrefix}-db'
var signalRServiceName = '${resourcePrefix}-signalr'
var appServicePlanName = '${resourcePrefix}-plan'
var webAppName = '${resourcePrefix}-api'
var mapsAccountName = '${resourcePrefix}-maps'
var storageAccountName = '${toLower(resourcePrefix)}${uniqueString(resourceGroup().id)}'
var keyVaultName = '${resourcePrefix}-kv'

// Azure SQL Server
resource sqlServer 'Microsoft.Sql/servers@2023-05-01-preview' = {
  name: sqlServerName
  location: location
  tags: tags
  properties: {
    administratorLogin: sqlAdministratorLogin
    administratorLoginPassword: sqlAdministratorPassword
    version: '12.0'
    minimalTlsVersion: '1.2'
    publicNetworkAccess: 'Enabled'
  }
}

// Azure SQL Database
resource sqlDatabase 'Microsoft.Sql/servers/databases@2023-05-01-preview' = {
  parent: sqlServer
  name: sqlDatabaseName
  location: location
  tags: tags
  sku: {
    name: 'Basic'
    tier: 'Basic'
  }
  properties: {
    collation: 'SQL_Latin1_General_CP1_CI_AS'
    maxSizeBytes: 2147483648 // 2 GB
    requestedBackupStorageRedundancy: 'Geo'
  }
}

// Firewall rule to allow Azure services
resource sqlFirewallRule 'Microsoft.Sql/servers/firewallRules@2023-05-01-preview' = {
  parent: sqlServer
  name: 'AllowAzureServices'
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
}

// Azure SignalR Service
resource signalRService 'Microsoft.SignalRService/signalR@2023-02-01' = {
  name: signalRServiceName
  location: location
  tags: tags
  sku: {
    name: 'Standard_S1'
    tier: 'Standard'
    capacity: 1
  }
  kind: 'SignalR'
  properties: {
    features: [
      {
        flag: 'ServiceMode'
        value: 'Default'
      }
      {
        flag: 'EnableConnectivityLogs'
        value: 'true'
      }
      {
        flag: 'EnableMessagingLogs'
        value: 'true'
      }
    ]
    cors: {
      allowedOrigins: ['*']
    }
    serverless: {
      connectionTimeoutInSeconds: 30
    }
    upstream: {
      templates: []
    }
    networkACLs: {
      defaultAction: 'Allow'
      publicNetwork: {
        allow: ['ServerConnection', 'ClientConnection']
      }
    }
    publicNetworkAccess: 'Enabled'
    disableLocalAuth: false
    tls: {
      clientCertEnabled: false
    }
  }
}

// Azure App Service Plan
resource appServicePlan 'Microsoft.Web/serverfarms@2023-01-01' = {
  name: appServicePlanName
  location: location
  tags: tags
  kind: 'linux'
  properties: {
    reserved: true
  }
  sku: {
    name: 'B1'
    tier: 'Basic'
    capacity: 1
  }
}

// Azure Web App (API)
resource webApp 'Microsoft.Web/sites@2023-01-01' = {
  name: webAppName
  location: location
  tags: tags
  kind: 'app,linux'
  properties: {
    serverFarmId: appServicePlan.id
    siteConfig: {
      linuxFxVersion: 'DOTNETCORE|8.0'
      alwaysOn: true
      http20Enabled: true
      minTlsVersion: '1.2'
      ftpsState: 'Disabled'
      appSettings: [
        {
          name: 'ASPNETCORE_ENVIRONMENT'
          value: 'Production'
        }
        {
          name: 'ConnectionStrings__Default'
          value: 'Server=tcp:${sqlServer.properties.fullyQualifiedDomainName},1433;Initial Catalog=${sqlDatabaseName};Persist Security Info=False;User ID=${sqlAdministratorLogin};Password=${sqlAdministratorPassword};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;'
        }
        {
          name: 'Azure__SignalR__ConnectionString'
          value: signalRService.listKeys().primaryConnectionString
        }
        {
          name: 'Azure__Maps__Key'
          value: '@Microsoft.KeyVault(SecretUri=${keyVault.properties.vaultUri}secrets/AzureMapsKey/)'
        }
        {
          name: 'WEBSITE_TIME_ZONE'
          value: 'UTC'
        }
      ]
    }
    httpsOnly: true
    clientAffinityEnabled: false
  }
  identity: {
    type: 'SystemAssigned'
  }
}

// Azure Maps Account
resource mapsAccount 'Microsoft.Maps/accounts@2021-12-01-preview' = {
  name: mapsAccountName
  location: location
  tags: tags
  sku: {
    name: 'S0'
  }
  properties: {
    disableLocalAuth: false
  }
}

// Azure Storage Account (for static website hosting)
resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
  properties: {
    accessTier: 'Hot'
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    networkAcls: {
      defaultAction: 'Allow'
      bypass: 'AzureServices'
    }
  }
}

// Static website configuration
resource staticWebsite 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' = {
  parent: storageAccount
  name: 'default'
  properties: {
    staticWebsite: {
      enabled: true
      indexDocument: 'index.html'
      error404Document: 'index.html'
    }
  }
}

// Azure Key Vault
resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: keyVaultName
  location: location
  tags: tags
  properties: {
    tenantId: subscription().tenantId
    sku: {
      name: 'standard'
      family: 'A'
    }
    accessPolicies: [
      {
        tenantId: subscription().tenantId
        objectId: webApp.identity.principalId
        permissions: {
          secrets: ['get', 'list']
        }
      }
    ]
    enabledForDeployment: false
    enabledForTemplateDeployment: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 7
    enableRbacAuthorization: false
    publicNetworkAccess: 'Enabled'
  }
}

// SQL Connection String Secret
resource sqlConnectionStringSecret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' = {
  parent: keyVault
  name: 'SqlConnectionString'
  properties: {
    value: 'Server=tcp:${sqlServer.properties.fullyQualifiedDomainName},1433;Initial Catalog=${sqlDatabaseName};Persist Security Info=False;User ID=${sqlAdministratorLogin};Password=${sqlAdministratorPassword};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;'
  }
}

// Azure Maps Key Secret
resource azureMapsKeySecret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' = {
  parent: keyVault
  name: 'AzureMapsKey'
  properties: {
    value: azureMapsSubscriptionKey
  }
}

// Azure SignalR Connection String Secret
resource signalRConnectionStringSecret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' = {
  parent: keyVault
  name: 'AzureSignalRConnectionString'
  properties: {
    value: signalRService.listKeys().primaryConnectionString
  }
}

// Note: To grant yourself access to Key Vault for managing secrets, run after deployment:
// az keyvault set-policy --name <key-vault-name> --upn <your-email> --secret-permissions get list set delete

// Outputs
output sqlServerName string = sqlServer.name
output sqlServerFqdn string = sqlServer.properties.fullyQualifiedDomainName
output sqlDatabaseName string = sqlDatabase.name
output sqlConnectionString string = '@Microsoft.KeyVault(SecretUri=${keyVault.properties.vaultUri}secrets/SqlConnectionString/)'
output signalRServiceName string = signalRService.name
output signalRConnectionString string = '@Microsoft.KeyVault(SecretUri=${keyVault.properties.vaultUri}secrets/AzureSignalRConnectionString/)'
output webAppName string = webApp.name
output webAppUrl string = 'https://${webApp.properties.defaultHostName}'
output mapsAccountName string = mapsAccount.name
output mapsSubscriptionKey string = '@Microsoft.KeyVault(SecretUri=${keyVault.properties.vaultUri}secrets/AzureMapsKey/)'
output storageAccountName string = storageAccount.name
output staticWebsiteUrl string = storageAccount.properties.primaryEndpoints.web
output keyVaultName string = keyVault.name
output keyVaultUri string = keyVault.properties.vaultUri

