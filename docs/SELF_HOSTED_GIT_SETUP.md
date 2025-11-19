# Self-Hosted Git Server Setup Guide
## Organization: git.athryan.com

## Table of Contents
1. [Solution Comparison](#solution-comparison)
2. [VM Requirements](#vm-requirements)
3. [Installation Guide](#installation-guide)
4. [Domain & SSL Configuration](#domain--ssl-configuration)
5. [Initial Setup via GUI](#initial-setup-via-gui)
6. [User & Organization Management](#user--organization-management)
7. [Monitoring & Audit Logs](#monitoring--audit-logs)
8. [Backup Strategy](#backup-strategy)
9. [Developer Onboarding](#developer-onboarding)

---

## Solution Comparison

### Recommended: Gitea (Primary Choice)

**Pros:**
- Lightweight (low resource usage)
- Easy to install and maintain
- Modern, intuitive GUI
- Built-in CI/CD (Gitea Actions)
- Fast performance
- Active community
- All features via GUI

**Specs Required:**
- CPU: 2 cores
- RAM: 2-4 GB
- Storage: 20 GB (+ repository storage)
- OS: Ubuntu 22.04 LTS or Debian 12

### Alternative: GitLab Community Edition

**Pros:**
- Enterprise-grade features
- Comprehensive CI/CD
- Advanced analytics
- Extensive integrations

**Cons:**
- Resource heavy (8GB RAM minimum)
- More complex setup
- Slower performance

---

## VM Requirements

### For Gitea (Recommended)

Create a VM in Proxmox with:

```
OS: Ubuntu 22.04 LTS
CPU: 2 cores (4 recommended)
RAM: 4 GB (8 GB for >50 users)
Storage:
  - System: 20 GB
  - Data: 100+ GB (depending on repository size)
Network: Bridged adapter with static IP
```

### Proxmox VM Creation Steps (GUI)

1. **In Proxmox Web UI:**
   - Click "Create VM"
   - General:
     - Node: Select your node
     - VM ID: (auto)
     - Name: `git-server`

   - OS:
     - ISO image: Ubuntu 22.04 LTS
     - Type: Linux
     - Version: 6.x - 2.6 Kernel

   - System:
     - QEMU Agent: ✓ (enable)
     - SCSI Controller: VirtIO SCSI

   - Disks:
     - Bus/Device: SCSI 0
     - Storage: local-lvm
     - Size: 120 GB
     - Cache: Write back
     - Discard: ✓

   - CPU:
     - Cores: 4
     - Type: host

   - Memory:
     - RAM: 4096 MB (4 GB)
     - Minimum: 2048 MB
     - Ballooning: ✓

   - Network:
     - Bridge: vmbr0
     - Model: VirtIO
     - Firewall: ✓

2. **Start VM and Install Ubuntu:**
   - Select VM → Console → Start
   - Follow Ubuntu installation wizard
   - Set hostname: `git-server`
   - Create admin user
   - Install OpenSSH server

---

## Installation Guide

### Option 1: Docker Compose (Recommended - Easiest)

#### Step 1: Install Docker

SSH into your VM or use Proxmox console:

```bash
# Update system
sudo apt update && sudo apt upgrade -y

# Install Docker
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh

# Install Docker Compose
sudo apt install docker-compose -y

# Add your user to docker group
sudo usermod -aG docker $USER
newgrp docker

# Verify installation
docker --version
docker-compose --version
```

#### Step 2: Create Gitea Directory Structure

```bash
# Create application directory
sudo mkdir -p /opt/gitea/{data,config}
cd /opt/gitea

# Set permissions
sudo chown -R $USER:$USER /opt/gitea
```

#### Step 3: Create Docker Compose File

```bash
nano docker-compose.yml
```

**Paste this configuration:**

```yaml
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
      - GITEA__database__PASSWD=gitea_secure_password_change_this
      - GITEA__server__DOMAIN=git.athryan.com
      - GITEA__server__SSH_DOMAIN=git.athryan.com
      - GITEA__server__ROOT_URL=https://git.athryan.com/
      - GITEA__server__OFFLINE_MODE=false
      - GITEA__service__DISABLE_REGISTRATION=true
      - GITEA__service__REQUIRE_SIGNIN_VIEW=true
      - GITEA__security__INSTALL_LOCK=false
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

  db:
    image: postgres:14
    container_name: gitea-db
    restart: always
    environment:
      - POSTGRES_USER=gitea
      - POSTGRES_PASSWORD=gitea_secure_password_change_this
      - POSTGRES_DB=gitea
    networks:
      - gitea
    volumes:
      - ./postgres:/var/lib/postgresql/data
    ports:
      - "5432:5432"
```

**Important:** Change `gitea_secure_password_change_this` to a strong password!

#### Step 4: Start Gitea

```bash
# Start services
docker-compose up -d

# Check status
docker-compose ps

# View logs
docker-compose logs -f
```

#### Step 5: Access Web Interface

1. Open browser: `http://YOUR_VM_IP:3000`
2. You'll see the initial configuration page

---

### Option 2: Native Installation (Alternative)

If you prefer non-Docker installation:

```bash
# Install dependencies
sudo apt update
sudo apt install git curl wget postgresql postgresql-contrib -y

# Create git user
sudo adduser --system --shell /bin/bash --gecos 'Git Version Control' --group --disabled-password --home /home/git git

# Download Gitea
wget -O gitea https://dl.gitea.com/gitea/latest/gitea-latest-linux-amd64
chmod +x gitea
sudo mv gitea /usr/local/bin/gitea

# Create directories
sudo mkdir -p /var/lib/gitea/{custom,data,log}
sudo chown -R git:git /var/lib/gitea/
sudo chmod -R 750 /var/lib/gitea/
sudo mkdir /etc/gitea
sudo chown root:git /etc/gitea
sudo chmod 770 /etc/gitea

# Setup PostgreSQL
sudo -u postgres psql -c "CREATE USER gitea WITH PASSWORD 'your_password';"
sudo -u postgres psql -c "CREATE DATABASE gitea OWNER gitea;"

# Create systemd service
sudo nano /etc/systemd/system/gitea.service
```

**Paste this service file:**

```ini
[Unit]
Description=Gitea (Git with a cup of tea)
After=syslog.target
After=network.target
After=postgresql.service

[Service]
RestartSec=2s
Type=simple
User=git
Group=git
WorkingDirectory=/var/lib/gitea/
ExecStart=/usr/local/bin/gitea web --config /etc/gitea/app.ini
Restart=always
Environment=USER=git HOME=/home/git GITEA_WORK_DIR=/var/lib/gitea

[Install]
WantedBy=multi-user.target
```

**Start service:**

```bash
sudo systemctl daemon-reload
sudo systemctl enable gitea
sudo systemctl start gitea
sudo systemctl status gitea
```

---

## Domain & SSL Configuration

### Step 1: Configure Domain DNS

In your domain registrar (athryan.com):

1. Create an A record:
   ```
   Type: A
   Name: git
   Value: YOUR_VM_PUBLIC_IP
   TTL: 3600
   ```

2. If using internal network, configure in your local DNS server

### Step 2: Install Nginx Reverse Proxy

```bash
# Install Nginx
sudo apt install nginx certbot python3-certbot-nginx -y

# Create Nginx configuration
sudo nano /etc/nginx/sites-available/gitea
```

**Paste this configuration:**

```nginx
server {
    listen 80;
    server_name git.athryan.com;

    client_max_body_size 512M;

    location / {
        proxy_pass http://localhost:3000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

**Enable site:**

```bash
sudo ln -s /etc/nginx/sites-available/gitea /etc/nginx/sites-enabled/
sudo nginx -t
sudo systemctl reload nginx
```

### Step 3: Setup SSL Certificate

#### Option A: Let's Encrypt (For Public Domain)

```bash
# Obtain certificate
sudo certbot --nginx -d git.athryan.com

# Auto-renewal is configured automatically
# Test renewal
sudo certbot renew --dry-run
```

#### Option B: Self-Signed Certificate (For Internal Use)

```bash
# Generate certificate
sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout /etc/ssl/private/gitea-selfsigned.key \
  -out /etc/ssl/certs/gitea-selfsigned.crt

# Update Nginx config
sudo nano /etc/nginx/sites-available/gitea
```

Add SSL configuration:

```nginx
server {
    listen 443 ssl http2;
    server_name git.athryan.com;

    ssl_certificate /etc/ssl/certs/gitea-selfsigned.crt;
    ssl_certificate_key /etc/ssl/private/gitea-selfsigned.key;

    client_max_body_size 512M;

    location / {
        proxy_pass http://localhost:3000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}

server {
    listen 80;
    server_name git.athryan.com;
    return 301 https://$server_name$request_uri;
}
```

```bash
sudo systemctl reload nginx
```

---

## Initial Setup via GUI

### Step 1: Access Initial Setup

1. Open browser: `https://git.athryan.com`
2. You'll see the installation page

### Step 2: Complete Initial Configuration (GUI)

**Database Settings:**
- Database Type: `PostgreSQL`
- Host: `db:5432` (if using Docker) or `localhost:5432` (native)
- Username: `gitea`
- Password: (the password you set earlier)
- Database Name: `gitea`

**General Settings:**
- Site Title: `Athryan Git`
- Repository Root Path: `/data/git/repositories` (Docker) or `/var/lib/gitea/data/gitea-repositories` (native)
- Git LFS Root Path: `/data/git/lfs` (Docker)
- Run As Username: `git`
- SSH Server Domain: `git.athryan.com`
- SSH Port: `2222` (Docker) or `22` (native)
- HTTP Port: `3000`
- Base URL: `https://git.athryan.com/`
- Log Path: `/data/gitea/log` (Docker)

**Optional Settings (Click to expand):**

**Email Settings:**
- SMTP Host: (your SMTP server)
- Send Email As: `noreply@athryan.com`
- ✓ Require Sign-In to View Pages
- ✗ Enable Self-Registration (disable for controlled access)
- ✓ Enable OpenID Sign-In
- ✓ Disable Gravatar

**Server and Third-Party Service Settings:**
- ✓ Enable Local Mode (for offline use)
- ✓ Disable Gravatar
- ✓ Enable Federated Avatar Lookup

**Administrator Account Settings:**
- Administrator Username: `admin`
- Password: (strong password)
- Email Address: `admin@athryan.com`

Click **Install Gitea**

### Step 3: Login

1. After installation, you'll be redirected to login page
2. Login with admin credentials
3. You're now in the Gitea GUI!

---

## User & Organization Management

### Creating Users (GUI)

1. **Login as admin**
2. Click **avatar (top right)** → **Site Administration**
3. Click **User Accounts** tab
4. Click **Create User Account**
5. Fill in:
   - Username
   - Email
   - Password
   - ✓ Make user administrator (if needed)
6. Click **Create User Account**

### Creating Organization (GUI)

1. Click **+** (top right) → **New Organization**
2. Fill in:
   - Organization Name: `athryan`
   - Visibility: `Private` (only members can see)
3. Click **Create Organization**

### Creating Teams in Organization (GUI)

1. Go to Organization page
2. Click **Teams** tab
3. Click **New Team**
4. Fill in:
   - Team Name (e.g., `developers`, `devops`, `frontend`)
   - Description
   - Permission:
     - **Read**: Can only view
     - **Write**: Can push code
     - **Admin**: Full control
5. Click **Create Team**
6. Add members to team

### Managing Permissions (GUI)

**Repository Permissions:**
1. Go to repository → **Settings** → **Collaborators**
2. Add users/teams with specific permissions:
   - Read
   - Write
   - Admin

**Organization Permissions:**
1. Organization → **Teams**
2. Select team → **Repositories** tab
3. Add repositories with permissions

---

## Monitoring & Audit Logs

### Built-in Monitoring Features (GUI)

1. **Site Administration** → **Dashboard**
   - Shows:
     - Total users
     - Total repositories
     - Total organizations
     - System status
     - Database connections
     - Cache statistics

2. **Monitor Operations**
   - **Site Administration** → **Monitoring**
   - **Process Monitor**: View running processes
   - **Cron Tasks**: Scheduled tasks status

3. **User Activity**
   - **Site Administration** → **User Accounts**
   - View last login, account creation date
   - Can disable/delete users

### Audit Logs (GUI)

1. **Site Administration** → **Configuration** → **Security**
2. Enable audit logging
3. View logs: **Site Administration** → **System Notices**

### Advanced Monitoring (CLI)

**Install Prometheus + Grafana for advanced monitoring:**

```bash
# Create monitoring docker-compose file
nano /opt/gitea/monitoring-compose.yml
```

```yaml
version: '3'

services:
  prometheus:
    image: prom/prometheus:latest
    container_name: prometheus
    volumes:
      - ./prometheus.yml:/etc/prometheus/prometheus.yml
      - prometheus-data:/prometheus
    ports:
      - "9090:9090"
    restart: always

  grafana:
    image: grafana/grafana:latest
    container_name: grafana
    ports:
      - "3001:3000"
    environment:
      - GF_SECURITY_ADMIN_PASSWORD=admin
    volumes:
      - grafana-data:/var/lib/grafana
    restart: always

volumes:
  prometheus-data:
  grafana-data:
```

**Create Prometheus config:**

```bash
nano /opt/gitea/prometheus.yml
```

```yaml
global:
  scrape_interval: 15s

scrape_configs:
  - job_name: 'gitea'
    static_configs:
      - targets: ['localhost:3000']
```

**Enable Gitea metrics:**

Edit `docker-compose.yml` and add:
```yaml
      - GITEA__metrics__ENABLED=true
```

**Start monitoring:**
```bash
cd /opt/gitea
docker-compose -f monitoring-compose.yml up -d
```

Access Grafana: `http://YOUR_VM_IP:3001` (admin/admin)

---

## Backup Strategy

### Automated Backup Script (GUI + CLI)

```bash
# Create backup script
sudo mkdir -p /opt/gitea-backup
sudo nano /opt/gitea-backup/backup.sh
```

```bash
#!/bin/bash
# Gitea Backup Script

BACKUP_DIR="/opt/gitea-backup/backups"
DATE=$(date +%Y%m%d_%H%M%S)
BACKUP_NAME="gitea-backup-${DATE}"

mkdir -p ${BACKUP_DIR}

echo "Starting Gitea backup: ${BACKUP_NAME}"

# Stop gitea temporarily for consistent backup (optional)
# docker-compose -f /opt/gitea/docker-compose.yml stop server

# Backup using Gitea's built-in backup
docker exec gitea /usr/local/bin/gitea dump -c /data/gitea/conf/app.ini -f /data/${BACKUP_NAME}.zip

# Copy backup to backup directory
docker cp gitea:/data/${BACKUP_NAME}.zip ${BACKUP_DIR}/
docker exec gitea rm /data/${BACKUP_NAME}.zip

# Restart gitea
# docker-compose -f /opt/gitea/docker-compose.yml start server

# Keep only last 7 days of backups
find ${BACKUP_DIR} -name "gitea-backup-*.zip" -mtime +7 -delete

echo "Backup completed: ${BACKUP_DIR}/${BACKUP_NAME}.zip"

# Optional: Upload to remote storage
# rsync -avz ${BACKUP_DIR}/${BACKUP_NAME}.zip user@backup-server:/backups/
```

```bash
# Make executable
sudo chmod +x /opt/gitea-backup/backup.sh

# Test backup
sudo /opt/gitea-backup/backup.sh
```

### Schedule Automatic Backups

```bash
# Edit crontab
sudo crontab -e
```

Add this line for daily backup at 2 AM:
```
0 2 * * * /opt/gitea-backup/backup.sh >> /var/log/gitea-backup.log 2>&1
```

### Restore from Backup

```bash
# Stop Gitea
cd /opt/gitea
docker-compose down

# Clear existing data
sudo rm -rf ./data/*

# Extract backup
unzip /opt/gitea-backup/backups/gitea-backup-YYYYMMDD_HHMMSS.zip -d ./

# Restore data
sudo mv data/* ./data/

# Start Gitea
docker-compose up -d
```

---

## Developer Onboarding

### For New Developers

#### 1. Admin Creates Account (GUI)

1. Login as admin
2. Site Administration → User Accounts → Create User
3. Provide credentials to developer

#### 2. Add to Organization & Teams (GUI)

1. Go to Organization (athryan)
2. Teams → Select appropriate team (e.g., developers)
3. Add member → Search username → Add

#### 3. Developer First-Time Setup

**Email to new developer:**

```
Welcome to Athryan Git!

Your account has been created:
- URL: https://git.athryan.com
- Username: [username]
- Temporary Password: [password]

First-time setup:
1. Login and change your password
2. Add your SSH key (Settings → SSH/GPG Keys)
3. Configure your Git client (see below)

Git Configuration:
git config --global user.name "Your Name"
git config --global user.email "your.email@athryan.com"

Clone a repository:
git clone https://git.athryan.com/athryan/project-name.git

Or with SSH:
git clone git@git.athryan.com:athryan/project-name.git

For support, contact: admin@athryan.com
```

#### 4. SSH Key Setup (Developer - GUI)

1. Generate SSH key (on developer machine):
   ```bash
   ssh-keygen -t ed25519 -C "your.email@athryan.com"
   ```

2. Copy public key:
   ```bash
   cat ~/.ssh/id_ed25519.pub
   ```

3. In Gitea GUI:
   - Login → Settings (top right)
   - SSH / GPG Keys → Add Key
   - Paste public key
   - Save

4. Test connection:
   ```bash
   ssh -T git@git.athryan.com -p 2222
   ```

---

## Access Control Matrix

| Role | Create Repos | Push Code | Create Issues | Admin Panel | Delete Repos |
|------|-------------|-----------|---------------|-------------|--------------|
| Admin | ✓ | ✓ | ✓ | ✓ | ✓ |
| Team Owner | ✓ | ✓ | ✓ | ✗ | ✓ (team repos) |
| Team Write | ✗ | ✓ | ✓ | ✗ | ✗ |
| Team Read | ✗ | ✗ | ✓ | ✗ | ✗ |

---

## Security Hardening

### Firewall Configuration

```bash
# Install UFW
sudo apt install ufw -y

# Default policies
sudo ufw default deny incoming
sudo ufw default allow outgoing

# Allow SSH
sudo ufw allow 22/tcp

# Allow HTTP/HTTPS
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp

# Allow Git SSH
sudo ufw allow 2222/tcp

# Enable firewall
sudo ufw enable
sudo ufw status
```

### Additional Security Settings (GUI)

1. **Site Administration** → **Configuration** → **Security**
   - ✓ Enable two-factor authentication
   - ✓ Require signed commits (optional)
   - Set minimum password length: 12
   - ✓ Enable password complexity check

2. **Site Administration** → **Configuration** → **Service**
   - ✗ Disable self-registration
   - ✓ Require sign-in to view pages
   - ✓ Enable CAPTCHA on registration (if enabled)

---

## Maintenance Commands

### Docker Management

```bash
# View logs
docker-compose -f /opt/gitea/docker-compose.yml logs -f

# Restart services
docker-compose -f /opt/gitea/docker-compose.yml restart

# Update Gitea
docker-compose -f /opt/gitea/docker-compose.yml pull
docker-compose -f /opt/gitea/docker-compose.yml up -d

# View resource usage
docker stats gitea gitea-db
```

### Database Maintenance

```bash
# Access database
docker exec -it gitea-db psql -U gitea

# Backup database only
docker exec gitea-db pg_dump -U gitea gitea > gitea-db-backup.sql

# Restore database
docker exec -i gitea-db psql -U gitea gitea < gitea-db-backup.sql
```

---

## Troubleshooting

### Common Issues

**1. Can't access Gitea after installation**
```bash
# Check if services are running
docker-compose ps

# Check logs
docker-compose logs -f server

# Check Nginx
sudo systemctl status nginx
sudo nginx -t
```

**2. Git push/pull fails**
```bash
# Check SSH port
sudo ufw status
sudo netstat -tlnp | grep 2222

# Test connection
ssh -T git@git.athryan.com -p 2222 -v
```

**3. Database connection errors**
```bash
# Check database
docker-compose logs db

# Restart database
docker-compose restart db
```

**4. Out of disk space**
```bash
# Check disk usage
df -h

# Clean Docker
docker system prune -a

# Check Gitea data
du -sh /opt/gitea/data
```

---

## Support & Resources

- **Gitea Documentation**: https://docs.gitea.com
- **Gitea Community**: https://discourse.gitea.io
- **Configuration Cheat Sheet**: https://docs.gitea.com/administration/config-cheat-sheet

---

## Quick Reference Commands

```bash
# Start Gitea
docker-compose -f /opt/gitea/docker-compose.yml up -d

# Stop Gitea
docker-compose -f /opt/gitea/docker-compose.yml down

# View logs
docker-compose -f /opt/gitea/docker-compose.yml logs -f

# Backup
docker exec gitea /usr/local/bin/gitea dump

# Update
docker-compose pull && docker-compose up -d

# Check status
docker-compose ps
systemctl status nginx
```

---

**Document Version**: 1.0
**Last Updated**: 2025-11-19
**Maintained By**: Athryan IT Team
