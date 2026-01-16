terraform {
  required_version = ">= 1.0.0"
  
  required_providers {
    openstack = {
      source  = "terraform-provider-openstack/openstack"
      version = "~> 1.54.0"
    }
  }
}

provider "openstack" {
  # Credentials are loaded from environment variables
  # Source /etc/kolla/zerotrust-openrc.sh before running
}
