# Self-Hosted Git Server Setup
## Complete Solution for Athryan Organization (git.athryan.com)

A comprehensive, production-ready setup for running your own Git server with full GUI control using Gitea on Proxmox.

---

## 🎯 Overview

This repository provides everything you need to deploy and manage a self-hosted Git server with:

- ✅ **Full GUI Control** - Manage everything through web interface
- ✅ **Complete Authentication & Authorization** - User and team management
- ✅ **Organization Structure** - Multi-team collaboration
- ✅ **Automated Backups** - Daily backups with retention policy
- ✅ **Production-Ready** - SSL, reverse proxy, monitoring
- ✅ **Easy Deployment** - Automated installation script
- ✅ **Docker-Based** - Easy to maintain and update

---

## 📋 What's Included

### Documentation
- **[QUICKSTART.md](QUICKSTART.md)** - Get started in 30 minutes
- **[docs/SELF_HOSTED_GIT_SETUP.md](docs/SELF_HOSTED_GIT_SETUP.md)** - Complete detailed guide

### Deployment Files
- **[deployment/install-gitea.sh](deployment/install-gitea.sh)** - Automated installation script ⭐
- **[deployment/docker-compose.yml](deployment/docker-compose.yml)** - Ready-to-use Docker configuration
- **[deployment/nginx-gitea.conf](deployment/nginx-gitea.conf)** - Nginx reverse proxy config
- **[deployment/gitea-backup.sh](deployment/gitea-backup.sh)** - Automated backup script
- **[deployment/gitea-restore.sh](deployment/gitea-restore.sh)** - Restore from backup script

---

## 🚀 Quick Start

### Prerequisites
- Dell rack server with Proxmox
- Ubuntu 22.04 LTS VM (4 CPU, 4GB RAM, 120GB disk)
- Domain: git.athryan.com pointing to VM IP

### Installation (3 Steps)

#### 1. Clone or Download This Repository
```bash
git clone <this-repo>
cd git/deployment
```

#### 2. Run Automated Installer
```bash
chmod +x install-gitea.sh
sudo ./install-gitea.sh
```

#### 3. Complete GUI Setup
1. Open browser: `https://git.athryan.com`
2. Complete installation wizard
3. Create admin account
4. Create organization "athryan"
5. Add users and teams

**Done!** Your Git server is ready. ✅

---

## 📖 Documentation

### For Quick Setup
👉 **[QUICKSTART.md](QUICKSTART.md)** - 30-minute setup guide

### For Detailed Information
👉 **[docs/SELF_HOSTED_GIT_SETUP.md](docs/SELF_HOSTED_GIT_SETUP.md)** - Comprehensive documentation covering:
- Solution comparison (Gitea vs GitLab)
- VM requirements and Proxmox setup
- Manual installation steps
- Domain and SSL configuration
- User and organization management
- Monitoring and audit logs
- Backup and disaster recovery
- Security hardening
- Troubleshooting

### For Deployment Files
👉 **[deployment/README.md](deployment/README.md)** - Details on all deployment files

---

## ✨ Features

### 🖥️ Full GUI Management
- **Web-based Administration** - All operations via intuitive interface
- **User Management** - Create and manage developer accounts
- **Organization Structure** - Teams and repositories
- **Access Control** - Fine-grained permissions
- **Activity Monitoring** - Audit logs and user tracking
- **System Dashboard** - Health and statistics

### 🔐 Security
- **SSL/TLS Encryption** - Let's Encrypt or self-signed
- **Authentication** - Local accounts, LDAP, OAuth2 support
- **Authorization** - Team-based permissions
- **Two-Factor Authentication** - Optional 2FA
- **Signed Commits** - GPG key support
- **Firewall Configuration** - UFW setup included

### 🔄 Git Features
- **Unlimited Repositories** - Public and private
- **Git LFS Support** - Large file storage
- **Branch Protection** - Protected branches
- **Webhooks** - Integration with external services
- **CI/CD** - Gitea Actions (GitHub Actions compatible)
- **Issue Tracking** - Built-in issue management
- **Pull Requests** - Code review workflow
- **Wiki** - Documentation per repository

### 💾 Backup & Recovery
- **Automated Backups** - Daily scheduled backups
- **Complete Backup** - Repositories, database, configuration
- **Retention Policy** - Configurable retention period
- **Remote Backup** - Optional offsite backup
- **Easy Restore** - One-command restore process
- **Backup Verification** - Integrity checks

### 📊 Monitoring
- **System Dashboard** - User and repository statistics
- **Activity Logs** - All user actions tracked
- **Prometheus Metrics** - For advanced monitoring
- **Health Checks** - Container health monitoring
- **Log Aggregation** - Centralized logging

---

## 🏗️ Architecture

```
┌─────────────────────────────────────────────┐
│           Proxmox Host Server               │
│  ┌─────────────────────────────────────┐   │
│  │     Ubuntu 22.04 VM (git-server)    │   │
│  │                                      │   │
│  │  ┌────────────────────────────────┐ │   │
│  │  │         Nginx (Reverse Proxy)  │ │   │
│  │  │       SSL/TLS Termination      │ │   │
│  │  │      https://git.athryan.com   │ │   │
│  │  └──────────────┬─────────────────┘ │   │
│  │                 │                    │   │
│  │  ┌──────────────▼─────────────────┐ │   │
│  │  │   Gitea Container (Docker)     │ │   │
│  │  │   - Web GUI (Port 3000)        │ │   │
│  │  │   - Git SSH (Port 2222)        │ │   │
│  │  │   - Git HTTP/HTTPS             │ │   │
│  │  └──────────────┬─────────────────┘ │   │
│  │                 │                    │   │
│  │  ┌──────────────▼─────────────────┐ │   │
│  │  │  PostgreSQL Database (Docker)  │ │   │
│  │  │   - User data                  │ │   │
│  │  │   - Repository metadata        │ │   │
│  │  └────────────────────────────────┘ │   │
│  │                                      │   │
│  │  Storage Volumes:                   │   │
│  │  - /opt/gitea/data (repositories)   │   │
│  │  - /opt/gitea/postgres (database)   │   │
│  │  - /opt/gitea-backup (backups)      │   │
│  └─────────────────────────────────────┘   │
└─────────────────────────────────────────────┘
```

---

## 📦 System Requirements

### Minimum Requirements
- **CPU:** 2 cores
- **RAM:** 2 GB
- **Disk:** 20 GB (+ repository storage)
- **OS:** Ubuntu 22.04 LTS or Debian 12

### Recommended (for production)
- **CPU:** 4 cores
- **RAM:** 4-8 GB
- **Disk:** 100+ GB SSD
- **Network:** Static IP, 100 Mbps+

### For 50+ Users
- **CPU:** 8 cores
- **RAM:** 16 GB
- **Disk:** 500+ GB SSD

---

## 🎛️ Management

### Start/Stop Services
```bash
# Start
docker-compose -f /opt/gitea/docker-compose.yml up -d

# Stop
docker-compose -f /opt/gitea/docker-compose.yml down

# Restart
docker-compose -f /opt/gitea/docker-compose.yml restart
```

### View Logs
```bash
# All logs
docker-compose -f /opt/gitea/docker-compose.yml logs -f

# Gitea only
docker logs -f gitea

# Nginx logs
sudo tail -f /var/log/nginx/gitea_access.log
```

### Backup
```bash
# Manual backup
sudo /opt/gitea-backup/gitea-backup.sh

# Automated daily at 2 AM (configured during installation)
```

### Restore
```bash
sudo /opt/gitea-backup/gitea-restore.sh
```

### Update
```bash
cd /opt/gitea
docker-compose pull
docker-compose up -d
```

---

## 👥 User Management (GUI)

### Creating Users
1. Login as admin → **Site Administration**
2. **User Accounts** → **Create User Account**
3. Fill in details → **Create**

### Creating Organization
1. Click **+** → **New Organization**
2. Name: `athryan`, Visibility: Private

### Creating Teams
1. Organization → **Teams** → **New Team**
2. Set permissions: Read, Write, or Admin
3. Add members to teams

### Managing Permissions
1. Repository → **Settings** → **Collaborators**
2. Add users/teams with specific permissions

---

## 🔐 Security Best Practices

- [ ] Change all default passwords
- [ ] Enable two-factor authentication for admins
- [ ] Disable self-registration
- [ ] Require sign-in to view pages
- [ ] Use strong passwords (min 12 characters)
- [ ] Enable SSL/TLS (Let's Encrypt recommended)
- [ ] Configure firewall (only allow necessary ports)
- [ ] Regular backups (daily recommended)
- [ ] Test restore procedure quarterly
- [ ] Keep system and Docker images updated
- [ ] Monitor access logs regularly
- [ ] Use SSH keys instead of passwords for Git
- [ ] Enable branch protection for important repos

---

## 🛠️ Troubleshooting

### Common Issues

**Can't access web interface:**
```bash
docker ps                    # Check if containers are running
docker logs gitea           # Check Gitea logs
sudo systemctl status nginx # Check Nginx
```

**Git push/pull fails:**
```bash
ssh -T git@git.athryan.com -p 2222 -v  # Test SSH connection
sudo ufw status                         # Check firewall
```

**Database connection errors:**
```bash
docker logs gitea-db       # Check database logs
docker restart gitea-db    # Restart database
```

**Out of disk space:**
```bash
df -h                      # Check disk usage
docker system prune -a     # Clean Docker
```

For more troubleshooting, see: [docs/SELF_HOSTED_GIT_SETUP.md](docs/SELF_HOSTED_GIT_SETUP.md)

---

## 📚 Additional Resources

### Official Documentation
- **Gitea Docs:** https://docs.gitea.com
- **Docker Docs:** https://docs.docker.com
- **Nginx Docs:** https://nginx.org/en/docs/

### Community
- **Gitea Forum:** https://discourse.gitea.io
- **Gitea GitHub:** https://github.com/go-gitea/gitea

---

## 🗺️ Roadmap

Future enhancements to consider:

- [ ] LDAP/Active Directory integration
- [ ] OAuth2 provider (SSO)
- [ ] Advanced monitoring with Grafana
- [ ] High availability setup
- [ ] Automated security scanning
- [ ] Custom themes and branding
- [ ] Email notifications configuration
- [ ] Webhook integrations
- [ ] Mirror external repositories
- [ ] Advanced CI/CD pipelines

---

## 📄 License

This setup guide and scripts are provided as-is for the Athryan organization.

---

## 🤝 Support

For issues or questions:

1. Check the documentation in `docs/`
2. Review troubleshooting section
3. Check Gitea official documentation
4. Contact your system administrator

---

## ✅ Post-Installation Checklist

- [ ] Gitea accessible at https://git.athryan.com
- [ ] SSL certificate installed and valid
- [ ] Administrator account created
- [ ] Organization 'athryan' created
- [ ] Teams created (developers, devops, etc.)
- [ ] At least one user created
- [ ] User can clone repository
- [ ] User can push to repository
- [ ] Automated backups configured and tested
- [ ] Restore procedure tested
- [ ] Firewall configured
- [ ] Monitoring dashboard accessible
- [ ] Documentation shared with team

---

## 📞 Quick Links

- **Access Gitea:** https://git.athryan.com
- **Quick Start:** [QUICKSTART.md](QUICKSTART.md)
- **Full Documentation:** [docs/SELF_HOSTED_GIT_SETUP.md](docs/SELF_HOSTED_GIT_SETUP.md)
- **Deployment Files:** [deployment/](deployment/)

---

**Made for Athryan Organization** 🚀

*Version: 1.0 | Last Updated: 2025-11-19*
