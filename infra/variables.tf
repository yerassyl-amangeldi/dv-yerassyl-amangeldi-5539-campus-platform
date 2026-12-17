variable "subscription_id" {
  description = "Azure subscription ID"
  type        = string
}

variable "prefix" {
  description = "Variant resource prefix"
  type        = string
  default     = "dv-yerassyl-amangeldi-5539"
}

variable "short_prefix" {
  description = "For resources whose names are limited to 24 characters"
  type        = string
  default     = "dv-yerassyl-5539"
}

variable "location" {
  description = "Region allowed by the Azure for Students policy"
  type        = string
  default     = "swedencentral"
}

variable "vpc_cidr" {
  description = "Variant network CIDR"
  type        = string
  default     = "10.187.0.0/16"
}

variable "vm_size" {
  description = "Size of both k3s VMs"
  type        = string
  default     = "Standard_B2s_v2"
}

variable "backup_retention_days" {
  description = "Variant backup retention"
  type        = number
  default     = 7
}

variable "github_subject_prefix" {
  description = "OIDC subject prefix of the repository (gh api repos/OWNER/REPO/actions/oidc/customization/sub)"
  type        = string
  default     = "repo:yerassyl-amangeldi@198252650/dv-yerassyl-amangeldi-5539-campus-platform@1501031025"
}
