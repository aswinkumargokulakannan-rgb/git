# Deployment Files for Gitea Self-Hosted Git Server
## Athryan Organization (git.athryan.com)

This directory contains all the necessary files to deploy and manage your self-hosted Gitea Git server.

---

## 📁 Files Overview

### 1. `install-gitea.sh` ⭐ RECOMMENDED
**Automated installation script** - The easiest way to get started!

- Fully automated installation
- Checks system requirements
- Installs Docker, Gitea, Nginx, SSL
- Configures firewall
- Sets up automated backups

**Usage:**
```bash
# Make executable
chmod +x install-gitea.sh

# Run with sudo
sudo ./install-gitea.sh
```

**What it does:**
- ✓ Installs all dependencies
- ✓ Creates secure configuration
- ✓ Generates strong passwords
- ✓ Sets up reverse proxy
- ✓ Configures SSL (Let's Encrypt or self-signed)
- ✓ Enables firewall
- ✓ Schedules automated backups

**Time:** ~10-15 minutes

---

### 2. `docker-compose.yml`
Ready-to-use Docker Compose configuration for Gitea and PostgreSQL.

**Features:**
- Gitea latest version
- PostgreSQL 14 database
- Secure default settings
- Self-registration disabled
- Private repositories by default
- Metrics enabled for monitoring

**Manual usage:**
```bash
# Edit passwords in the file first!
nano docker-compose.yml

# Start services
docker-compose up -d

# View logs
docker-compose logs -f

# Stop services
docker-compose down
```

**Important:** Change `CHANGE_THIS_PASSWORD_STRONG_PASSWORD_HERE` before using!

---

### 3. `nginx-gitea.conf`
Nginx reverse proxy configuration template.

**Features:**
- HTTP to HTTPS redirect
- SSL/TLS configuration
- Security headers
- WebSocket support
- Rate limiting
- Large file upload support (512MB)

**Usage:**
```bash
# Copy to Nginx sites
sudo cp nginx-gitea.conf /etc/nginx/sites-available/gitea

# Enable site
sudo ln -s /etc/nginx/sites-available/gitea /etc/nginx/sites-enabled/

# Test configuration
sudo nginx -t

# Reload Nginx
sudo systemctl reload nginx
```

---

### 4. `gitea-backup.sh`
Automated backup script with comprehensive features.

**Features:**
- Complete Gitea backup (repos, database, config)
- Separate database backup
- Backup verification
- Automatic cleanup (30-day retention)
- Optional remote backup (rsync/scp)
- Email/Slack notifications
- Backup manifest with checksums

**Usage:**
```bash
# Make executable
chmod +x gitea-backup.sh

# Edit configuration at top of file
nano gitea-backup.sh

# Run manual backup
sudo ./gitea-backup.sh

# Schedule daily backups (2 AM)
sudo crontab -e
# Add: 0 2 * * * /opt/gitea-backup/gitea-backup.sh >> /var/log/gitea-backup.log 2>&1
```

**Backup location:** `/opt/gitea-backup/backups/`

---

### 5. `gitea-restore.sh`
Restore Gitea from backup.

**Features:**
- Interactive backup selection
- Safety confirmation
- Emergency backup before restore
- Automatic database restoration
- Permission fixing
- Verification after restore

**Usage:**
```bash
# Make executable
chmod +x gitea-restore.sh

# Run restore (interactive)
sudo ./gitea-restore.sh

# Follow prompts to select backup
```

**⚠️ WARNING:** This will replace all current data!

---

## 🚀 Quick Start Options

### Option A: Automated Installation (Recommended)
**Best for:** First-time setup, fastest method

```bash
# 1. Download all files to /tmp
cd /tmp

# 2. Run automated installer
chmod +x install-gitea.sh
sudo ./install-gitea.sh

# 3. Follow prompts
# 4. Access https://git.athryan.com
```

**Time:** 10-15 minutes

---

### Option B: Manual Installation
**Best for:** Custom configurations, learning

```bash
# 1. Install Docker
curl -fsSL https://get.docker.com | sh
sudo apt install docker-compose -y

# 2. Create directory
sudo mkdir -p /opt/gitea
cd /opt/gitea

# 3. Copy docker-compose.yml
sudo cp /path/to/docker-compose.yml .

# 4. Edit passwords
sudo nano docker-compose.yml
# Change: CHANGE_THIS_PASSWORD_STRONG_PASSWORD_HERE

# 5. Start services
sudo docker-compose up -d

# 6. Install Nginx
sudo apt install nginx -y

# 7. Configure Nginx
sudo cp /path/to/nginx-gitea.conf /etc/nginx/sites-available/gitea
sudo ln -s /etc/nginx/sites-available/gitea /etc/nginx/sites-enabled/
sudo systemctl reload nginx

# 8. Setup SSL
sudo apt install certbot python3-certbot-nginx -y
sudo certbot --nginx -d git.athryan.com

# 9. Access https://git.athryan.com
```

**Time:** 30-45 minutes

---

## 📋 Pre-Installation Checklist

Before running any installation:

- [ ] Ubuntu 22.04 LTS or Debian 12 installed
- [ ] Root or sudo access
- [ ] Minimum 4GB RAM
- [ ] Minimum 20GB disk space
- [ ] Static IP address assigned
- [ ] Domain `git.athryan.com` DNS configured
- [ ] Ports 22, 80, 443, 2222 available
- [ ] Internet connection for downloading packages

---

## 🔧 Post-Installation Configuration

After installation, complete these steps via GUI:

### 1. Initial Setup (Web Interface)
1. Open `https://git.athryan.com`
2. Complete installation wizard:
   - Database: Pre-configured (leave as-is)
   - Site settings: Review and adjust
   - Admin account: Create strong credentials
3. Click "Install Gitea"

### 2. Create Organization
1. Login as admin
2. Click **+** → **New Organization**
3. Name: `athryan`
4. Visibility: Private
5. Create organization

### 3. Create Teams
1. Go to organization
2. Teams tab → New Team
3. Create:
   - Developers (Write)
   - DevOps (Admin)
   - Frontend (Write)
   - Backend (Write)

### 4. Create Users
1. Site Administration → User Accounts
2. Create User Account
3. Add users to appropriate teams

### 5. Setup Automated Backups
```bash
# Copy backup script
sudo cp gitea-backup.sh /opt/gitea-backup/
sudo chmod +x /opt/gitea-backup/gitea-backup.sh

# Test backup
sudo /opt/gitea-backup/gitea-backup.sh

# Schedule daily backups
sudo crontab -e
# Add: 0 2 * * * /opt/gitea-backup/gitea-backup.sh >> /var/log/gitea-backup.log 2>&1
```

---

## 🛠️ Maintenance Commands

### View Status
```bash
# Container status
docker ps

# Detailed info
docker-compose -f /opt/gitea/docker-compose.yml ps

# Resource usage
docker stats gitea gitea-db
```

### View Logs
```bash
# All logs
docker-compose -f /opt/gitea/docker-compose.yml logs -f

# Gitea only
docker logs -f gitea

# Database only
docker logs -f gitea-db

# Nginx
sudo tail -f /var/log/nginx/gitea_access.log
sudo tail -f /var/log/nginx/gitea_error.log
```

### Restart Services
```bash
# Restart all
docker-compose -f /opt/gitea/docker-compose.yml restart

# Restart Gitea only
docker restart gitea

# Restart database only
docker restart gitea-db

# Restart Nginx
sudo systemctl restart nginx
```

### Update Gitea
```bash
cd /opt/gitea

# Pull latest image
docker-compose pull

# Restart with new image
docker-compose up -d

# Verify
docker ps
docker logs gitea
```

### Backup Now
```bash
sudo /opt/gitea-backup/gitea-backup.sh
```

### Restore from Backup
```bash
sudo /opt/gitea-backup/gitea-restore.sh
```

---

## 🔐 Security Hardening

### Change Default Passwords
```bash
# Edit docker-compose.yml
sudo nano /opt/gitea/docker-compose.yml

# Change database password
# Restart services
docker-compose restart
```

### Enable Two-Factor Authentication (GUI)
1. Site Administration → Configuration → Security
2. Enable two-factor authentication
3. Require 2FA for admins

### Restrict Registration (GUI)
1. Site Administration → Configuration → Service
2. Disable self-registration ✓
3. Require sign-in to view pages ✓

### Configure Firewall
```bash
# Already done by install script, but manually:
sudo ufw allow 22/tcp   # SSH
sudo ufw allow 80/tcp   # HTTP
sudo ufw allow 443/tcp  # HTTPS
sudo ufw allow 2222/tcp # Git SSH
sudo ufw enable
```

### Regular Updates
```bash
# Update system
sudo apt update && sudo apt upgrade -y

# Update Docker images
cd /opt/gitea
docker-compose pull
docker-compose up -d
```

---

## 📊 Monitoring

### Built-in Monitoring (GUI)
1. Login as admin
2. Site Administration → Dashboard
3. View:
   - System statistics
   - User activity
   - Repository count
   - System health

### Prometheus Metrics
Gitea exposes metrics at: `http://localhost:3000/metrics`

**Setup Prometheus + Grafana:**
See full documentation in `../docs/SELF_HOSTED_GIT_SETUP.md`

---

## 🚨 Troubleshooting

### Can't access web interface
```bash
# Check containers
docker ps

# Check logs
docker logs gitea

# Check Nginx
sudo nginx -t
sudo systemctl status nginx

# Check firewall
sudo ufw status
```

### Git push fails
```bash
# Test SSH
ssh -T git@git.athryan.com -p 2222 -v

# Check port
sudo netstat -tlnp | grep 2222

# Check logs
docker logs gitea
```

### Database connection errors
```bash
# Check database
docker logs gitea-db

# Restart database
docker restart gitea-db

# Check connection
docker exec gitea-db psql -U gitea -c "SELECT 1;"
```

### Out of disk space
```bash
# Check usage
df -h
du -sh /opt/gitea/data

# Clean Docker
docker system prune -a

# Clean old backups manually
rm /opt/gitea-backup/backups/gitea-backup-OLD_DATE.zip
```

---

## 📞 Support Resources

- **Quick Start Guide:** `../QUICKSTART.md`
- **Full Documentation:** `../docs/SELF_HOSTED_GIT_SETUP.md`
- **Gitea Docs:** https://docs.gitea.com
- **Community:** https://discourse.gitea.io

---

## 📝 File Checklist

After downloading, verify you have all files:

- [ ] `install-gitea.sh` - Automated installer
- [ ] `docker-compose.yml` - Docker configuration
- [ ] `nginx-gitea.conf` - Nginx configuration
- [ ] `gitea-backup.sh` - Backup script
- [ ] `gitea-restore.sh` - Restore script
- [ ] `README.md` - This file

---

## 🎯 Recommended Workflow

**For new installation:**
1. Use `install-gitea.sh` for automated setup
2. Complete GUI setup
3. Configure automated backups
4. Create organization and users
5. Test with a sample repository

**For ongoing maintenance:**
1. Review backup logs weekly
2. Update Gitea monthly
3. Monitor disk space
4. Review user activity
5. Test restore procedure quarterly

---

**Questions?** See the full documentation in `../docs/SELF_HOSTED_GIT_SETUP.md`
