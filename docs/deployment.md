# Deployment Guide

## Overview

SwimClubStats deploys as a Docker container to Azure App Service.
Two environments: **staging** (auto-deploy from main) and **production** (manual approval on tags).

---

## Azure Resources Required

| Resource | Purpose |
|----------|---------|
| Azure Container Registry (ACR) | Store Docker images |
| Azure App Service (Linux, Container) | Run the application |
| Azure Files | Persistent SQLite volume mount |
| Managed Identity | OIDC auth from GitHub Actions |

---

## Initial Azure Setup

### 1. Create Resource Group
```bash
az group create --name rg-swimclubstats --location westeurope
```

### 2. Create Container Registry
```bash
az acr create --resource-group rg-swimclubstats --name swimclubstatsacr --sku Basic
```

### 3. Create App Service Plan
```bash
az appservice plan create --name asp-swimclubstats --resource-group rg-swimclubstats --is-linux --sku B1
```

### 4. Create App Services (Staging + Production)
```bash
# Staging
az webapp create --resource-group rg-swimclubstats --plan asp-swimclubstats --name swimclubstats-staging --deployment-container-image-name swimclubstatsacr.azurecr.io/swimclubstats:latest

# Production
az webapp create --resource-group rg-swimclubstats --plan asp-swimclubstats --name swimclubstats-prod --deployment-container-image-name swimclubstatsacr.azurecr.io/swimclubstats:latest
```

### 5. Configure OIDC Federation with GitHub
```bash
# Create managed identity
az identity create --name id-swimclubstats-deploy --resource-group rg-swimclubstats

# Add federated credential for staging (main branch)
az identity federated-credential create \
  --name github-staging \
  --identity-name id-swimclubstats-deploy \
  --resource-group rg-swimclubstats \
  --issuer https://token.actions.githubusercontent.com \
  --subject repo:JWK/SwimClubStats:ref:refs/heads/main \
  --audiences api://AzureADTokenExchange

# Add federated credential for production (tags)
az identity federated-credential create \
  --name github-production \
  --identity-name id-swimclubstats-deploy \
  --resource-group rg-swimclubstats \
  --issuer https://token.actions.githubusercontent.com \
  --subject repo:JWK/SwimClubStats:environment:production \
  --audiences api://AzureADTokenExchange
```

### 6. Configure SQLite Persistence
Mount Azure Files as persistent storage for the SQLite database:
```bash
az storage account create --name stswimclubstats --resource-group rg-swimclubstats --sku Standard_LRS
az storage share create --account-name stswimclubstats --name swimclubstats-data
az webapp config storage-account add --resource-group rg-swimclubstats --name swimclubstats-prod --custom-id data --storage-type AzureFiles --share-name swimclubstats-data --account-name stswimclubstats --mount-path /app/data
```

---

## Environment Variables

Set on Azure App Service:
```
SwimClubStats__ClubCode=NED.04-003
SwimClubStats__ClubName=Dedemsvaart-AC
SwimClubStats__Database__ConnectionString=Data Source=/app/data/swimclubstats.db
SwimClubStats__Sync__EnableBackgroundSync=true
```

---

## GitHub Secrets

| Secret | Purpose |
|--------|---------|
| `ANTHROPIC_API_KEY` | Claude AI reviews in CI |
| `AZURE_CLIENT_ID` | Managed Identity client ID (for OIDC) |
| `AZURE_TENANT_ID` | Azure AD tenant ID |
| `AZURE_SUBSCRIPTION_ID` | Azure subscription ID |

Note: No Azure client secrets stored — OIDC handles auth.

---

## Local Development

```bash
# Build
MSYS_NO_PATHCONV=1 docker compose build

# Run
MSYS_NO_PATHCONV=1 docker compose up

# Access
open http://localhost:5000/swagger
```
