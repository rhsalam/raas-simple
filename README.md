# RADIUS as a Service (RaaS) - Docker Setup

Complete Docker-based RADIUS infrastructure with FreeRADIUS 3.0.27, MySQL, and MikroTik integration for ISP and network management.

## 🚀 Quick Start

```bash
# Clone or download this setup
git clone <repository-url>
cd radius-docker-setup

# Make scripts executable
chmod +x scripts/*.sh

# Start all services
./scripts/start.sh

# Test RADIUS authentication
docker-compose exec radius_client /scripts/test-radius.sh
```

## 📋 What's Included

### Core Services
- **FreeRADIUS 3.0.27** - AAA server with MikroTik support
- **MySQL 8.0** - Database backend with optimized schema
- **Redis** - Session caching and real-time data
- **phpMyAdmin** - Database management interface

### Monitoring & Management
- **Prometheus** - Metrics collection
- **Grafana** - Monitoring dashboards
- **Custom Scripts** - Testing and management tools

### MikroTik Integration
- **Complete RouterOS config** - PPPoE and Hotspot setup
- **RADIUS attributes** - Bandwidth control and user management
- **API integration** - Real-time synchronization

## 🏗️ Architecture

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   MikroTik      │    │   FreeRADIUS    │    │     MySQL       │
│   RouterOS      │◄──►│   3.0.27        │◄──►│   Database      │
│                 │    │                 │    │                 │
│ • PPPoE Server  │    │ • Authentication│    │ • User Data     │
│ • Hotspot       │    │ • Authorization │    │ • Accounting    │
│ • API           │    │ • Accounting    │    │ • Packages      │
└─────────────────┘    └─────────────────┘    └─────────────────┘
         │                       │                       │
         └───────────────────────┼───────────────────────┘
                                 ▼
                    ┌─────────────────────────┐
                    │    Management Portal    │
                    │                         │
                    │ • Web Dashboard         │
                    │ • User Management       │
                    │ • Billing System        │
                    │ • Analytics & Reports   │
                    └─────────────────────────┘
```

## 📁 Project Structure

```
radius-docker-setup/
├── docker-compose.yml          # Main Docker configuration
├── environment.env             # Environment variables
├── README.md                   # This file
│
├── mysql/
│   ├── init/
│   │   └── 01-radius-schema.sql   # Database schema
│   └── conf.d/
│       └── mysql.cnf              # MySQL configuration
│
├── freeradius/
│   └── raddb/
│       ├── radiusd.conf           # Main RADIUS config
│       ├── clients.conf           # NAS clients
│       ├── dictionary.mikrotik    # MikroTik attributes
│       └── mods-enabled/
│           └── sql                # SQL module config
│
├── mikrotik/
│   └── radius-config.rsc          # RouterOS configuration
│
├── monitoring/
│   ├── prometheus.yml             # Prometheus config
│   └── grafana/                   # Grafana dashboards
│
└── scripts/
    ├── start.sh                   # Startup script
    ├── stop.sh                    # Shutdown script
    └── test-radius.sh             # Testing script
```

## 🔧 Installation & Setup

### Prerequisites

- Docker Engine 20.10+
- Docker Compose 2.0+
- Minimum 2GB RAM
- 10GB disk space

### Step 1: Environment Configuration

```bash
# Copy and edit environment file
cp environment.env .env
nano .env

# Update these key variables:
MYSQL_ROOT_PASSWORD=your_secure_password
MYSQL_RADIUS_PASSWORD=your_radius_password
RADIUS_SECRET=your_radius_secret
```

### Step 2: Start Services

```bash
# Start all services
./scripts/start.sh

# Monitor startup logs
docker-compose logs -f
```

### Step 3: Verify Installation

```bash
# Check service status
docker-compose ps

# Test RADIUS authentication
docker-compose exec radius_client radtest testuser testpass freeradius 1812 testing123
```

## 🔑 Default Credentials

### Test Users
| Username | Password | Package | Rate Limit |
|----------|----------|---------|------------|
| testuser | testpass | Basic   | 1M/512k    |
| admin    | adminpass| Premium | 10M/5M     |

### Services
| Service | URL | Username | Password |
|---------|-----|----------|----------|
| phpMyAdmin | http://localhost:8080 | radius | radiuspass123 |
| Grafana | http://localhost:3000 | admin | admin123 |
| Prometheus | http://localhost:9090 | - | - |

## 🛠️ MikroTik Configuration

### Step 1: Configure RouterOS

```bash
# Import configuration to your MikroTik device
/import file=radius-config.rsc

# Or copy-paste sections from mikrotik/radius-config.rsc
```

### Step 2: Update RADIUS Server IP

```bash
# Update RADIUS server address
/radius set [find service=ppp] address=YOUR_RADIUS_SERVER_IP
/radius set [find service=hotspot] address=YOUR_RADIUS_SERVER_IP
```

### Step 3: Test Connection

```bash
# Test RADIUS from MikroTik
/radius incoming accept testuser testpass

# Check active sessions
/ppp active print
/ip hotspot active print
```

## 🏃‍♂️ Usage Examples

### Add New User via Database

```sql
-- Connect to MySQL (phpMyAdmin or CLI)
-- Add user credentials
INSERT INTO radcheck (username, attribute, op, value) VALUES
('newuser', 'Cleartext-Password', ':=', 'newpass');

-- Add bandwidth limit
INSERT INTO radreply (username, attribute, op, value, priority) VALUES
('newuser', 'Mikrotik-Rate-Limit', ':=', '5120k/2048k', 1);
```

### Monitor Active Sessions

```sql
-- Check active sessions
SELECT username, nasipaddress, acctstarttime, 
       TIMEDIFF(NOW(), acctstarttime) as duration
FROM radacct 
WHERE acctstoptime IS NULL;
```

### View Usage Statistics

```sql
-- User data usage (last 30 days)
SELECT username, 
       SUM(acctinputoctets + acctoutputoctets) / 1024 / 1024 / 1024 as total_gb,
       COUNT(*) as sessions
FROM radacct 
WHERE acctstarttime >= DATE_SUB(NOW(), INTERVAL 30 DAY)
GROUP BY username
ORDER BY total_gb DESC;
```

## 📊 Monitoring

### Grafana Dashboards

Access Grafana at `http://localhost:3000` with admin/admin123:

1. **RADIUS Overview** - Authentication success/failure rates
2. **User Activity** - Active sessions and usage patterns  
3. **System Health** - Database performance and service status
4. **MikroTik Integration** - Device connectivity and sync status

### Prometheus Metrics

Key metrics collected:
- RADIUS authentication requests/responses
- Database query performance
- Active session counts
- Bandwidth utilization
- System resource usage

### Log Files

```bash
# View RADIUS logs
docker-compose logs -f freeradius

# View database logs
docker-compose logs -f mysql

# View all logs
docker-compose logs -f
```

## 🔒 Security Considerations

### Network Security
- Change default RADIUS secrets
- Use firewall rules to restrict access
- Enable SSL/TLS for web interfaces
- Use VPN for remote management

### Database Security
```sql
-- Create restricted user for applications
CREATE USER 'radius_app'@'%' IDENTIFIED BY 'secure_password';
GRANT SELECT, INSERT, UPDATE ON radius.* TO 'radius_app'@'%';
FLUSH PRIVILEGES;
```

### MikroTik Security
- Change default passwords
- Disable unnecessary services
- Use certificate-based authentication
- Enable logging and monitoring

## 🚀 Production Deployment

### Resource Requirements

| Component | CPU | RAM | Storage |
|-----------|-----|-----|---------|
| FreeRADIUS | 0.5 cores | 512MB | 1GB |
| MySQL | 1 core | 1GB | 10GB+ |
| Redis | 0.25 cores | 256MB | 1GB |
| Monitoring | 0.5 cores | 512MB | 5GB |

### High Availability Setup

```yaml
# docker-compose.prod.yml
version: '3.8'
services:
  mysql-master:
    # Master database configuration
  mysql-slave:
    # Slave database configuration
  radius-1:
    # Primary RADIUS server
  radius-2:
    # Secondary RADIUS server
  haproxy:
    # Load balancer
```

### Backup Strategy

```bash
# Automated backups
./scripts/stop.sh --backup-only

# Schedule daily backups
echo "0 2 * * * /path/to/scripts/backup.sh" | crontab -
```

## 🛠️ Troubleshooting

### Common Issues

**RADIUS not responding:**
```bash
# Check service status
docker-compose ps freeradius

# Check logs
docker-compose logs freeradius

# Test configuration
docker-compose exec freeradius radiusd -X
```

**Database connection failed:**
```bash
# Test MySQL connectivity
docker-compose exec mysql mysql -uradius -p

# Check network connectivity
docker-compose exec freeradius ping mysql
```

**MikroTik can't connect:**
```bash
# Verify RADIUS client configuration
docker-compose exec freeradius grep -r "192.168" /etc/freeradius/3.0/

# Check firewall rules
sudo ufw status
```

### Debug Mode

```bash
# Start FreeRADIUS in debug mode
docker-compose exec freeradius radiusd -X

# Enable SQL debugging
# Edit freeradius/raddb/mods-enabled/sql
# Add: debug = yes
```

## 📚 API Documentation

### REST API Endpoints

```bash
# User management
POST   /api/users              # Create user
GET    /api/users/{id}         # Get user details  
PUT    /api/users/{id}         # Update user
DELETE /api/users/{id}         # Delete user

# Session management
GET    /api/sessions/active    # Active sessions
POST   /api/sessions/disconnect # Disconnect user

# Analytics
GET    /api/reports/usage      # Usage reports
GET    /api/reports/revenue    # Revenue reports
```

### Example API Calls

```bash
# Create new user
curl -X POST http://localhost:5000/api/users \
  -H "Content-Type: application/json" \
  -d '{
    "username": "newuser",
    "password": "newpass",
    "package_id": 1,
    "service_type": "pppoe"
  }'
```

## 🤝 Contributing

1. Fork the repository
2. Create feature branch (`git checkout -b feature/amazing-feature`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing-feature`)
5. Open Pull Request

## 📜 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🆘 Support

- **Documentation**: [Wiki](wiki-url)
- **Issues**: [GitHub Issues](issues-url)
- **Discussions**: [GitHub Discussions](discussions-url)
- **Email**: support@yourcompany.com

## 🙏 Acknowledgments

- FreeRADIUS Project
- MikroTik RouterOS
- Docker Community
- All contributors and testers

---

**Made with ❤️ for the networking community**
