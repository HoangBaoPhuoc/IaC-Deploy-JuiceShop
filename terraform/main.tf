# Data sources
data "openstack_images_image_v2" "image" {
  name        = var.image_name
  most_recent = true
}

data "openstack_networking_network_v2" "external" {
  name = var.external_network_name
}

#######################################################################
# Network Resources (Router, Network, Subnet)
#######################################################################

# Create Network
resource "openstack_networking_network_v2" "network" {
  count          = var.create_network ? 1 : 0
  name           = var.network_name
  admin_state_up = true
}

# Create Subnet
resource "openstack_networking_subnet_v2" "subnet" {
  count           = var.create_network ? 1 : 0
  name            = var.subnet_name
  network_id      = openstack_networking_network_v2.network[0].id
  cidr            = var.subnet_cidr
  ip_version      = 4
  dns_nameservers = var.subnet_dns
  enable_dhcp     = true
}

# Create Router
resource "openstack_networking_router_v2" "router" {
  count               = var.create_network ? 1 : 0
  name                = var.router_name
  admin_state_up      = true
  external_network_id = data.openstack_networking_network_v2.external.id
}

# Attach Router to Subnet
resource "openstack_networking_router_interface_v2" "router_interface" {
  count     = var.create_network ? 1 : 0
  router_id = openstack_networking_router_v2.router[0].id
  subnet_id = openstack_networking_subnet_v2.subnet[0].id
}

# Use existing network if not creating new one
data "openstack_networking_network_v2" "existing" {
  count = var.create_network ? 0 : 1
  name  = var.network_name
}

# Local values to handle both cases
locals {
  network_id   = var.create_network ? openstack_networking_network_v2.network[0].id : data.openstack_networking_network_v2.existing[0].id
  network_name = var.create_network ? openstack_networking_network_v2.network[0].name : data.openstack_networking_network_v2.existing[0].name
}

#######################################################################
# SSH Keypair
#######################################################################

resource "openstack_compute_keypair_v2" "keypair" {
  name       = var.keypair_name
  public_key = file(var.public_key_path)
}

#######################################################################
# Security Group
#######################################################################

resource "openstack_networking_secgroup_v2" "secgroup" {
  name        = var.security_group_name
  description = "Security group for JuiceShop"
}

resource "openstack_networking_secgroup_rule_v2" "ssh" {
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 22
  port_range_max    = 22
  remote_ip_prefix  = "0.0.0.0/0"
  security_group_id = openstack_networking_secgroup_v2.secgroup.id
}

resource "openstack_networking_secgroup_rule_v2" "http" {
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 80
  port_range_max    = 80
  remote_ip_prefix  = "0.0.0.0/0"
  security_group_id = openstack_networking_secgroup_v2.secgroup.id
}

resource "openstack_networking_secgroup_rule_v2" "juiceshop" {
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 3000
  port_range_max    = 3000
  remote_ip_prefix  = "0.0.0.0/0"
  security_group_id = openstack_networking_secgroup_v2.secgroup.id
}

resource "openstack_networking_secgroup_rule_v2" "icmp" {
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "icmp"
  remote_ip_prefix  = "0.0.0.0/0"
  security_group_id = openstack_networking_secgroup_v2.secgroup.id
}

#######################################################################
# Network Port (with security group)
#######################################################################

resource "openstack_networking_port_v2" "port" {
  name           = "${var.instance_name}-port"
  network_id     = local.network_id
  admin_state_up = true

  security_group_ids = [openstack_networking_secgroup_v2.secgroup.id]

  fixed_ip {
    subnet_id = var.create_network ? openstack_networking_subnet_v2.subnet[0].id : null
  }

  depends_on = [
    openstack_networking_subnet_v2.subnet,
    openstack_networking_router_interface_v2.router_interface
  ]
}

#######################################################################
# Compute Instance
#######################################################################

resource "openstack_compute_instance_v2" "juiceshop" {
  name        = var.instance_name
  image_id    = data.openstack_images_image_v2.image.id
  flavor_name = var.flavor_name
  key_pair    = openstack_compute_keypair_v2.keypair.name

  network {
    port = openstack_networking_port_v2.port.id
  }

  metadata = {
    application = "juiceshop"
    managed_by  = "terraform"
  }
}

#######################################################################
# Floating IP
#######################################################################

resource "openstack_networking_floatingip_v2" "fip" {
  pool = var.external_network_name
}

resource "openstack_compute_floatingip_associate_v2" "fip_assoc" {
  floating_ip = openstack_networking_floatingip_v2.fip.address
  instance_id = openstack_compute_instance_v2.juiceshop.id
}
