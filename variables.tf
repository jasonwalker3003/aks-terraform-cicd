variable "location" {
  type    = string
  default = "uksouth"
}

variable "name" {
  description = "Short name used in every resource name."
  type        = string
  default     = "aks-w12"
}

variable "kubernetes_version" {
  description = "Minor version only; AKS picks the latest patch."
  type        = string
  default     = "1.37"
}

variable "node_size" {
  type    = string
  default = "Standard_D2s_v3"
}

variable "acr_name" {
  description = "Your existing registry from week 8. It lives outside this state, so destroying the cluster keeps it."
  type        = string
  default     = "acrjw8abd49"
}

variable "acr_resource_group" {
  type    = string
  default = "rg-iac-w06"
}

variable "tags" {
  type = map(string)
  default = {
    env   = "lab"
    owner = "jason"
    week  = "12"
  }
}

variable "deployer_object_id" {
  description = "Object ID of the GitHub Actions service principal. Set with TF_VAR_deployer_object_id."
  type        = string
}
