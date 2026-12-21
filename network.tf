# What already exists: who you are signed in as, and your registry from week 8.
data "azurerm_client_config" "current" {}

data "azurerm_container_registry" "acr" {
  name                = var.acr_name
  resource_group_name = var.acr_resource_group
}

resource "azurerm_resource_group" "aks" {
  name     = "rg-${var.name}"
  location = var.location
  tags     = var.tags
}

# The cluster's own network. Nodes get addresses from the subnet; pods use a
# separate overlay range, so the subnet can stay small.
resource "azurerm_virtual_network" "aks" {
  name                = "vnet-${var.name}"
  location            = azurerm_resource_group.aks.location
  resource_group_name = azurerm_resource_group.aks.name
  address_space       = ["10.40.0.0/16"]
  tags                = var.tags
}

resource "azurerm_subnet" "nodes" {
  name                 = "snet-nodes"
  resource_group_name  = azurerm_resource_group.aks.name
  virtual_network_name = azurerm_virtual_network.aks.name
  address_prefixes     = ["10.40.0.0/24"]
}
