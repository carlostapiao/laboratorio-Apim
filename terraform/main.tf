terraform {
  required_version = ">= 1.5"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.90"
    }
  }
}

provider "azurerm" {
  features {}
  subscription_id = "e690edad-0257-4dec-b4c9-08e163433edb"
}

# Variables simples
variable "location" { default = "centralus" }
variable "resource_group" { default = "rg-k8s-lab6" }
variable "aks_name" { default = "aks-lab" }
variable "acr_name" { default = "carlos69lamejor" }
variable "sql_server" { default = "sqlakslab6" }
variable "sql_db" { default = "sqldbaks" }

# Resource Group
resource "azurerm_resource_group" "rg" {
  name     = var.resource_group
  location = var.location
}

# -----------------------------
# VNET + SUBNET (FIX PRINCIPAL)
# -----------------------------
resource "azurerm_virtual_network" "aks_vnet" {
  name                = "aks-vnet"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  address_space       = ["10.224.0.0/16"]
}

resource "azurerm_subnet" "aks_subnet" {
  name                 = "aks-subnet"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.aks_vnet.name
  address_prefixes     = ["10.224.1.0/24"]
}

resource "azurerm_route_table" "aks_rt" {
  name                = "aks-route-table"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
}

resource "azurerm_subnet_route_table_association" "aks_rt_assoc" {
  subnet_id      = azurerm_subnet.aks_subnet.id
  route_table_id = azurerm_route_table.aks_rt.id
}

# Azure Container Registry
resource "azurerm_container_registry" "acr" {
  name                = var.acr_name
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  sku                 = "Basic"
  admin_enabled       = true
}

resource "azurerm_role_assignment" "aks_acr_pull" {
  principal_id                     = azurerm_kubernetes_cluster.aks.kubelet_identity[0].object_id
  role_definition_name             = "AcrPull"
  scope                            = azurerm_container_registry.acr.id
}

# -----------------------------
# AKS PRIVADO (CORREGIDO)
# -----------------------------
resource "azurerm_kubernetes_cluster" "aks" {
  name                = var.aks_name
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  dns_prefix          = "akslab6"

  default_node_pool {
    name           = "nodepool"
    node_count     = 1
    vm_size        = "Standard_B2ps_v2"
    vnet_subnet_id = azurerm_subnet.aks_subnet.id
  }

  identity {
    type = "SystemAssigned"
  }

  network_profile {
    network_plugin    = "azure"
    load_balancer_sku = "standard"
    outbound_type     = "userDefinedRouting"
  }

  api_server_access_profile {
    authorized_ip_ranges = []
  }

  private_cluster_enabled = true
}

# -----------------------------
# SQL SERVER (CORREGIDO)
# -----------------------------
resource "azurerm_mssql_server" "sql" {
  name                         = var.sql_server
  resource_group_name          = azurerm_resource_group.rg.name
  location                     = azurerm_resource_group.rg.location
  administrator_login          = "sqladmin"
  administrator_login_password = "P@ssw0rd1234!"
  version                      = "12.0"
  public_network_access_enabled = false
}

resource "azurerm_mssql_database" "sqldb" {
  name           = var.sql_db
  server_id      = azurerm_mssql_server.sql.id
  sku_name       = "S0"
  zone_redundant = false
}

# -----------------------------
# OUTPUTS (CORREGIDOS)
# -----------------------------
output "aks_cluster_name" {
  value = azurerm_kubernetes_cluster.aks.name
}

output "aks_kube_config" {
  value     = azurerm_kubernetes_cluster.aks.kube_admin_config_raw
  sensitive = true
}

output "acr_login_server" {
  value = azurerm_container_registry.acr.login_server
}

output "sql_server_fqdn" {
  value = azurerm_mssql_server.sql.fully_qualified_domain_name
}

######################################
## TODO HASTA ACA FUNCIONA NO TOCAR ##
#######################################

