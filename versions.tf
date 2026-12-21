terraform {
  required_version = ">= 1.17"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.16"
    }
  }
}

provider "azurerm" {
  features {}
  # Read from ARM_SUBSCRIPTION_ID, as in week 5.
}
