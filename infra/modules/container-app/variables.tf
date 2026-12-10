variable "name_prefix" {
  type        = string
  description = "Prefix for names"
}

variable "resource_group_name" {
  type        = string
  description = "Resource group"
}

variable "location" {
  type        = string
  description = "Region"
}

variable "image" {
  type        = string
  description = "Full image reference"
}

variable "registry_server" {
  type        = string
  description = "ACR login server"
}

variable "pull_identity_id" {
  type        = string
  description = "Identity used to pull"
}

variable "container_port" {
  type        = number
  description = "App port"
}

variable "health_check_path" {
  type        = string
  description = "Health endpoint"
}

variable "log_retention_in_days" {
  type        = number
  description = "Log retention"
}

variable "tags" {
  type        = map(string)
  description = "Tags"
}

