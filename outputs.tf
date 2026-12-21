output "resource_group" {
  value = azurerm_resource_group.aks.name
}

output "cluster_name" {
  value = azurerm_kubernetes_cluster.aks.name
}

output "node_resource_group" {
  description = "The MC_ group AKS creates for the node VMs, load balancer and disks."
  value       = azurerm_kubernetes_cluster.aks.node_resource_group
}

output "acr_login_server" {
  value = data.azurerm_container_registry.acr.login_server
}

output "get_credentials" {
  value = "az aks get-credentials --resource-group ${azurerm_resource_group.aks.name} --name ${azurerm_kubernetes_cluster.aks.name} --overwrite-existing"
}
