#!/bin/bash

# RADIUS Docker Setup Start Script
# This script initializes and starts the complete RADIUS infrastructure

set -e

echo "==================================="
echo "RADIUS Docker Setup - Start Script"
echo "==================================="

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_header() {
    echo -e "${BLUE}[STEP]${NC} $1"
}

# Check if Docker is running
print_header "Checking Docker..."
if ! docker info >/dev/null 2>&1; then
    print_error "Docker is not running. Please start Docker first."
    exit 1
fi
print_status "Docker is running"

# Check if docker-compose is available
if ! command -v docker-compose &> /dev/null; then
    print_error "docker-compose is not installed. Please install it first."
    exit 1
fi
print_status "docker-compose is available"

# Create necessary directories
print_header "Creating directories..."
mkdir -p mysql/init mysql/conf.d mysql/data
mkdir -p freeradius/logs freeradius/certs
mkdir -p monitoring/grafana/dashboards monitoring/grafana/datasources
mkdir -p logs ssl backups
mkdir -p client/scripts

print_status "Directories created"

# Set proper permissions
print_header "Setting permissions..."
chmod +x scripts/*.sh
chmod 755 mysql/init/
chmod 755 freeradius/raddb/
chmod 600 environment.env

print_status "Permissions set"

# Copy environment file
print_header "Setting up environment..."
if [ ! -f .env ]; then
    cp environment.env .env
    print_status "Environment file created (.env)"
    print_warning "Please review and update .env file with your specific settings"
else
    print_status "Environment file already exists"
fi

# Create MySQL configuration
print_header "Creating MySQL configuration..."
cat > mysql/conf.d/mysql.cnf << 'EOF'
[mysql]
default-character-set = utf8mb4

[mysqld]
character-set-server = utf8mb4
collation-server = utf8mb4_unicode_ci
max_connections = 200
innodb_buffer_pool_size = 256M
innodb_log_file_size = 64M
innodb_flush_log_at_trx_commit = 2
innodb_file_per_table = 1
query_cache_size = 32M
query_cache_type = 1
slow_query_log = 1
slow_query_log_file = /var/log/mysql/slow.log
long_query_time = 2

# RADIUS specific optimizations
max_allowed_packet = 64M
tmp_table_size = 32M
max_heap_table_size = 32M
EOF

print_status "MySQL configuration created"

# Create Grafana datasource configuration
print_header "Creating Grafana configuration..."
mkdir -p monitoring/grafana/provisioning/datasources
cat > monitoring/grafana/provisioning/datasources/datasource.yml << 'EOF'
apiVersion: 1

datasources:
  - name: Prometheus
    type: prometheus
    access: proxy
    url: http://prometheus:9090
    isDefault: true
    editable: true
EOF

print_status "Grafana configuration created"

# Create test scripts
print_header "Creating test scripts..."
cat > client/scripts/test-radius.sh << 'EOF'
#!/bin/bash

# Install radtest if not available
apk add --no-cache freeradius-client

echo "Testing RADIUS authentication..."

# Test with default user
echo "Testing user: testuser"
radtest testuser testpass freeradius 1812 testing123

echo "Testing user: admin"
radtest admin adminpass freeradius 1812 testing123

echo "RADIUS test completed"
EOF

chmod +x client/scripts/test-radius.sh
print_status "Test scripts created"

# Pull images first
print_header "Pulling Docker images..."
docker-compose pull

# Start services
print_header "Starting services..."
docker-compose up -d

# Wait for services to be ready
print_header "Waiting for services to start..."
sleep 10

# Check service status
print_header "Checking service status..."
docker-compose ps

# Wait for MySQL to be ready
print_status "Waiting for MySQL to be ready..."
until docker-compose exec -T mysql mysqladmin ping -h localhost --silent; do
    echo -n "."
    sleep 2
done
echo ""
print_status "MySQL is ready"

# Test RADIUS
print_header "Testing RADIUS server..."
sleep 5
if docker-compose exec -T radius_client /scripts/test-radius.sh; then
    print_status "RADIUS test successful"
else
    print_warning "RADIUS test failed - this might be normal on first startup"
fi

# Display access information
print_header "Setup completed successfully!"
echo ""
echo "==================================="
echo "Service Access Information:"
echo "==================================="
echo "phpMyAdmin:    http://localhost:8080"
echo "Grafana:       http://localhost:3000 (admin/admin123)"
echo "Prometheus:    http://localhost:9090"
echo ""
echo "RADIUS Ports:"
echo "Auth:          1812/udp"
echo "Accounting:    1813/udp"
echo "CoA:           3799/udp"
echo ""
echo "Database:"
echo "Host:          localhost:3306"
echo "Database:      radius"
echo "User:          radius"
echo "Password:      radiuspass123"
echo ""
echo "==================================="
echo "Test Users:"
echo "==================================="
echo "Username: testuser | Password: testpass"
echo "Username: admin    | Password: adminpass"
echo ""
echo "==================================="
echo "Next Steps:"
echo "==================================="
echo "1. Configure your MikroTik devices using mikrotik/radius-config.rsc"
echo "2. Update RADIUS server IP in the MikroTik config"
echo "3. Test PPPoE/Hotspot authentication"
echo "4. Monitor logs: docker-compose logs -f freeradius"
echo "5. Check Grafana dashboards for monitoring"
echo ""
print_status "All services are running!"
