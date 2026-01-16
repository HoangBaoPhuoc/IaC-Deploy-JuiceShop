variable "instance_name" {
  description = "Name of the instance"
  type        = string
  default     = "juiceshop-server"
}

variable "flavor_name" {
  description = "Flavor for the instance"
  type        = string
  default     = "m1.small"
}

variable "image_name" {
  description = "Image name for the instance"
  type        = string
  default     = "ubuntu-22.04"
}

variable "keypair_name" {
  description = "SSH keypair name"
  type        = string
  default     = "juiceshop-key"
}

variable "public_key_path" {
  description = "Path to public SSH key"
  type        = string
  default     = "~/.ssh/id_rsa.pub"
}

variable "security_group_name" {
  description = "Security group name"
  type        = string
  default     = "juiceshop-sg"
}

variable "external_network_name" {
  description = "External network for floating IP and router gateway"
  type        = string
  default     = "public1"
}

# Network configuration
variable "create_network" {
  description = "Whether to create a new network/subnet/router"
  type        = bool
  default     = true
}

variable "network_name" {
  description = "Name for the new network (or existing network if create_network=false)"
  type        = string
  default     = "juiceshop-net"
}

variable "subnet_name" {
  description = "Name for the new subnet"
  type        = string
  default     = "juiceshop-subnet"
}

variable "subnet_cidr" {
  description = "CIDR for the new subnet"
  type        = string
  default     = "192.168.100.0/24"
}

variable "subnet_dns" {
  description = "DNS servers for subnet"
  type        = list(string)
  default     = ["8.8.8.8", "8.8.4.4"]
}

variable "router_name" {
  description = "Name for the new router"
  type        = string
  default     = "juiceshop-router"
}
