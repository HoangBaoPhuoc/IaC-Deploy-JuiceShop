output "instance_id" {
  description = "ID of the created instance"
  value       = openstack_compute_instance_v2.juiceshop.id
}

output "instance_name" {
  description = "Name of the created instance"
  value       = openstack_compute_instance_v2.juiceshop.name
}

output "private_ip" {
  description = "Private IP address of the instance"
  value       = openstack_compute_instance_v2.juiceshop.access_ip_v4
}

output "floating_ip" {
  description = "Floating IP address"
  value       = openstack_networking_floatingip_v2.fip.address
}

output "juiceshop_url" {
  description = "URL to access JuiceShop"
  value       = "http://${openstack_networking_floatingip_v2.fip.address}:3000"
}

output "ssh_command" {
  description = "SSH command to connect to the instance"
  value       = "ssh ubuntu@${openstack_networking_floatingip_v2.fip.address}"
}

output "network_name" {
  description = "Network name"
  value       = local.network_name
}

output "router_name" {
  description = "Router name"
  value       = var.create_network ? openstack_networking_router_v2.router[0].name : "N/A (using existing network)"
}

output "subnet_cidr" {
  description = "Subnet CIDR"
  value       = var.create_network ? openstack_networking_subnet_v2.subnet[0].cidr : "N/A (using existing network)"
}
