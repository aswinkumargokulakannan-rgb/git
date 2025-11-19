#!/bin/bash

################################################################################
# Automated Gitea Installation Script
# Organization: Athryan (git.athryan.com)
# Description: Automated installation of Gitea with Docker on Ubuntu
################################################################################

set -e  # Exit on any error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
DOMAIN="git.athryan.com"
INSTALL_DIR="/opt/gitea"
BACKUP_DIR="/opt/gitea-backup"
SSH_PORT="2222"
HTTP_PORT="3000"

################################################################################
# Functions
################################################################################

print_header() {
    echo -e "${BLUE}"
    echo "=========================================="
    echo "$1"
    echo "=========================================="
    echo -e "${NC}"
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ $1${NC}"
}

check_root() {
    if [ "$EUID" -ne 0 ]; then
        print_error "This script must be run as root or with sudo"
        exit 1
    fi
}

check_os() {
    if [ ! -f /etc/os-release ]; then
        print_error "Cannot detect OS. This script supports Ubuntu/Debian only."
        exit 1
    fi

    . /etc/os-release

    if [[ "$ID" != "ubuntu" && "$ID" != "debian" ]]; then
        print_error "This script supports Ubuntu/Debian only. Detected: $ID"
        exit 1
    fi

    print_success "OS detected: $PRETTY_NAME"
}

check_requirements() {
    print_header "Checking System Requirements"

    # Check CPU cores
    local cpu_cores=$(nproc)
    if [ "$cpu_cores" -lt 2 ]; then
        print_warning "Recommended: 2+ CPU cores. Detected: $cpu_cores"
    else
        print_success "CPU cores: $cpu_cores"
    fi

    # Check RAM
    local total_ram=$(free -g | awk '/^Mem:/{print $2}')
    if [ "$total_ram" -lt 2 ]; then
        print_warning "Recommended: 4GB RAM. Detected: ${total_ram}GB"
    else
        print_success "RAM: ${total_ram}GB"
    fi

    # Check disk space
    local free_space=$(df -BG / | awk 'NR==2 {print $4}' | sed 's/G//')
    if [ "$free_space" -lt 20 ]; then
        print_error "Insufficient disk space. Required: 20GB, Available: ${free_space}GB"
        exit 1
    else
        print_success "Disk space: ${free_space}GB available"
    fi
}

confirm_installation() {
    print_header "Installation Configuration"
    echo ""
    echo "Domain: $DOMAIN"
    echo "Installation Directory: $INSTALL_DIR"
    echo "Backup Directory: $BACKUP_DIR"
    echo "Git SSH Port: $SSH_PORT"
    echo "HTTP Port: $HTTP_PORT"
    echo ""
    echo -n "Proceed with installation? (yes/no): "
    read CONFIRM

    if [ "$CONFIRM" != "yes" ]; then
        print_info "Installation cancelled by user"
        exit 0
    fi
}

update_system() {
    print_header "Updating System"

    apt update
    apt upgrade -y
    apt install -y curl wget git unzip

    print_success "System updated"
}

install_docker() {
    print_header "Installing Docker"

    # Check if Docker is already installed
    if command -v docker &> /dev/null; then
        print_info "Docker already installed. Version: $(docker --version)"
        return
    fi

    # Install Docker
    curl -fsSL https://get.docker.com -o get-docker.sh
    sh get-docker.sh
    rm get-docker.sh

    # Install Docker Compose
    apt install -y docker-compose

    # Start and enable Docker
    systemctl start docker
    systemctl enable docker

    print_success "Docker installed successfully"
    docker --version
    docker-compose --version
}

generate_password() {
    # Generate a strong random password
    openssl rand -base64 32 | tr -d "=+/" | cut -c1-25
}

create_directories() {
    print_header "Creating Directories"

    mkdir -p "$INSTALL_DIR"
    mkdir -p "$BACKUP_DIR/backups"
    mkdir -p /var/log/gitea

    print_success "Directories created"
}

create_docker_compose() {
    print_header "Creating Docker Compose Configuration"

    local db_password=$(generate_password)

    print_info "Generated secure database password"

    cat > "${INSTALL_DIR}/docker-compose.yml" << 'EOF'
version: "3"

networks:
  gitea:
    external: false

services:
  server:
    image: gitea/gitea:latest
    container_name: gitea
    environment:
      - USER_UID=1000
      - USER_GID=1000
      - GITEA__database__DB_TYPE=postgres
      - GITEA__database__HOST=db:5432
      - GITEA__database__NAME=gitea
      - GITEA__database__USER=gitea
      - GITEA__database__PASSWD=${DB_PASSWORD}
      - GITEA__server__DOMAIN=${DOMAIN}
      - GITEA__server__SSH_DOMAIN=${DOMAIN}
      - GITEA__server__ROOT_URL=https://${DOMAIN}/
      - GITEA__server__OFFLINE_MODE=false
      - GITEA__server__SSH_PORT=${SSH_PORT}
      - GITEA__server__LFS_START_SERVER=true
      - GITEA__service__DISABLE_REGISTRATION=true
      - GITEA__service__REQUIRE_SIGNIN_VIEW=true
      - GITEA__service__DEFAULT_KEEP_EMAIL_PRIVATE=true
      - GITEA__repository__DEFAULT_PRIVATE=true
      - GITEA__metrics__ENABLED=true
      - GITEA__log__MODE=console,file
      - GITEA__log__LEVEL=Info
    restart: always
    networks:
      - gitea
    volumes:
      - ./data:/data
      - /etc/timezone:/etc/timezone:ro
      - /etc/localtime:/etc/localtime:ro
    ports:
      - "3000:3000"
      - "2222:22"
    depends_on:
      - db
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:3000"]
      interval: 30s
      timeout: 10s
      retries: 3

  db:
    image: postgres:14-alpine
    container_name: gitea-db
    restart: always
    environment:
      - POSTGRES_USER=gitea
      - POSTGRES_PASSWORD=${DB_PASSWORD}
      - POSTGRES_DB=gitea
      - PGDATA=/var/lib/postgresql/data
    networks:
      - gitea
    volumes:
      - ./postgres:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U gitea"]
      interval: 30s
      timeout: 10s
      retries: 3
EOF

    # Replace variables
    sed -i "s/\${DB_PASSWORD}/$db_password/g" "${INSTALL_DIR}/docker-compose.yml"
    sed -i "s/\${DOMAIN}/$DOMAIN/g" "${INSTALL_DIR}/docker-compose.yml"
    sed -i "s/\${SSH_PORT}/$SSH_PORT/g" "${INSTALL_DIR}/docker-compose.yml"

    # Save password securely
    echo "Database Password: $db_password" > "${INSTALL_DIR}/.credentials"
    chmod 600 "${INSTALL_DIR}/.credentials"

    print_success "Docker Compose configuration created"
    print_warning "Database password saved in: ${INSTALL_DIR}/.credentials"
}

start_gitea() {
    print_header "Starting Gitea Services"

    cd "$INSTALL_DIR"
    docker-compose up -d

    print_info "Waiting for services to start..."
    sleep 15

    # Check if containers are running
    if docker ps | grep -q gitea; then
        print_success "Gitea services started successfully"
    else
        print_error "Failed to start Gitea services"
        docker-compose logs
        exit 1
    fi
}

install_nginx() {
    print_header "Installing Nginx"

    apt install -y nginx

    systemctl start nginx
    systemctl enable nginx

    print_success "Nginx installed"
}

configure_nginx() {
    print_header "Configuring Nginx Reverse Proxy"

    cat > "/etc/nginx/sites-available/gitea" << EOF
# Redirect HTTP to HTTPS
server {
    listen 80;
    listen [::]:80;
    server_name ${DOMAIN};

    location /.well-known/acme-challenge/ {
        root /var/www/html;
    }

    location / {
        return 301 https://\$server_name\$request_uri;
    }
}

# HTTPS server
server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name ${DOMAIN};

    # SSL configuration will be added by certbot
    ssl_certificate /etc/ssl/certs/ssl-cert-snakeoil.pem;
    ssl_certificate_key /etc/ssl/private/ssl-cert-snakeoil.key;

    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_prefer_server_ciphers on;

    client_max_body_size 512M;
    client_body_timeout 300s;

    access_log /var/log/nginx/gitea_access.log;
    error_log /var/log/nginx/gitea_error.log;

    location / {
        proxy_pass http://localhost:3000;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_connect_timeout 600;
        proxy_send_timeout 600;
        proxy_read_timeout 600;
        proxy_buffering off;
        proxy_request_buffering off;
    }
}
EOF

    # Enable site
    ln -sf /etc/nginx/sites-available/gitea /etc/nginx/sites-enabled/
    rm -f /etc/nginx/sites-enabled/default

    # Test configuration
    nginx -t

    systemctl reload nginx

    print_success "Nginx configured"
}

setup_ssl() {
    print_header "Setting up SSL Certificate"

    apt install -y certbot python3-certbot-nginx

    echo ""
    echo "Choose SSL certificate option:"
    echo "1) Let's Encrypt (requires public domain)"
    echo "2) Self-signed certificate (for testing/internal use)"
    echo -n "Enter choice (1 or 2): "
    read SSL_CHOICE

    if [ "$SSL_CHOICE" = "1" ]; then
        print_info "Obtaining Let's Encrypt certificate..."
        certbot --nginx -d "$DOMAIN" --non-interactive --agree-tos --register-unsafely-without-email || {
            print_warning "Let's Encrypt failed. Using self-signed certificate instead."
            SSL_CHOICE="2"
        }
    fi

    if [ "$SSL_CHOICE" = "2" ]; then
        print_info "Generating self-signed certificate..."
        openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
            -keyout /etc/ssl/private/gitea-selfsigned.key \
            -out /etc/ssl/certs/gitea-selfsigned.crt \
            -subj "/C=US/ST=State/L=City/O=Athryan/CN=$DOMAIN"

        # Update nginx config
        sed -i "s|ssl_certificate .*|ssl_certificate /etc/ssl/certs/gitea-selfsigned.crt;|g" /etc/nginx/sites-available/gitea
        sed -i "s|ssl_certificate_key .*|ssl_certificate_key /etc/ssl/private/gitea-selfsigned.key;|g" /etc/nginx/sites-available/gitea

        systemctl reload nginx
    fi

    print_success "SSL certificate configured"
}

configure_firewall() {
    print_header "Configuring Firewall"

    apt install -y ufw

    # Configure UFW
    ufw --force reset
    ufw default deny incoming
    ufw default allow outgoing
    ufw allow 22/tcp comment 'SSH'
    ufw allow 80/tcp comment 'HTTP'
    ufw allow 443/tcp comment 'HTTPS'
    ufw allow ${SSH_PORT}/tcp comment 'Git SSH'
    ufw --force enable

    print_success "Firewall configured"
    ufw status
}

setup_backup_cron() {
    print_header "Setting up Automated Backups"

    # Check if backup script exists
    local backup_script="${BACKUP_DIR}/gitea-backup.sh"

    if [ -f "../deployment/gitea-backup.sh" ]; then
        cp ../deployment/gitea-backup.sh "$backup_script"
    else
        print_warning "Backup script not found. Please copy it manually to $backup_script"
        return
    fi

    chmod +x "$backup_script"

    # Add to crontab
    (crontab -l 2>/dev/null; echo "0 2 * * * $backup_script >> /var/log/gitea-backup.log 2>&1") | crontab -

    print_success "Automated backups configured (daily at 2 AM)"
}

print_summary() {
    print_header "Installation Complete!"

    local server_ip=$(hostname -I | awk '{print $1}')

    echo ""
    echo -e "${GREEN}✓ Gitea has been installed successfully!${NC}"
    echo ""
    echo "Access your Gitea instance:"
    echo "  • URL: https://$DOMAIN"
    echo "  • Local IP: http://$server_ip:3000"
    echo ""
    echo "Next steps:"
    echo "  1. Open https://$DOMAIN in your browser"
    echo "  2. Complete the initial setup (database is pre-configured)"
    echo "  3. Create administrator account"
    echo "  4. Create your organization"
    echo ""
    echo "Important files:"
    echo "  • Installation: $INSTALL_DIR"
    echo "  • Credentials: ${INSTALL_DIR}/.credentials"
    echo "  • Backups: ${BACKUP_DIR}/backups"
    echo "  • Docker Compose: ${INSTALL_DIR}/docker-compose.yml"
    echo ""
    echo "Useful commands:"
    echo "  • View logs: docker-compose -f ${INSTALL_DIR}/docker-compose.yml logs -f"
    echo "  • Restart: docker-compose -f ${INSTALL_DIR}/docker-compose.yml restart"
    echo "  • Status: docker-compose -f ${INSTALL_DIR}/docker-compose.yml ps"
    echo "  • Backup: sudo ${BACKUP_DIR}/gitea-backup.sh"
    echo ""
    echo "Documentation: See QUICKSTART.md and docs/SELF_HOSTED_GIT_SETUP.md"
    echo ""
    echo -e "${YELLOW}⚠  Remember to:${NC}"
    echo "  • Change default passwords"
    echo "  • Disable self-registration in Gitea settings"
    echo "  • Configure domain DNS to point to this server"
    echo ""
}

################################################################################
# Main Execution
################################################################################

main() {
    clear

    print_header "Gitea Self-Hosted Git Server Installation"
    echo "Organization: Athryan"
    echo "Domain: $DOMAIN"
    echo ""

    check_root
    check_os
    check_requirements
    confirm_installation

    update_system
    install_docker
    create_directories
    create_docker_compose
    start_gitea
    install_nginx
    configure_nginx
    setup_ssl
    configure_firewall
    setup_backup_cron

    print_summary
}

# Execute main function
main "$@"
