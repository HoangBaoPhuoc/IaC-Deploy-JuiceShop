#!/bin/bash

#######################################################################
# All-in-One Deployment Script for JuiceShop on OpenStack
# 
# Features:
# 1. Select OpenStack credentials (openrc file)
# 2. Interactive configuration (image, flavor, network, etc.)
# 3. Creates Router + Subnet + Network
# 4. Allocates and assigns Floating IP
# 5. Deploys JuiceShop with Ansible
#######################################################################

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# Script directories
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TERRAFORM_DIR="${SCRIPT_DIR}/terraform"
ANSIBLE_DIR="${SCRIPT_DIR}/ansible"

# Default OpenRC directory
OPENRC_DIR="/etc/kolla"

# Selected values (will be set by user)
SELECTED_OPENRC=""
INSTANCE_NAME=""
FLAVOR_NAME=""
IMAGE_NAME=""
EXTERNAL_NETWORK=""
NETWORK_NAME=""
SUBNET_NAME=""
SUBNET_CIDR=""
ROUTER_NAME=""
KEYPAIR_NAME=""
SECURITY_GROUP_NAME=""
CREATE_NETWORK="true"

# Functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_banner() {
    echo -e "${GREEN}"
    echo "╔══════════════════════════════════════════════════════════════════╗"
    echo "║       OWASP JuiceShop - IaC Deployment on OpenStack              ║"
    echo "║                  Terraform + Ansible                             ║"
    echo "║                                                                  ║"
    echo "║  Features:                                                       ║"
    echo "║  • Interactive setup wizard                                      ║"
    echo "║  • Auto-create Network, Subnet, Router                           ║"
    echo "║  • Floating IP assignment                                        ║"
    echo "╚══════════════════════════════════════════════════════════════════╝"
    echo -e "${NC}"
}

print_section() {
    echo ""
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${BOLD}$1${NC}"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""
}

check_prerequisites() {
    log_info "Checking prerequisites..."
    
    local missing_tools=()
    
    command -v terraform >/dev/null 2>&1 || missing_tools+=("terraform")
    command -v ansible >/dev/null 2>&1 || missing_tools+=("ansible")
    command -v openstack >/dev/null 2>&1 || missing_tools+=("openstack-cli")
    
    if [ ${#missing_tools[@]} -ne 0 ]; then
        log_error "Missing required tools: ${missing_tools[*]}"
        exit 1
    fi
    
    # Check SSH key
    if [ ! -f ~/.ssh/id_rsa.pub ]; then
        log_warning "SSH public key not found at ~/.ssh/id_rsa.pub"
        log_info "Generating new SSH key pair..."
        ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa -N "" -q
        log_success "SSH key pair generated"
    fi
    
    log_success "All prerequisites met"
}

#######################################################################
# STEP 0: Select OpenRC File
#######################################################################

select_openrc() {
    print_section "🔐 STEP 0: Select OpenStack Credentials"
    
    log_info "Scanning for OpenRC files in ${OPENRC_DIR}..."
    
    # Find all openrc files
    local openrc_files=()
    while IFS= read -r -d '' file; do
        openrc_files+=("$file")
    done < <(find "$OPENRC_DIR" -name "*-openrc.sh" -type f -print0 2>/dev/null | sort -z)
    
    if [ ${#openrc_files[@]} -eq 0 ]; then
        log_error "No OpenRC files found in ${OPENRC_DIR}"
        echo ""
        read -p "Enter path to OpenRC file: " custom_path
        if [ -f "$custom_path" ]; then
            SELECTED_OPENRC="$custom_path"
        else
            log_error "File not found: $custom_path"
            exit 1
        fi
    else
        echo -e "Available OpenRC files:"
        echo ""
        
        local i=1
        for rc in "${openrc_files[@]}"; do
            local basename=$(basename "$rc" | sed 's/-openrc.sh//')
            printf "  ${CYAN}[%2d]${NC} %s\n" "$i" "$basename"
            ((i++))
        done
        
        echo ""
        
        # Find zerotrust as default
        local default_idx=1
        for idx in "${!openrc_files[@]}"; do
            if [[ "${openrc_files[$idx]}" == *"zerotrust"* ]]; then
                default_idx=$((idx + 1))
                break
            fi
        done
        
        while true; do
            read -p "Select OpenRC file [${default_idx}]: " selection
            selection="${selection:-$default_idx}"
            
            if [[ "$selection" =~ ^[0-9]+$ ]] && [ "$selection" -ge 1 ] && [ "$selection" -le "${#openrc_files[@]}" ]; then
                SELECTED_OPENRC="${openrc_files[$((selection - 1))]}"
                local basename=$(basename "$SELECTED_OPENRC" | sed 's/-openrc.sh//')
                echo -e "${GREEN}✓${NC} Selected: ${BOLD}${basename}${NC} (${SELECTED_OPENRC})"
                break
            else
                log_error "Invalid selection"
            fi
        done
    fi
    
    # Source and verify
    log_info "Loading OpenStack credentials..."
    source "$SELECTED_OPENRC"
    
    if openstack token issue >/dev/null 2>&1; then
        log_success "OpenStack authentication successful"
        
        # Show project info
        local project=$(openstack project show -f value -c name $(openstack token issue -f value -c project_id) 2>/dev/null || echo "Unknown")
        echo -e "  Project: ${BOLD}${project}${NC}"
    else
        log_error "Failed to authenticate with OpenStack"
        exit 1
    fi
}

#######################################################################
# STEP 1: Instance Name
#######################################################################

prompt_instance_name() {
    print_section "📝 STEP 1: Instance Name"
    
    local default_name="juiceshop-server"
    
    echo -e "Enter a name for your VM instance."
    echo ""
    read -p "Instance name [${default_name}]: " input_name
    
    INSTANCE_NAME="${input_name:-$default_name}"
    echo -e "${GREEN}✓${NC} Instance name: ${BOLD}${INSTANCE_NAME}${NC}"
}

#######################################################################
# STEP 2: Select Image
#######################################################################

select_image() {
    print_section "🖼️  STEP 2: Select Image"
    
    log_info "Fetching available images..."
    
    local images
    images=$(openstack image list -f value -c Name -c Status | grep "active" | awk '{print $1}')
    
    if [ -z "$images" ]; then
        log_error "No images found"
        exit 1
    fi
    
    local image_array=()
    while IFS= read -r line; do
        image_array+=("$line")
    done <<< "$images"
    
    echo -e "Available images:"
    echo ""
    
    local i=1
    for img in "${image_array[@]}"; do
        echo -e "  ${CYAN}[$i]${NC} $img"
        ((i++))
    done
    
    echo ""
    
    # Find ubuntu as default
    local default_idx=1
    for idx in "${!image_array[@]}"; do
        if [[ "${image_array[$idx]}" == *"ubuntu"* ]] || [[ "${image_array[$idx]}" == *"Ubuntu"* ]]; then
            default_idx=$((idx + 1))
            break
        fi
    done
    
    while true; do
        read -p "Select image number [${default_idx}]: " selection
        selection="${selection:-$default_idx}"
        
        if [[ "$selection" =~ ^[0-9]+$ ]] && [ "$selection" -ge 1 ] && [ "$selection" -le "${#image_array[@]}" ]; then
            IMAGE_NAME="${image_array[$((selection - 1))]}"
            echo -e "${GREEN}✓${NC} Selected image: ${BOLD}${IMAGE_NAME}${NC}"
            break
        else
            log_error "Invalid selection"
        fi
    done
}

#######################################################################
# STEP 3: Select Flavor
#######################################################################

select_flavor() {
    print_section "⚙️  STEP 3: Select Flavor (VM Size)"
    
    log_info "Fetching available flavors..."
    
    echo -e "Available flavors:"
    echo ""
    
    local flavors
    flavors=$(openstack flavor list -f value -c Name -c RAM -c VCPUs -c Disk | grep -v "manila")
    
    local flavor_array=()
    local i=1
    
    while IFS= read -r line; do
        local name=$(echo "$line" | awk '{print $1}')
        local ram=$(echo "$line" | awk '{print $2}')
        local vcpus=$(echo "$line" | awk '{print $3}')
        local disk=$(echo "$line" | awk '{print $4}')
        
        flavor_array+=("$name")
        
        local ram_display
        if [ "$ram" -ge 1024 ]; then
            ram_display="$((ram / 1024))GB"
        else
            ram_display="${ram}MB"
        fi
        
        printf "  ${CYAN}[%2d]${NC} %-15s │ RAM: %-6s │ vCPUs: %s │ Disk: %sGB\n" "$i" "$name" "$ram_display" "$vcpus" "$disk"
        ((i++))
    done <<< "$flavors"
    
    echo ""
    
    # Find m1.small as default
    local default_idx=1
    for idx in "${!flavor_array[@]}"; do
        if [[ "${flavor_array[$idx]}" == "m1.small" ]]; then
            default_idx=$((idx + 1))
            break
        fi
    done
    
    while true; do
        read -p "Select flavor number [${default_idx}]: " selection
        selection="${selection:-$default_idx}"
        
        if [[ "$selection" =~ ^[0-9]+$ ]] && [ "$selection" -ge 1 ] && [ "$selection" -le "${#flavor_array[@]}" ]; then
            FLAVOR_NAME="${flavor_array[$((selection - 1))]}"
            echo -e "${GREEN}✓${NC} Selected flavor: ${BOLD}${FLAVOR_NAME}${NC}"
            break
        else
            log_error "Invalid selection"
        fi
    done
}

#######################################################################
# STEP 4: Select External Network (for Floating IP)
#######################################################################

select_external_network() {
    print_section "🌍 STEP 4: Select External Network (for Floating IP)"
    
    log_info "Fetching external networks..."
    
    local networks
    networks=$(openstack network list --external -f value -c Name 2>/dev/null)
    
    if [ -z "$networks" ]; then
        log_error "No external networks found"
        exit 1
    fi
    
    local network_array=()
    while IFS= read -r line; do
        network_array+=("$line")
    done <<< "$networks"
    
    echo -e "Available external networks (for Floating IP):"
    echo ""
    
    local i=1
    for net in "${network_array[@]}"; do
        echo -e "  ${CYAN}[$i]${NC} $net"
        ((i++))
    done
    
    echo ""
    
    local default_idx=1
    
    while true; do
        read -p "Select external network [${default_idx}]: " selection
        selection="${selection:-$default_idx}"
        
        if [[ "$selection" =~ ^[0-9]+$ ]] && [ "$selection" -ge 1 ] && [ "$selection" -le "${#network_array[@]}" ]; then
            EXTERNAL_NETWORK="${network_array[$((selection - 1))]}"
            echo -e "${GREEN}✓${NC} External network: ${BOLD}${EXTERNAL_NETWORK}${NC}"
            break
        else
            log_error "Invalid selection"
        fi
    done
}

#######################################################################
# STEP 5: Network Configuration (Create or Use Existing)
#######################################################################

configure_network() {
    print_section "🌐 STEP 5: Network Configuration"
    
    echo -e "Do you want to create a new network, subnet, and router?"
    echo ""
    echo -e "  ${CYAN}[1]${NC} Create NEW network, subnet, and router (recommended)"
    echo -e "  ${CYAN}[2]${NC} Use EXISTING network"
    echo ""
    
    while true; do
        read -p "Select option [1]: " choice
        choice="${choice:-1}"
        
        case $choice in
            1)
                CREATE_NETWORK="true"
                configure_new_network
                break
                ;;
            2)
                CREATE_NETWORK="false"
                select_existing_network
                break
                ;;
            *)
                log_error "Invalid selection"
                ;;
        esac
    done
}

configure_new_network() {
    echo ""
    log_info "Configuring new network resources..."
    echo ""
    
    # Network name
    local default_net="juiceshop-net"
    read -p "Network name [${default_net}]: " input
    NETWORK_NAME="${input:-$default_net}"
    echo -e "${GREEN}✓${NC} Network name: ${BOLD}${NETWORK_NAME}${NC}"
    
    # Subnet name
    local default_subnet="juiceshop-subnet"
    read -p "Subnet name [${default_subnet}]: " input
    SUBNET_NAME="${input:-$default_subnet}"
    echo -e "${GREEN}✓${NC} Subnet name: ${BOLD}${SUBNET_NAME}${NC}"
    
    # Subnet CIDR
    local default_cidr="192.168.100.0/24"
    read -p "Subnet CIDR [${default_cidr}]: " input
    SUBNET_CIDR="${input:-$default_cidr}"
    echo -e "${GREEN}✓${NC} Subnet CIDR: ${BOLD}${SUBNET_CIDR}${NC}"
    
    # Router name
    local default_router="juiceshop-router"
    read -p "Router name [${default_router}]: " input
    ROUTER_NAME="${input:-$default_router}"
    echo -e "${GREEN}✓${NC} Router name: ${BOLD}${ROUTER_NAME}${NC}"
}

select_existing_network() {
    echo ""
    log_info "Fetching existing networks..."
    
    local networks
    networks=$(openstack network list -f value -c Name | grep -v "manila" | grep -v "public")
    
    if [ -z "$networks" ]; then
        log_error "No networks found"
        exit 1
    fi
    
    local network_array=()
    while IFS= read -r line; do
        network_array+=("$line")
    done <<< "$networks"
    
    echo -e "Available networks:"
    echo ""
    
    local i=1
    for net in "${network_array[@]}"; do
        echo -e "  ${CYAN}[$i]${NC} $net"
        ((i++))
    done
    
    echo ""
    
    while true; do
        read -p "Select network number [1]: " selection
        selection="${selection:-1}"
        
        if [[ "$selection" =~ ^[0-9]+$ ]] && [ "$selection" -ge 1 ] && [ "$selection" -le "${#network_array[@]}" ]; then
            NETWORK_NAME="${network_array[$((selection - 1))]}"
            echo -e "${GREEN}✓${NC} Selected network: ${BOLD}${NETWORK_NAME}${NC}"
            break
        else
            log_error "Invalid selection"
        fi
    done
}

#######################################################################
# STEP 6: Keypair Name
#######################################################################

prompt_keypair_name() {
    print_section "🔑 STEP 6: SSH Keypair Name"
    
    local default_name="juiceshop-key"
    
    echo -e "Enter a name for the SSH keypair."
    echo ""
    read -p "Keypair name [${default_name}]: " input_name
    
    KEYPAIR_NAME="${input_name:-$default_name}"
    echo -e "${GREEN}✓${NC} Keypair name: ${BOLD}${KEYPAIR_NAME}${NC}"
}

#######################################################################
# STEP 7: Security Group Name
#######################################################################

prompt_security_group_name() {
    print_section "🛡️  STEP 7: Security Group Name"
    
    local default_name="juiceshop-sg"
    
    echo -e "Enter a name for the security group."
    echo -e "(Ports 22, 80, 3000, ICMP will be opened)"
    echo ""
    read -p "Security group name [${default_name}]: " input_name
    
    SECURITY_GROUP_NAME="${input_name:-$default_name}"
    echo -e "${GREEN}✓${NC} Security group name: ${BOLD}${SECURITY_GROUP_NAME}${NC}"
}

#######################################################################
# Configuration Summary and Confirm
#######################################################################

confirm_configuration() {
    print_section "📋 CONFIGURATION SUMMARY"
    
    echo -e "Please review your configuration:"
    echo ""
    echo -e "  ${BOLD}OpenRC:${NC}            $(basename $SELECTED_OPENRC)"
    echo -e "  ${BOLD}Instance Name:${NC}     $INSTANCE_NAME"
    echo -e "  ${BOLD}Image:${NC}             $IMAGE_NAME"
    echo -e "  ${BOLD}Flavor:${NC}            $FLAVOR_NAME"
    echo -e "  ${BOLD}External Network:${NC}  $EXTERNAL_NETWORK"
    echo ""
    
    if [ "$CREATE_NETWORK" = "true" ]; then
        echo -e "  ${BOLD}Create Network:${NC}    Yes"
        echo -e "  ${BOLD}Network Name:${NC}      $NETWORK_NAME"
        echo -e "  ${BOLD}Subnet Name:${NC}       $SUBNET_NAME"
        echo -e "  ${BOLD}Subnet CIDR:${NC}       $SUBNET_CIDR"
        echo -e "  ${BOLD}Router Name:${NC}       $ROUTER_NAME"
    else
        echo -e "  ${BOLD}Create Network:${NC}    No (using existing)"
        echo -e "  ${BOLD}Network Name:${NC}      $NETWORK_NAME"
    fi
    
    echo ""
    echo -e "  ${BOLD}Keypair Name:${NC}      $KEYPAIR_NAME"
    echo -e "  ${BOLD}Security Group:${NC}    $SECURITY_GROUP_NAME"
    echo ""
    echo -e "  ${YELLOW}Floating IP:${NC}       Will be allocated from ${EXTERNAL_NETWORK}"
    echo ""
    
    while true; do
        read -p "Proceed with deployment? (yes/no): " confirm
        case $confirm in
            yes|y|Y|Yes|YES)
                echo ""
                log_success "Configuration confirmed. Starting deployment..."
                return 0
                ;;
            no|n|N|No|NO)
                log_warning "Deployment cancelled by user."
                exit 0
                ;;
            *)
                log_error "Please enter 'yes' or 'no'"
                ;;
        esac
    done
}

#######################################################################
# Generate Terraform Variables
#######################################################################

generate_tfvars() {
    log_info "Generating Terraform variables file..."
    
    cat > "${TERRAFORM_DIR}/terraform.tfvars" << EOF
# Auto-generated by all-in-one.sh
# Generated at: $(date)
# OpenRC: $(basename $SELECTED_OPENRC)

instance_name         = "${INSTANCE_NAME}"
flavor_name           = "${FLAVOR_NAME}"
image_name            = "${IMAGE_NAME}"
external_network_name = "${EXTERNAL_NETWORK}"

# Network configuration
create_network = ${CREATE_NETWORK}
network_name   = "${NETWORK_NAME}"
EOF

    if [ "$CREATE_NETWORK" = "true" ]; then
        cat >> "${TERRAFORM_DIR}/terraform.tfvars" << EOF
subnet_name    = "${SUBNET_NAME}"
subnet_cidr    = "${SUBNET_CIDR}"
router_name    = "${ROUTER_NAME}"
subnet_dns     = ["8.8.8.8", "8.8.4.4"]
EOF
    fi
    
    cat >> "${TERRAFORM_DIR}/terraform.tfvars" << EOF

# SSH and Security
keypair_name        = "${KEYPAIR_NAME}"
public_key_path     = "~/.ssh/id_rsa.pub"
security_group_name = "${SECURITY_GROUP_NAME}"
EOF
    
    log_success "Terraform variables file generated"
}

#######################################################################
# Interactive Setup
#######################################################################

interactive_setup() {
    print_section "🚀 INTERACTIVE SETUP"
    
    echo -e "This wizard will guide you through the deployment configuration."
    echo -e "Press ${BOLD}Enter${NC} to accept default values shown in [brackets]."
    echo ""
    
    select_openrc
    prompt_instance_name
    select_image
    select_flavor
    select_external_network
    configure_network
    prompt_keypair_name
    prompt_security_group_name
    
    confirm_configuration
    generate_tfvars
}

#######################################################################
# Deployment Functions
#######################################################################

deploy_infrastructure() {
    print_section "🏗️  DEPLOYING INFRASTRUCTURE"
    
    cd "$TERRAFORM_DIR"
    
    log_info "Initializing Terraform..."
    terraform init -upgrade
    
    log_info "Planning infrastructure..."
    terraform plan -out=tfplan
    
    log_info "Applying infrastructure..."
    terraform apply -auto-approve tfplan
    
    rm -f tfplan
    
    log_success "Infrastructure deployed successfully"
}

generate_ansible_inventory() {
    log_info "Generating Ansible inventory..."
    
    cd "$TERRAFORM_DIR"
    
    # Use Floating IP for Ansible
    FLOATING_IP=$(terraform output -raw floating_ip)
    
    if [ -z "$FLOATING_IP" ]; then
        log_error "Could not retrieve floating IP"
        exit 1
    fi
    
    mkdir -p "${ANSIBLE_DIR}/inventory"
    
    cat > "${ANSIBLE_DIR}/inventory/hosts.ini" << EOF
[juiceshop]
${FLOATING_IP} ansible_user=ubuntu ansible_ssh_private_key_file=~/.ssh/id_rsa

[juiceshop:vars]
ansible_python_interpreter=/usr/bin/python3
EOF
    
    log_success "Ansible inventory generated (Floating IP: ${FLOATING_IP})"
}

wait_for_instance() {
    print_section "⏳ WAITING FOR INSTANCE"
    
    cd "$TERRAFORM_DIR"
    FLOATING_IP=$(terraform output -raw floating_ip)
    
    log_info "Waiting for VM to be ready at ${FLOATING_IP}..."
    
    local max_attempts=30
    local attempt=1
    
    while [ $attempt -le $max_attempts ]; do
        if ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 ubuntu@${FLOATING_IP} "echo 'SSH ready'" >/dev/null 2>&1; then
            echo ""
            log_success "Instance is ready for SSH connections"
            return 0
        fi
        echo -ne "\r${BLUE}[INFO]${NC} Attempt ${attempt}/${max_attempts} - Waiting for SSH...   "
        sleep 10
        ((attempt++))
    done
    
    echo ""
    log_error "Instance did not become ready in time"
    exit 1
}

deploy_application() {
    print_section "🐳 DEPLOYING JUICESHOP"
    
    cd "$ANSIBLE_DIR"
    
    log_info "Installing Docker and deploying JuiceShop..."
    echo ""
    
    ansible-playbook playbooks/deploy-juiceshop.yml -v
    
    log_success "JuiceShop deployed successfully"
}

print_summary() {
    cd "$TERRAFORM_DIR"
    
    local floating_ip=$(terraform output -raw floating_ip 2>/dev/null)
    local private_ip=$(terraform output -raw private_ip 2>/dev/null)
    local juiceshop_url=$(terraform output -raw juiceshop_url 2>/dev/null)
    local ssh_command=$(terraform output -raw ssh_command 2>/dev/null)
    local network_name=$(terraform output -raw network_name 2>/dev/null)
    local router_name=$(terraform output -raw router_name 2>/dev/null)
    
    echo ""
    echo -e "${GREEN}"
    echo "╔══════════════════════════════════════════════════════════════════════╗"
    echo "║                    🎉 DEPLOYMENT COMPLETE! 🎉                        ║"
    echo "╚══════════════════════════════════════════════════════════════════════╝"
    echo -e "${NC}"
    echo ""
    echo -e "  ${BOLD}Instance:${NC}       ${INSTANCE_NAME}"
    echo -e "  ${BOLD}Private IP:${NC}     ${private_ip}"
    echo -e "  ${BOLD}Floating IP:${NC}    ${floating_ip}"
    echo -e "  ${BOLD}Network:${NC}        ${network_name}"
    echo -e "  ${BOLD}Router:${NC}         ${router_name}"
    echo ""
    echo -e "  ${BOLD}JuiceShop URL:${NC}  ${CYAN}${juiceshop_url}${NC}"
    echo ""
    echo -e "  ${BOLD}SSH Command:${NC}    ${ssh_command}"
    echo ""
    echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${YELLOW}Note:${NC} JuiceShop may take 1-2 minutes to fully start."
    echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""
}

#######################################################################
# Destroy Command
#######################################################################

destroy() {
    print_banner
    
    # First, select OpenRC
    select_openrc
    
    log_warning "This will destroy all deployed resources!"
    echo ""
    echo -e "  Resources to be destroyed:"
    echo -e "  - VM instance"
    echo -e "  - Floating IP"
    echo -e "  - Security group"
    echo -e "  - SSH keypair"
    echo -e "  - Router interface"
    echo -e "  - Router"
    echo -e "  - Subnet"
    echo -e "  - Network"
    echo ""
    
    read -p "Are you sure? (yes/no): " confirm
    
    if [ "$confirm" != "yes" ]; then
        log_info "Destroy cancelled"
        exit 0
    fi
    
    cd "$TERRAFORM_DIR"
    log_info "Destroying infrastructure..."
    terraform destroy -auto-approve
    
    rm -f "${ANSIBLE_DIR}/inventory/hosts.ini"
    rm -f "${TERRAFORM_DIR}/terraform.tfvars"
    
    log_success "All resources destroyed"
}

#######################################################################
# Status Command
#######################################################################

show_status() {
    print_banner
    
    # Select OpenRC first
    select_openrc
    
    cd "$TERRAFORM_DIR"
    
    if terraform state list >/dev/null 2>&1; then
        print_section "📊 DEPLOYMENT STATUS"
        
        echo -e "${BOLD}Terraform Outputs:${NC}"
        echo ""
        terraform output
        echo ""
        
        log_info "OpenStack resources:"
        echo ""
        
        # Show VM
        echo -e "${BOLD}Instance:${NC}"
        openstack server list -f table 2>/dev/null || echo "No instances found"
        echo ""
        
        # Show Floating IPs
        echo -e "${BOLD}Floating IPs:${NC}"
        openstack floating ip list -f table 2>/dev/null || echo "No floating IPs found"
    else
        log_warning "No Terraform state found."
        log_info "Run './all-in-one.sh' to start deployment."
    fi
}

#######################################################################
# Help
#######################################################################

show_help() {
    echo "Usage: $0 [COMMAND]"
    echo ""
    echo "Commands:"
    echo "  deploy    Interactive deployment (default)"
    echo "  destroy   Destroy all deployed resources"
    echo "  status    Show deployment status"
    echo "  help      Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0              # Start interactive deployment"
    echo "  $0 deploy       # Start interactive deployment"
    echo "  $0 destroy      # Destroy all resources"
    echo "  $0 status       # Show current status"
}

#######################################################################
# Main
#######################################################################

main() {
    case "${1:-deploy}" in
        deploy)
            print_banner
            check_prerequisites
            interactive_setup
            deploy_infrastructure
            generate_ansible_inventory
            wait_for_instance
            deploy_application
            print_summary
            ;;
        destroy)
            destroy
            ;;
        status)
            show_status
            ;;
        help|--help|-h)
            print_banner
            show_help
            ;;
        *)
            log_error "Unknown command: $1"
            show_help
            exit 1
            ;;
    esac
}

main "$@"
