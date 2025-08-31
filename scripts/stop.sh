#!/bin/bash

# RADIUS Docker Setup Stop Script
# This script safely stops all RADIUS services and creates backups

set -e

echo "================================="
echo "RADIUS Docker Setup - Stop Script"
echo "================================="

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

# Parse command line arguments
BACKUP=true
REMOVE_VOLUMES=false

while [[ $# -gt 0 ]]; do
    case $1 in
        --no-backup)
            BACKUP=false
            shift
            ;;
        --remove-volumes)
            REMOVE_VOLUMES=true
            shift
            ;;
        -h|--help)
            echo "Usage: $0 [OPTIONS]"
            echo "Options:"
            echo "  --no-backup        Skip database backup"
            echo "  --remove-volumes   Remove all data volumes (WARNING: Data loss!)"
            echo "  -h, --help         Show this help message"
            exit 0
            ;;
        *)
            echo "Unknown option $1"
            exit 1
            ;;
    esac
done

# Check if docker-compose is available
if ! command -v docker-compose &> /dev/null; then
    print_error "docker-compose is not found"
    exit 1
fi

# Check if services are running
if ! docker-compose ps | grep -q "Up"; then
    print_warning "No services appear to be running"
    exit 0
fi

# Create backup if requested
if [ "$BACKUP" = true ]; then
    print_header "Creating database backup..."
    
    # Create backup directory
    BACKUP_DIR="backups/$(date +%Y%m%d_%H%M%S)"
    mkdir -p "$BACKUP_DIR"
    
    # Backup MySQL database
    if docker-compose ps mysql | grep -q "Up"; then
        print_status "Backing up MySQL database..."
        docker-compose exec -T mysql mysqldump \
            --user=radius \
            --password=radiuspass123 \
            --single-transaction \
            --routines \
            --triggers \
            radius > "$BACKUP_DIR/radius_database.sql"
        
        # Backup MySQL system tables (users, etc.)
        docker-compose exec -T mysql mysqldump \
            --user=root \
            --password=secure_root_password_123 \
            --single-transaction \
            mysql > "$BACKUP_DIR/mysql_system.sql"
        
        print_status "Database backup saved to $BACKUP_DIR/"
    else
        print_warning "MySQL container is not running, skipping database backup"
    fi
    
    # Backup FreeRADIUS configuration
    if [ -d "freeradius/raddb" ]; then
        print_status "Backing up FreeRADIUS configuration..."
        tar -czf "$BACKUP_DIR/freeradius_config.tar.gz" freeradius/
        print_status "FreeRADIUS config backup saved"
    fi
    
    # Backup MikroTik configuration
    if [ -d "mikrotik" ]; then
        print_status "Backing up MikroTik configuration..."
        cp -r mikrotik/ "$BACKUP_DIR/"
        print_status "MikroTik config backup saved"
    fi
    
    # Create backup info file
    cat > "$BACKUP_DIR/backup_info.txt" << EOF
RADIUS Docker Setup Backup
Created: $(date)
Hostname: $(hostname)
Docker Compose Version: $(docker-compose --version)

Services backed up:
- MySQL database (radius)
- FreeRADIUS configuration
- MikroTik configuration

To restore:
1. Start the Docker setup
2. Restore database: docker-compose exec -T mysql mysql -uradius -pradiuspass123 radius < radius_database.sql
3. Extract configs: tar -xzf freeradius_config.tar.gz
4. Restart services: docker-compose restart
EOF
    
    print_status "Backup completed: $BACKUP_DIR"
fi

# Stop services gracefully
print_header "Stopping services..."

# Stop services in order
print_status "Stopping application services..."
docker-compose stop grafana prometheus phpmyadmin radius_client

print_status "Stopping RADIUS server..."
docker-compose stop freeradius

print_status "Stopping cache services..."
docker-compose stop redis

print_status "Stopping database..."
docker-compose stop mysql

print_status "All services stopped"

# Remove containers
print_header "Removing containers..."
docker-compose down

# Remove volumes if requested
if [ "$REMOVE_VOLUMES" = true ]; then
    print_warning "Removing all data volumes..."
    read -p "Are you sure? This will delete all data! (yes/no): " -r
    if [[ $REPLY =~ ^[Yy][Ee][Ss]$ ]]; then
        docker-compose down -v
        print_status "Volumes removed"
    else
        print_status "Volume removal cancelled"
    fi
fi

# Clean up unused Docker resources
print_header "Cleaning up unused Docker resources..."
docker system prune -f

# Display final status
print_header "Shutdown completed successfully!"
echo ""
echo "================================="
echo "Status Summary:"
echo "================================="
echo "✓ All services stopped"
echo "✓ Containers removed"

if [ "$BACKUP" = true ]; then
    echo "✓ Backup created: $BACKUP_DIR"
fi

if [ "$REMOVE_VOLUMES" = true ]; then
    echo "✓ Data volumes removed"
else
    echo "• Data volumes preserved"
fi

echo ""
echo "To start services again:"
echo "  ./scripts/start.sh"
echo ""
echo "To restore from backup:"
echo "  1. Start services: ./scripts/start.sh"
echo "  2. Restore database from backup directory"
echo ""
print_status "Shutdown complete!"
