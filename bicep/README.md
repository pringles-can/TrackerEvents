# Azure Infrastructure - WorkAssignmentTracker

This directory contains Bicep templates to provision the Azure infrastructure for the WorkAssignmentTracker application.

## Prerequisites

- Azure CLI installed and authenticated (`az login`)
- Appropriate permissions to create resources in your subscription
- Bicep CLI installed (`az bicep install` if needed)

## Resources Provisioned

1. **Azure SQL Server & Database**
   - SQL Server with firewall rules
   - SQL Database (Basic tier, 2 GB)
   - Connection string stored in Key Vault

2. **Azure SignalR Service**
   - Standard S1 tier
   - Connection string stored in Key Vault

3. **Azure App Service**
   - Linux App Service Plan (Basic B1)
   - Web App for API hosting (.NET 8)
   - Configured with app settings referencing Key Vault secrets
   - System-assigned managed identity enabled

4. **Azure Maps Account**
   - S0 pricing tier
   - Subscription key stored in Key Vault

5. **Azure Storage Account**
   - Standard LRS
   - Static website hosting enabled for React frontend

6. **Azure Key Vault**
   - Stores connection strings and API keys
   - Access policies for App Service managed identity

## Deployment Steps

### 1. Create Resource Group

```bash
az group create \
  --name rg-workassignmenttracker-dev \
  --location eastus
```

### 2. Prepare Secrets (Optional - for Key Vault references)

If you want to reference secrets from an existing Key Vault in the parameters file, create them first:

```bash
az keyvault secret set \
  --vault-name <your-existing-vault> \
  --name SqlAdminPassword \
  --value "<your-secure-password>"

az keyvault secret set \
  --vault-name <your-existing-vault> \
  --name AzureMapsSubscriptionKey \
  --value "<your-azure-maps-key>"
```

Alternatively, you can deploy with direct parameter values (less secure).

### 3. Deploy Infrastructure

#### Option A: Direct deployment with inline parameters

```bash
az deployment group create \
  --resource-group rg-workassignmenttracker-dev \
  --template-file main.bicep \
  --parameters \
    sqlAdministratorLogin=sqladmin \
    sqlAdministratorPassword="<your-secure-password>" \
    azureMapsSubscriptionKey="<your-azure-maps-key>" \
    environment=dev
```

#### Option B: Using parameters file (update values first)

Edit `parameters.dev.json` and replace placeholder values, then:

```bash
az deployment group create \
  --resource-group rg-workassignmenttracker-dev \
  --template-file main.bicep \
  --parameters @parameters.dev.json
```

### 4. Verify Deployment

After deployment, check the outputs:

```bash
az deployment group show \
  --resource-group rg-workassignmenttracker-dev \
  --name <deployment-name> \
  --query properties.outputs
```

Or view outputs in Azure Portal:

1. Navigate to the Resource Group
2. Click on "Deployments"
3. Select the latest deployment
4. View "Outputs" tab

## Important Notes

### SQL Server Firewall

The template includes a firewall rule that allows Azure services (0.0.0.0). For production, consider:

- Adding specific IP ranges
- Restricting to App Service outbound IPs
- Using Private Endpoints

### Key Vault Access

- The App Service managed identity is granted access to Key Vault secrets
- During deployment, you may need to grant yourself access to create secrets
- After deployment, verify App Service can access secrets


### App Service Configuration

The App Service is pre-configured with:

- Connection string to SQL Database
- SignalR connection string
- Azure Maps key (via Key Vault reference)

### Static Website Hosting

The Storage Account is configured for static website hosting. To deploy the React app:

1. Build the React app: `npm run build`
2. Upload contents of `dist` folder to the `$web` container
3. Use the `staticWebsiteUrl` output as your frontend URL

## Cost Considerations

This template creates resources in Basic/Standard tiers suitable for development/testing:

- **SQL Database**: Basic tier (~$5/month)
- **App Service Plan**: Basic B1 (~$13/month)
- **SignalR Service**: Standard S1 (~$40/month)
- **Azure Maps**: Pay-as-you-go (S0)
- **Storage Account**: ~$0.02/GB/month
- **Key Vault**: Minimal cost

**Estimated monthly cost**: ~$60-80 (varies by usage)

## Troubleshooting

### Deployment Fails - Key Vault Access

If you get access denied errors when creating secrets:

```bash
az keyvault set-policy \
  --name <key-vault-name> \
  --upn <your-email> \
  --secret-permissions get list set delete
```

### App Service Cannot Access Key Vault

Verify the managed identity has proper permissions:

```bash
az keyvault set-policy \
  --name <key-vault-name> \
  --object-id <app-service-principal-id> \
  --secret-permissions get list
```

### SQL Connection Issues

- Verify firewall rules allow your IP or Azure services
- Check that the connection string in App Settings matches Key Vault secret
- Ensure SQL Server TLS version is compatible

## Next Steps

After successful deployment:

1. Verify all resources are created and healthy
2. Test App Service health endpoint
3. Verify Key Vault secrets are accessible
4. Proceed with application code deployment

