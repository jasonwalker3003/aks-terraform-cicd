resource "azurerm_kubernetes_cluster" "aks" {
  name                = var.name
  location            = azurerm_resource_group.aks.location
  resource_group_name = azurerm_resource_group.aks.name
  dns_prefix          = var.name
  kubernetes_version  = var.kubernetes_version
  sku_tier            = "Free"

  # Same as week 11: Entra ID sign-in, Azure roles decide access, no shared admin key.
  local_account_disabled = true
  azure_active_directory_role_based_access_control {
    azure_rbac_enabled = true
    tenant_id          = data.azurerm_client_config.current.tenant_id
  }

  # The system pool runs only Kubernetes' own add-ons; your apps go to the user pool below.
  default_node_pool {
    name                         = "system"
    vm_size                      = var.node_size
    node_count                   = 1
    vnet_subnet_id               = azurerm_subnet.nodes.id
    only_critical_addons_enabled = true
    temporary_name_for_rotation  = "systemtmp"
  }

  # Required from azurerm 5.0. "Manual" means you define the node pools and the
  # classic cluster autoscaler sizes them; "Auto" hands that to node auto-provisioning.
  node_provisioning_profile {
    mode = "Manual"
  }

  identity {
    type = "SystemAssigned"
  }

  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
    pod_cidr            = "192.168.0.0/16"
  }

  # Shorter waits than the defaults, so you can watch a node being removed in one evening.
  auto_scaler_profile {
    scale_down_delay_after_add = "3m"
    scale_down_unneeded        = "3m"
  }

  tags = var.tags
}

# A user node pool for your workloads, which the cluster autoscaler can grow from one node to two.
resource "azurerm_kubernetes_cluster_node_pool" "apps" {
  name                  = "apps"
  kubernetes_cluster_id = azurerm_kubernetes_cluster.aks.id
  vm_size               = var.node_size
  vnet_subnet_id        = azurerm_subnet.nodes.id
  auto_scaling_enabled  = true
  min_count             = 1
  max_count             = 2
  node_labels = {
    workload = "apps"
  }
  tags = var.tags
}

# The nodes pull images from your registry with the cluster's kubelet identity.
resource "azurerm_role_assignment" "acr_pull" {
  scope                            = data.azurerm_container_registry.acr.id
  role_definition_name             = "AcrPull"
  principal_id                     = azurerm_kubernetes_cluster.aks.kubelet_identity[0].object_id
  skip_service_principal_aad_check = true
}

# You need a Kubernetes data-plane role to use kubectl, as in week 11.
resource "azurerm_role_assignment" "me_cluster_admin" {
  scope                = azurerm_kubernetes_cluster.aks.id
  role_definition_name = "Azure Kubernetes Service RBAC Cluster Admin"
  principal_id         = data.azurerm_client_config.current.object_id
}
