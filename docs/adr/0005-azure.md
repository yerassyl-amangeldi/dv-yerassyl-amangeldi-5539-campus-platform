# 0005. Azure instead of AWS/GCP

**Decision:** use Azure for Students (the subscription with free credit that was available).

**Mapping:** VPC → VNet, Security Group → NSG, ECR → ACR, S3 → Blob Storage, Secrets Manager → Key Vault,
CloudWatch Logs → Log Analytics, instance role → managed identity, OIDC → federated credential.

**Note:** the assignment lists the AWS and GCP tracks only.
