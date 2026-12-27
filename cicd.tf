# What the GitHub Actions identity may do. All three roles are removed with the cluster.

# Push images to the registry.
resource "azurerm_role_assignment" "deployer_acr_push" {
  scope                = data.azurerm_container_registry.acr.id
  role_definition_name = "AcrPush"
  principal_id         = var.deployer_object_id
  principal_type       = "ServicePrincipal"
}

# Download the cluster's connection details (az aks get-credentials).
resource "azurerm_role_assignment" "deployer_cluster_user" {
  scope                = azurerm_kubernetes_cluster.aks.id
  role_definition_name = "Azure Kubernetes Service Cluster User Role"
  principal_id         = var.deployer_object_id
  principal_type       = "ServicePrincipal"
}

# Change things inside the cluster, but only in the demo namespace.
resource "azurerm_role_assignment" "deployer_demo_writer" {
  scope                = "${azurerm_kubernetes_cluster.aks.id}/namespaces/demo"
  role_definition_name = "Azure Kubernetes Service RBAC Writer"
  principal_id         = var.deployer_object_id
  principal_type       = "ServicePrincipal"
}
