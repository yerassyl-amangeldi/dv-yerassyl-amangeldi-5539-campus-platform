#!/usr/bin/env bash
# Creates the storage account for the remote Terraform state (run once).
set -euo pipefail
usage() { echo "usage: $0 [location]" >&2; exit 2; }
[[ ${1:-} == -h ]] && usage
LOC=${1:-swedencentral}
RG=dv-yerassyl-amangeldi-5539-tfstate-rg
SA=dvyerassyl5539tf
az group create -n "$RG" -l "$LOC" -o none
az storage account create -n "$SA" -g "$RG" -l "$LOC" --sku Standard_LRS \
  --min-tls-version TLS1_2 --allow-blob-public-access false -o none
KEY=$(az storage account keys list -n "$SA" -g "$RG" --query '[0].value' -o tsv)
az storage container create -n tfstate --account-name "$SA" --account-key "$KEY" -o none
echo "state storage ready: $SA/tfstate"
