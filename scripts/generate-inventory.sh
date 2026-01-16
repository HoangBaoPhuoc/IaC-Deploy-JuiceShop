#!/bin/bash

# Script to generate Ansible inventory from Terraform output

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
TERRAFORM_DIR="${PROJECT_DIR}/terraform"
ANSIBLE_DIR="${PROJECT_DIR}/ansible"

cd "$TERRAFORM_DIR"

# Get instance IP from Terraform output
INSTANCE_IP=$(terraform output -raw instance_ip 2>/dev/null || echo "")

if [ -z "$INSTANCE_IP" ]; then
    echo "Error: Could not get instance IP from Terraform output"
    exit 1
fi

# Generate Ansible inventory
cat > "${ANSIBLE_DIR}/inventory/hosts.ini" << EOF
[juiceshop]
${INSTANCE_IP} ansible_user=ubuntu ansible_ssh_private_key_file=~/.ssh/id_rsa

[juiceshop:vars]
ansible_python_interpreter=/usr/bin/python3
EOF

echo "Ansible inventory generated at ${ANSIBLE_DIR}/inventory/hosts.ini"
echo "Instance IP: ${INSTANCE_IP}"
