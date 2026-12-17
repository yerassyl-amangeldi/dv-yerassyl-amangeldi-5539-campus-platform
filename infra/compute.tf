resource "random_password" "k3s_token" {
  length  = 48
  special = false
}

# Azure requires a key for Linux VMs. Port 22 is closed, the key is never used.
resource "tls_private_key" "unused" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

locals {
  server_ip = cidrhost(azurerm_subnet.private.address_prefixes[0], 10)
  nodes = {
    server = { subnet = azurerm_subnet.private.id, ip = local.server_ip, public_ip = null }
    agent  = { subnet = azurerm_subnet.public.id, ip = cidrhost(azurerm_subnet.public.address_prefixes[0], 10), public_ip = azurerm_public_ip.ingress.id }
  }
  platform_env = {
    PREFIX          = var.prefix
    ACR             = azurerm_container_registry.main.name
    KEY_VAULT       = azurerm_key_vault.main.name
    STORAGE_ACCOUNT = azurerm_storage_account.main.name
    CLIENT_ID       = azurerm_user_assigned_identity.nodes.client_id
    WORKSPACE_ID    = azurerm_log_analytics_workspace.main.workspace_id
    PUBLIC_IP       = azurerm_public_ip.ingress.ip_address
  }
}

resource "azurerm_network_interface" "node" {
  for_each            = local.nodes
  name                = "${var.prefix}-${each.key}-nic"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  ip_configuration {
    name                          = "main"
    subnet_id                     = each.value.subnet
    private_ip_address_allocation = "Static"
    private_ip_address            = each.value.ip
    public_ip_address_id          = each.value.public_ip
  }
}

resource "azurerm_linux_virtual_machine" "node" {
  for_each              = local.nodes
  name                  = "${var.prefix}-${each.key}"
  computer_name         = "${var.prefix}-${each.key}"
  resource_group_name   = azurerm_resource_group.main.name
  location              = var.location
  size                  = var.vm_size
  admin_username        = "ops"
  network_interface_ids = [azurerm_network_interface.node[each.key].id]

  custom_data = base64encode(templatefile("${path.module}/cloud-init-${each.key}.sh.tftpl", {
    token        = random_password.k3s_token.result
    server_ip    = local.server_ip
    node_name    = "${var.prefix}-${each.key}"
    platform_env = local.platform_env
    repo         = "https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform.git"
  }))

  admin_ssh_key {
    username   = "ops"
    public_key = tls_private_key.unused.public_key_openssh
  }

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.nodes.id]
  }

  os_disk {
    name                 = "${var.prefix}-${each.key}-disk"
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
    disk_size_gb         = 64
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }

  depends_on = [azurerm_subnet_nat_gateway_association.private]
}
