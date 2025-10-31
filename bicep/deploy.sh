#!/bin/bash

# Deploy WorkAssignmentTracker Infrastructure
# Usage: ./deploy.sh <resource-group-name> <sql-admin-password> <azure-maps-key> [location]

set -e

RESOURCE_GROUP="${1:-rg-workassignmenttracker-dev}"
SQL_ADMIN_PASSWORD="${2}"
AZURE_MAPS_KEY="${3}"
LOCATION="${4:-eastus}"
ENVIRONMENT="${5:-dev}"

if [ -z "$SQL_ADMIN_PASSWORD" ] || [ -z "$AZURE_MAPS_KEY" ]; then
    echo "Error: SQL admin password and Azure Maps key are required."
    echo "Usage: ./deploy.sh <resource-group> <sql-password> <azure-maps-key> [location] [environment]"
    exit 1
fi

echo "Creating resource group: $RESOURCE_GROUP"
az group create \
    --name "$RESOURCE_GROUP" \
    --location "$LOCATION" \
    --output none

echo "Deploying infrastructure..."
az deployment group create \
    --resource-group "$RESOURCE_GROUP" \
    --template-file main.bicep \
    --parameters \
        environment="$ENVIRONMENT" \
        sqlAdministratorLogin=sqladmin \
        sqlAdministratorPassword="$SQL_ADMIN_PASSWORD" \
        azureMapsSubscriptionKey="$AZURE_MAPS_KEY" \
        location="$LOCATION" \
    --output table

echo ""
echo "Deployment complete!"
echo "View outputs with:"
echo "  az deployment group show --resource-group $RESOURCE_GROUP --name <deployment-name> --query properties.outputs"



