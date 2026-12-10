variable "subscription_id" {
  type        = string
  description = "Azure subscription ID"
}

variable "location" {
  type        = string
  description = "Azure region"
  default     = "uksouth"
}

variable "state_storage_account_name" {
  type        = string
  description = "Globally unique, 3-24 lowercase letters and numbers"
}

variable "acr_name" {
  type        = string
  description = "Globally unique, letters and numbers only"
}

variable "dns_zone_name" {
  type        = string
  description = "Subdomain delegated to Azure DNS"
  default     = "labs.haashimdevops.co.uk"
}

variable "github_subject_prefix" {
  type        = string
  description = "repo:OWNER@OWNER_ID/REPO@REPO_ID"
}
