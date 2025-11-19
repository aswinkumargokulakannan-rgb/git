# Quick Start Guide - Self-Hosted Git Server
## Athryan Organization (git.athryan.com)

This guide will get your self-hosted Git server up and running in **30 minutes**.

---

## 📋 Prerequisites Checklist

- [ ] Dell rack server with Proxmox installed
- [ ] VM created with Ubuntu 22.04 LTS (4 CPU, 4GB RAM, 120GB disk)
- [ ] Static IP address assigned to VM
- [ ] Domain `git.athryan.com` pointing to VM IP
- [ ] SSH access to the VM

---

## 🚀 Installation Steps

### Step 1: Prepare the VM (5 minutes)

1. **Create VM in Proxmox GUI:**
   - Navigate to Datacenter → Your Node → Create VM
   - Name: `git-server`
   - ISO: Ubuntu 22.04 LTS
   - CPU: 4 cores
   - RAM: 4096 MB
   - Disk: 120 GB
   - Network: Bridged with static IP

2. **Install Ubuntu and SSH in:**
   ```bash
   ssh user@YOUR_VM_IP
   ```

3. **Update system:**
   ```bash
   sudo apt update && sudo apt upgrade -y
   ```

### Step 2: Install Docker (5 minutes)

```bash
# Install Docker
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh

# Install Docker Compose
sudo apt install docker-compose -y

# Add user to docker group
sudo usermod -aG docker $USER
newgrp docker

# Verify
docker --version
docker-compose --version
```

### Step 3: Deploy Gitea (10 minutes)

1. **Create installation directory:**
   ```bash
   sudo mkdir -p /opt/gitea
   cd /opt/gitea
   sudo chown -R $USER:$USER /opt/gitea
   ```

2. **Download configuration files:**

   If you have the deployment files, copy them:
   ```bash
   # Copy docker-compose.yml to /opt/gitea/
   ```

   Or create manually:
   ```bash
   nano docker-compose.yml
   ```
   (Use the docker-compose.yml from deployment folder)

3. **IMPORTANT: Change passwords in docker-compose.yml:**
   ```bash
   nano docker-compose.yml
   ```
   Replace `CHANGE_THIS_PASSWORD_STRONG_PASSWORD_HERE` with a strong password (same password in both places)

4. **Start Gitea:**
   ```bash
   docker-compose up -d
   ```

5. **Verify it's running:**
   ```bash
   docker-compose ps
   docker-compose logs -f
   ```
   Press Ctrl+C to exit logs

6. **Test access:**
   Open browser: `http://YOUR_VM_IP:3000`
   You should see Gitea installation page ✓

### Step 4: Setup Reverse Proxy with SSL (10 minutes)

1. **Install Nginx:**
   ```bash
   sudo apt install nginx certbot python3-certbot-nginx -y
   ```

2. **Create Nginx configuration:**
   ```bash
   sudo nano /etc/nginx/sites-available/gitea
   ```

   Paste the configuration from `deployment/nginx-gitea.conf`

3. **Enable site:**
   ```bash
   sudo ln -s /etc/nginx/sites-available/gitea /etc/nginx/sites-enabled/
   sudo nginx -t
   sudo systemctl reload nginx
   ```

4. **Setup SSL Certificate:**

   **Option A - Let's Encrypt (for public domain):**
   ```bash
   sudo certbot --nginx -d git.athryan.com
   ```

   **Option B - Self-signed (for internal use):**
   ```bash
   sudo mkdir -p /etc/ssl/private
   sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
     -keyout /etc/ssl/private/gitea-selfsigned.key \
     -out /etc/ssl/certs/gitea-selfsigned.crt \
     -subj "/C=US/ST=State/L=City/O=Athryan/CN=git.athryan.com"

   # Update nginx config to use self-signed cert (already configured in template)
   sudo systemctl reload nginx
   ```

5. **Configure firewall:**
   ```bash
   sudo ufw allow 22/tcp   # SSH
   sudo ufw allow 80/tcp   # HTTP
   sudo ufw allow 443/tcp  # HTTPS
   sudo ufw allow 2222/tcp # Git SSH
   sudo ufw enable
   ```

6. **Test access:**
   Open browser: `https://git.athryan.com`
   You should see Gitea installation page ✓

### Step 5: Complete Gitea Initial Setup via GUI (5 minutes)

1. **Open browser:** `https://git.athryan.com`

2. **Fill in Initial Configuration Form:**

   **Database Settings:**
   - Database Type: `PostgreSQL`
   - Host: `db:5432`
   - Username: `gitea`
   - Password: (the password you set in docker-compose.yml)
   - Database Name: `gitea`

   **General Settings:**
   - Site Title: `Athryan Git`
   - Server Domain: `git.athryan.com`
   - SSH Server Domain: `git.athryan.com`
   - SSH Port: `2222`
   - HTTP Port: `3000`
   - Base URL: `https://git.athryan.com/`
   - Log Path: `/data/gitea/log`

   **Optional Settings (expand section):**
   - ✗ Disable Self-Registration (IMPORTANT!)
   - ✓ Require Sign-In to View Pages
   - ✓ Enable Local Mode
   - ✗ Disable Gravatar

   **Administrator Account:**
   - Username: `admin`
   - Password: (strong password)
   - Email: `admin@athryan.com`

3. **Click "Install Gitea"**

4. **Login with admin credentials**

🎉 **Your Git server is now running!**

---

## 👥 Creating Users and Organization (GUI)

### Create Organization

1. Click **+** (top right) → **New Organization**
2. Organization Name: `athryan`
3. Visibility: **Private**
4. Click **Create Organization**

### Create Users

1. Click **avatar (top right)** → **Site Administration**
2. **User Accounts** tab → **Create User Account**
3. Fill in username, email, password
4. Click **Create User Account**
5. Repeat for each developer

### Create Teams

1. Go to **athryan** organization page
2. **Teams** tab → **New Team**
3. Create teams:
   - **Developers** (Write permission)
   - **DevOps** (Admin permission)
   - **Frontend** (Write permission)
   - **Backend** (Write permission)
4. Add users to teams

### Create First Repository

1. Go to **athryan** organization
2. Click **New Repository**
3. Repository Name: `test-project`
4. Visibility: **Private**
5. Initialize with README
6. Click **Create Repository**

---

## 🔐 Developer Onboarding

Send this to each developer:

```
Welcome to Athryan Git Server!

Your account:
- URL: https://git.athryan.com
- Username: [username]
- Temporary Password: [password]

First-time setup:
1. Login and change your password (Settings → Account)
2. Add your SSH key:
   - Generate: ssh-keygen -t ed25519 -C "your.email@athryan.com"
   - Copy: cat ~/.ssh/id_ed25519.pub
   - Add in Gitea: Settings → SSH/GPG Keys → Add Key

3. Configure Git:
   git config --global user.name "Your Name"
   git config --global user.email "your.email@athryan.com"

4. Clone a repository:
   git clone git@git.athryan.com:athryan/test-project.git

For support: admin@athryan.com
```

---

## 💾 Setup Automated Backups

1. **Create backup directory:**
   ```bash
   sudo mkdir -p /opt/gitea-backup/backups
   ```

2. **Copy backup script:**
   ```bash
   sudo cp deployment/gitea-backup.sh /opt/gitea-backup/
   sudo chmod +x /opt/gitea-backup/gitea-backup.sh
   ```

3. **Test backup:**
   ```bash
   sudo /opt/gitea-backup/gitea-backup.sh
   ```

4. **Schedule daily backups:**
   ```bash
   sudo crontab -e
   ```
   Add this line:
   ```
   0 2 * * * /opt/gitea-backup/gitea-backup.sh >> /var/log/gitea-backup.log 2>&1
   ```

---

## 📊 Monitoring via GUI

Access monitoring dashboard:

1. **Login as admin**
2. **Avatar → Site Administration**
3. **Dashboard** - Overview of system status
4. **Monitoring** - Process monitor and cron tasks
5. **User Accounts** - User activity and management

---

## 🔧 Common Operations

### View Logs
```bash
# Gitea logs
docker-compose -f /opt/gitea/docker-compose.yml logs -f server

# Database logs
docker-compose -f /opt/gitea/docker-compose.yml logs -f db

# Nginx logs
sudo tail -f /var/log/nginx/gitea_access.log
sudo tail -f /var/log/nginx/gitea_error.log
```

### Restart Services
```bash
# Restart Gitea
docker-compose -f /opt/gitea/docker-compose.yml restart

# Restart Nginx
sudo systemctl restart nginx
```

### Update Gitea
```bash
cd /opt/gitea
docker-compose pull
docker-compose up -d
```

### Check Status
```bash
# Docker containers
docker-compose -f /opt/gitea/docker-compose.yml ps

# System resources
docker stats gitea gitea-db

# Disk usage
df -h
du -sh /opt/gitea/data
```

---

## 🚨 Troubleshooting

### Can't access Gitea web interface
```bash
# Check if containers are running
docker ps

# Check Gitea logs
docker logs gitea

# Check Nginx
sudo nginx -t
sudo systemctl status nginx
```

### Git push/pull fails
```bash
# Test SSH connection
ssh -T git@git.athryan.com -p 2222 -v

# Check firewall
sudo ufw status

# Check Git SSH port
sudo netstat -tlnp | grep 2222
```

### Database connection errors
```bash
# Check database container
docker logs gitea-db

# Restart database
docker-compose -f /opt/gitea/docker-compose.yml restart db
```

### Out of disk space
```bash
# Check disk usage
df -h

# Clean Docker
docker system prune -a

# Check Gitea data
du -sh /opt/gitea/data/*
```

---

## 📚 Next Steps

- [ ] Configure email notifications (SMTP)
- [ ] Setup CI/CD with Gitea Actions
- [ ] Configure OAuth2 for SSO
- [ ] Setup monitoring with Prometheus + Grafana
- [ ] Configure webhooks for integrations
- [ ] Setup branch protection rules
- [ ] Configure Git LFS for large files

---

## 📞 Support

- **Documentation:** See `docs/SELF_HOSTED_GIT_SETUP.md` for detailed guide
- **Gitea Docs:** https://docs.gitea.com
- **Backup/Restore:** Use scripts in `deployment/` folder

---

## ✅ Success Checklist

- [ ] Gitea accessible at https://git.athryan.com
- [ ] Administrator account created and working
- [ ] SSL certificate installed and working
- [ ] Organization 'athryan' created
- [ ] At least one team created
- [ ] At least one user created
- [ ] First repository created and accessible
- [ ] Developer can clone repository
- [ ] Developer can push code
- [ ] Automated backups configured
- [ ] Monitoring dashboard accessible

---

**Congratulations! Your self-hosted Git server is ready!** 🎉

For detailed documentation, see: `docs/SELF_HOSTED_GIT_SETUP.md`
