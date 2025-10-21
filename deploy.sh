#!/bin/bash

# DevOps Intern Stage 1 Task - Automated Deployment Script
# Author: HNG 13 DevOps Intern
# Description: Production-grade deployment script for Dockerized applications

set -euo pipefail

# Global variables
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="${SCRIPT_DIR}/deploy_$(date +%Y%m%d_%H%M%S).log"
CLEANUP_MODE=false
PROJECT_DIR=""
CONTAINER_NAME=""

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging function
log() {
    local level="$1"
    shift
    local message="$*"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo -e "${timestamp} [${level}] ${message}" | tee -a "$LOG_FILE"
}

log_info() { log "INFO" "$@"; }
log_warn() { log "WARN" "${YELLOW}$*${NC}"; }
log_error() { log "ERROR" "${RED}$*${NC}"; }
log_success() { log "SUCCESS" "${GREEN}$*${NC}"; }

# Error handling
error_exit() {
    log_error "$1"
    exit "${2:-1}"
}

# Trap for cleanup on exit
cleanup_on_exit() {
    local exit_code=$?
    if [ $exit_code -ne 0 ]; then
        log_error "Script failed with exit code $exit_code"
    fi
    exit $exit_code
}

trap cleanup_on_exit EXIT

# Validation functions
validate_url() {
    local url="$1"
    if [[ ! "$url" =~ ^https?://.*\.git$ ]] && [[ ! "$url" =~ ^git@.*:.*\.git$ ]]; then
        return 1
    fi
    return 0
}

validate_ip() {
    local ip="$1"
    if [[ "$ip" =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
        return 0
    fi
    return 1
}

validate_port() {
    local port="$1"
    if [[ "$port" =~ ^[0-9]+$ ]] && [ "$port" -ge 1 ] && [ "$port" -le 65535 ]; then
        return 0
    fi
    return 1
}

# Input collection function
collect_parameters() {
    log_info "Collecting deployment parameters..."
    
    # Git Repository URL
    while true; do
        read -p "Enter Git Repository URL: " GIT_REPO_URL
        if validate_url "$GIT_REPO_URL"; then
            break
        else
            log_error "Invalid Git repository URL format"
        fi
    done
    
    # Personal Access Token
    read -s -p "Enter Personal Access Token (PAT): " PAT
    echo
    if [ -z "$PAT" ]; then
        error_exit "PAT cannot be empty"
    fi
    
    # Branch name
    read -p "Enter branch name (default: main): " BRANCH
    BRANCH=${BRANCH:-main}
    
    # SSH details
    read -p "Enter SSH username: " SSH_USER
    if [ -z "$SSH_USER" ]; then
        error_exit "SSH username cannot be empty"
    fi
    
    while true; do
        read -p "Enter server IP address: " SERVER_IP
        if validate_ip "$SERVER_IP"; then
            break
        else
            log_error "Invalid IP address format"
        fi
    done
    
    read -p "Enter SSH key path (default: ~/.ssh/id_rsa): " SSH_KEY_PATH
    SSH_KEY_PATH=${SSH_KEY_PATH:-~/.ssh/id_rsa}
    
    if [ ! -f "$SSH_KEY_PATH" ]; then
        error_exit "SSH key file not found: $SSH_KEY_PATH"
    fi
    
    # Application port
    while true; do
        read -p "Enter application port: " APP_PORT
        if validate_port "$APP_PORT"; then
            break
        else
            log_error "Invalid port number (1-65535)"
        fi
    done
    
    log_success "Parameters collected successfully"
}

# Repository cloning function
clone_repository() {
    log_info "Cloning repository..."
    
    local repo_name=$(basename "$GIT_REPO_URL" .git)
    PROJECT_DIR="$SCRIPT_DIR/$repo_name"
    CONTAINER_NAME="${repo_name,,}-app"
    
    # Create authenticated URL
    local auth_url
    if [[ "$GIT_REPO_URL" =~ ^https:// ]]; then
        auth_url=$(echo "$GIT_REPO_URL" | sed "s|https://|https://$PAT@|")
    else
        auth_url="$GIT_REPO_URL"
    fi
    
    if [ -d "$PROJECT_DIR" ]; then
        log_info "Repository exists, pulling latest changes..."
        cd "$PROJECT_DIR"
        git pull origin "$BRANCH" || error_exit "Failed to pull latest changes"
    else
        git clone "$auth_url" "$PROJECT_DIR" || error_exit "Failed to clone repository"
        cd "$PROJECT_DIR"
    fi
    
    git checkout "$BRANCH" || error_exit "Failed to checkout branch: $BRANCH"
    log_success "Repository cloned/updated successfully"
}

# Dockerfile validation
validate_docker_files() {
    log_info "Validating Docker configuration..."
    
    if [ ! -f "Dockerfile" ] && [ ! -f "docker-compose.yml" ] && [ ! -f "docker-compose.yaml" ]; then
        error_exit "No Dockerfile or docker-compose.yml found in repository"
    fi
    
    log_success "Docker configuration files found"
}

# SSH connectivity test
test_ssh_connection() {
    log_info "Testing SSH connection..."
    
    ssh -i "$SSH_KEY_PATH" -o ConnectTimeout=10 -o StrictHostKeyChecking=no "$SSH_USER@$SERVER_IP" "echo 'SSH connection successful'" || error_exit "SSH connection failed"
    
    log_success "SSH connection established"
}

# Remote environment preparation
prepare_remote_environment() {
    log_info "Preparing remote environment..."
    
    ssh -i "$SSH_KEY_PATH" "$SSH_USER@$SERVER_IP" << 'EOF'
        set -e
        
        # Update system packages
        sudo apt-get update -y
        
        # Install Docker if not present
        if ! command -v docker &> /dev/null; then
            curl -fsSL https://get.docker.com -o get-docker.sh
            sudo sh get-docker.sh
            sudo usermod -aG docker $USER
        fi
        
        # Install Docker Compose if not present
        if ! command -v docker-compose &> /dev/null; then
            sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
            sudo chmod +x /usr/local/bin/docker-compose
        fi
        
        # Install Nginx if not present
        if ! command -v nginx &> /dev/null; then
            sudo apt-get install -y nginx
        fi
        
        # Start services
        sudo systemctl enable docker
        sudo systemctl start docker
        sudo systemctl enable nginx
        sudo systemctl start nginx
        
        # Verify installations
        docker --version
        docker-compose --version
        nginx -v
        
        echo "Remote environment prepared successfully"
EOF
    
    log_success "Remote environment prepared"
}

# Deploy application
deploy_application() {
    log_info "Deploying application..."
    
    # Transfer project files
    rsync -avz --delete -e "ssh -i $SSH_KEY_PATH" "$PROJECT_DIR/" "$SSH_USER@$SERVER_IP:~/app/" || error_exit "Failed to transfer files"
    
    # Deploy on remote server
    ssh -i "$SSH_KEY_PATH" "$SSH_USER@$SERVER_IP" << EOF
        set -e
        cd ~/app
        
        # Stop existing containers
        docker stop $CONTAINER_NAME 2>/dev/null || true
        docker rm $CONTAINER_NAME 2>/dev/null || true
        
        # Build and run application
        if [ -f "docker-compose.yml" ] || [ -f "docker-compose.yaml" ]; then
            docker-compose down || true
            docker-compose up -d --build
        else
            docker build -t $CONTAINER_NAME .
            docker run -d --name $CONTAINER_NAME -p $APP_PORT:$APP_PORT $CONTAINER_NAME
        fi
        
        # Wait for container to be ready
        sleep 10
        
        # Verify container is running
        docker ps | grep $CONTAINER_NAME || exit 1
        
        echo "Application deployed successfully"
EOF
    
    log_success "Application deployed"
}

# Configure Nginx reverse proxy
configure_nginx() {
    log_info "Configuring Nginx reverse proxy..."
    
    ssh -i "$SSH_KEY_PATH" "$SSH_USER@$SERVER_IP" << EOF
        set -e
        
        # Create Nginx configuration
        sudo tee /etc/nginx/sites-available/app << 'NGINX_CONF'
server {
    listen 80;
    server_name _;
    
    location / {
        proxy_pass http://localhost:$APP_PORT;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
    }
}
NGINX_CONF
        
        # Enable site
        sudo ln -sf /etc/nginx/sites-available/app /etc/nginx/sites-enabled/
        sudo rm -f /etc/nginx/sites-enabled/default
        
        # Test and reload Nginx
        sudo nginx -t
        sudo systemctl reload nginx
        
        echo "Nginx configured successfully"
EOF
    
    log_success "Nginx reverse proxy configured"
}

# Validate deployment
validate_deployment() {
    log_info "Validating deployment..."
    
    ssh -i "$SSH_KEY_PATH" "$SSH_USER@$SERVER_IP" << EOF
        set -e
        
        # Check Docker service
        sudo systemctl is-active docker
        
        # Check container health
        docker ps | grep $CONTAINER_NAME
        
        # Check Nginx
        sudo systemctl is-active nginx
        
        # Test local connectivity
        curl -f http://localhost:$APP_PORT || curl -f http://localhost
        
        echo "Deployment validation successful"
EOF
    
    # Test external connectivity
    if curl -f "http://$SERVER_IP" >/dev/null 2>&1; then
        log_success "External connectivity test passed"
    else
        log_warn "External connectivity test failed - check firewall settings"
    fi
    
    log_success "Deployment validated"
}

# Cleanup function
cleanup_deployment() {
    log_info "Cleaning up deployment..."
    
    ssh -i "$SSH_KEY_PATH" "$SSH_USER@$SERVER_IP" << EOF
        set -e
        
        # Stop and remove containers
        docker stop $CONTAINER_NAME 2>/dev/null || true
        docker rm $CONTAINER_NAME 2>/dev/null || true
        docker-compose down 2>/dev/null || true
        
        # Remove images
        docker rmi $CONTAINER_NAME 2>/dev/null || true
        
        # Remove Nginx config
        sudo rm -f /etc/nginx/sites-enabled/app
        sudo rm -f /etc/nginx/sites-available/app
        sudo systemctl reload nginx
        
        # Remove app directory
        rm -rf ~/app
        
        echo "Cleanup completed"
EOF
    
    # Remove local project directory
    rm -rf "$PROJECT_DIR"
    
    log_success "Cleanup completed"
}

# Main function
main() {
    log_info "Starting deployment script..."
    
    # Check for cleanup flag
    if [[ "${1:-}" == "--cleanup" ]]; then
        CLEANUP_MODE=true
        collect_parameters
        cleanup_deployment
        exit 0
    fi
    
    # Normal deployment flow
    collect_parameters
    clone_repository
    validate_docker_files
    test_ssh_connection
    prepare_remote_environment
    deploy_application
    configure_nginx
    validate_deployment
    
    log_success "Deployment completed successfully!"
    log_info "Application is accessible at: http://$SERVER_IP"
    log_info "Log file: $LOG_FILE"
}

# Script usage
usage() {
    echo "Usage: $0 [--cleanup]"
    echo "  --cleanup    Remove all deployed resources"
    exit 1
}

# Handle script arguments
if [[ "${1:-}" == "-h" ]] || [[ "${1:-}" == "--help" ]]; then
    usage
fi

# Run main function
main "$@"