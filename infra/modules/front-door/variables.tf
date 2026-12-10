variable "name_prefix" {
  type        = string
  description = "Prefix for names"
}

variable "resource_group_name" {
  type        = string
  description = "Resource group"
}

variable "origin_host_name" {
  type        = string
  description = "Container app hostname"
}

variable "custom_domain" {
  type        = string
  description = "Public hostname"
}

variable "health_check_path" {
  type        = string
  description = "Health endpoint"
}

variable "tags" {
  type        = map(string)
  description = "Tags"
}

