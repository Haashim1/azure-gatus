variable "zone_name" {
  type        = string
  description = "DNS zone"
}

variable "resource_group_name" {
  type        = string
  description = "Zone resource group"
}

variable "record_name" {
  type        = string
  description = "Record name"
}

variable "target_host_name" {
  type        = string
  description = "CNAME target"
}

variable "validation_token" {
  type        = string
  description = "Front Door token"
}

