variable "subscription_id" {
  type        = string
  description = "Azure subscription ID"
}

variable "project_name" {
  type        = string
  description = "Project name"
  default     = "gatus"
}

variable "environment" {
  type        = string
  description = "Environment"
  default     = "dev"
}

variable "acr_name" {
  type        = string
  description = "Registry created by bootstrap"
  default     = "acrgatushaashim"
}

variable "image_name" {
  type        = string
  description = "Image repository name"
  default     = "gatus"
}

variable "image_tag" {
  type        = string
  description = "Image tag to deploy"
}

variable "dns_zone_name" {
  type        = string
  description = "Azure DNS zone"
  default     = "labs.haashimdevops.co.uk"
}

variable "subdomain_name" {
  type        = string
  description = "Record name in the zone"
  default     = "tm"
}

variable "container_port" {
  type        = number
  description = "Port Gatus listens on"
  default     = 8080
}

variable "health_check_path" {
  type        = string
  description = "Health endpoint"
  default     = "/health"
}

variable "log_retention_in_days" {
  type        = number
  description = "Log retention"
  default     = 30
}

