#!/usr/bin/env bash
# ==============================================================================
# Script: init-backend.sh
# Purpose: Bootstrap Azure Storage Account & Blob Container for Terraform Remote State
# ==============================================================================

set -euo pipefail

ENV=${1:-"prod"}
LOCATION=${2:-"eastus"}
SUBSCRIPTION_ID=${3:-}
MODE=${4:-}

case "$ENV" in
  dev|staging|prod) ;;
  *) echo "Environment must be dev, staging or prod" >&2; exit 2 ;;
esac
if [[ -n "$MODE" && "$MODE" != "--dry-run" ]]; then
  echo "Usage: $0 [environment] [location] [subscription-id] [--dry-run]" >&2
  exit 2
fi
if [[ "$MODE" != "--dry-run" && -z "$SUBSCRIPTION_ID" ]]; then
  SUBSCRIPTION_ID=$(az account show --query id -o tsv)
fi


RESOURCE_GROUP_NAME="rg-terraform-state-${ENV}"
STORAGE_ACCOUNT_NAME="sttfstate${ENV}$(od -An -N4 -tx1 /dev/urandom | tr -d '[:space:]')"
CONTAINER_NAME="tfstate"

echo "=========================================================="
echo " Bootstrapping Terraform Remote Backend for [${ENV}]"
echo " Location:          ${LOCATION}"
echo " Resource Group:     ${RESOURCE_GROUP_NAME}"
echo " Storage Account:    ${STORAGE_ACCOUNT_NAME}"
echo " Container Name:     ${CONTAINER_NAME}"
echo "=========================================================="

if [[ "$MODE" == "--dry-run" ]]; then
  echo "Dry run: no Azure CLI commands executed; no resources created."
  echo "Subscription: ${SUBSCRIPTION_ID:-current CLI subscription at execution}"
  exit 0
fi

if [[ -z "$SUBSCRIPTION_ID" ]]; then
  echo "Could not resolve an Azure subscription" >&2
  exit 2
fi

# 1. Create Resource Group
echo "Creating Resource Group..."
az group create \
  --subscription "${SUBSCRIPTION_ID}" \
  --name "${RESOURCE_GROUP_NAME}" \
  --location "${LOCATION}" \
  --tags Environment="${ENV}" ManagedBy="BootstrapScript" Project="Azure-Landing-Zone"

# 2. Create Storage Account (Standard_GRS with TLS 1.2 and blob encryption)
echo "Creating Storage Account..."
az storage account create \
  --subscription "${SUBSCRIPTION_ID}" \
  --name "${STORAGE_ACCOUNT_NAME}" \
  --resource-group "${RESOURCE_GROUP_NAME}" \
  --location "${LOCATION}" \
  --sku "Standard_GRS" \
  --kind "StorageV2" \
  --min-tls-version "TLS1_2" \
  --allow-blob-public-access false \
  --enable-hierarchical-namespace false \
  --tags Environment="${ENV}" ManagedBy="BootstrapScript" Project="Azure-Landing-Zone"

# 3. Create Blob Container
echo "Creating Blob Container..."
az storage container create \
  --subscription "${SUBSCRIPTION_ID}" \
  --name "${CONTAINER_NAME}" \
  --account-name "${STORAGE_ACCOUNT_NAME}" \
  --auth-mode login

# 4. Enable Blob Versioning and Soft Delete
echo "Enabling Blob Versioning & Soft Delete for disaster recovery..."
az storage account blob-service-properties update \
  --subscription "${SUBSCRIPTION_ID}" \
  --account-name "${STORAGE_ACCOUNT_NAME}" \
  --resource-group "${RESOURCE_GROUP_NAME}" \
  --enable-versioning true \
  --enable-delete-retention true \
  --delete-retention-days 14

echo "=========================================================="
echo " Remote State Backend created successfully!"
echo " Use the following for 'terraform init':"
echo "   terraform init \\"
echo "     -backend-config=\"resource_group_name=${RESOURCE_GROUP_NAME}\" \\"
echo "     -backend-config=\"storage_account_name=${STORAGE_ACCOUNT_NAME}\" \\"
echo "     -backend-config=\"container_name=${CONTAINER_NAME}\" \\"
echo "     -backend-config=\"key=landingzone.${ENV}.tfstate\""
echo "=========================================================="

