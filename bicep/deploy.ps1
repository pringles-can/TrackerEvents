# Deploy WorkAssignmentTracker Infrastructure
# Usage: .\deploy.ps1 -ResourceGroup <name> -SqlAdminPassword <password> -AzureMapsKey <key> [-Location <location>] [-Environment <env>]

param(
    [Parameter(Mandatory=$false)]
    [string]$ResourceGroup = "rg-workassignmenttracker-dev",
    
    [Parameter(Mandatory=$true)]
    [SecureString]$SqlAdminPassword,
    
    [Parameter(Mandatory=$true)]
    [string]$AzureMapsKey,
    
    [Parameter(Mandatory=$false)]
    [string]$Location = "eastus",
    
    [Parameter(Mandatory=$false)]
    [string]$Environment = "dev"
)

# Convert SecureString to plain text for Bicep parameter
$BSTR = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($SqlAdminPassword)
$SqlPasswordPlain = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($BSTR)
[System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($BSTR)

Write-Host "Creating resource group: $ResourceGroup" -ForegroundColor Cyan
az group create `
    --name $ResourceGroup `
    --location $Location `
    --output none

if ($LASTEXITCODE -ne 0) {
    Write-Host "Failed to create resource group" -ForegroundColor Red
    exit 1
}

Write-Host "Deploying infrastructure..." -ForegroundColor Cyan
az deployment group create `
    --resource-group $ResourceGroup `
    --template-file main.bicep `
    --parameters `
        environment=$Environment `
        sqlAdministratorLogin=sqladmin `
        sqlAdministratorPassword=$SqlPasswordPlain `
        azureMapsSubscriptionKey=$AzureMapsKey `
        location=$Location `
    --output table

if ($LASTEXITCODE -ne 0) {
    Write-Host "Deployment failed" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "Deployment complete!" -ForegroundColor Green
Write-Host "View outputs with:" -ForegroundColor Yellow
Write-Host "  az deployment group show --resource-group $ResourceGroup --name <deployment-name> --query properties.outputs" -ForegroundColor Gray



