#!/bin/bash

# Comprehensive RADIUS Testing Script
# Tests various aspects of the RADIUS setup

set -e

echo "======================================="
echo "RADIUS Infrastructure Testing Script"
echo "======================================="

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Counters
TESTS_TOTAL=0
TESTS_PASSED=0
TESTS_FAILED=0

# Function to print colored output
print_test() {
    echo -e "${BLUE}[TEST]${NC} $1"
    TESTS_TOTAL=$((TESTS_TOTAL + 1))
}

print_pass() {
    echo -e "${GREEN}[PASS]${NC} $1"
    TESTS_PASSED=$((TESTS_PASSED + 1))
}

print_fail() {
    echo -e "${RED}[FAIL]${NC} $1"
    TESTS_FAILED=$((TESTS_FAILED + 1))
}

print_info() {
    echo -e "${YELLOW}[INFO]${NC} $1"
}

# Function to run test
run_test() {
    local test_name="$1"
    local test_command="$2"
    
    print_test "$test_name"
    
    if eval "$test_command" >/dev/null 2>&1; then
        print_pass "$test_name"
        return 0
    else
        print_fail "$test_name"
        return 1
    fi
}

# Function to test RADIUS authentication
test_radius_auth() {
    local username="$1"
    local password="$2"
    local expected_result="$3"
    
    print_test "RADIUS auth: $username"
    
    # Use docker exec to run radtest from radius_client container
    result=$(docker-compose exec -T radius_client radtest "$username" "$password" freeradius 1812 testing123 2>&1 || true)
    
    if [[ "$expected_result" == "accept" && "$result" == *"Access-Accept"* ]]; then
        print_pass "Authentication accepted for $username"
        return 0
    elif [[ "$expected_result" == "reject" && "$result" == *"Access-Reject"* ]]; then
        print_pass "Authentication correctly rejected for $username"
        return 0
    else
        print_fail "Authentication test failed for $username"
        echo "Result: $result"
        return 1
    fi
}

# Function to test database connectivity
test_database() {
    print_test "Database connectivity"
    
    if docker-compose exec -T mysql mysql -uradius -pradiuspass123 -e "SELECT 1" radius >/dev/null 2>&1; then
        print_pass "Database connection successful"
    else
        print_fail "Database connection failed"
        return 1
    fi
    
    # Test database schema
    print_test "Database schema validation"
    
    tables=$(docker-compose exec -T mysql mysql -uradius -pradiuspass123 -e "SHOW TABLES" radius 2>/dev/null | grep -v Tables || true)
    
    required_tables=("radcheck" "radreply" "radacct" "nas" "service_packages" "users")
    missing_tables=()
    
    for table in "${required_tables[@]}"; do
        if [[ "$tables" != *"$table"* ]]; then
            missing_tables+=("$table")
        fi
    done
    
    if [ ${#missing_tables[@]} -eq 0 ]; then
        print_pass "All required tables exist"
    else
        print_fail "Missing tables: ${missing_tables[*]}"
        return 1
    fi
}

# Function to test service status
test_services() {
    services=("mysql" "freeradius" "redis" "prometheus" "grafana")
    
    for service in "${services[@]}"; do
        print_test "Service status: $service"
        
        if docker-compose ps "$service" | grep -q "Up"; then
            print_pass "$service is running"
        else
            print_fail "$service is not running"
        fi
    done
}

# Function to test web interfaces
test_web_interfaces() {
    interfaces=(
        "phpMyAdmin:8080"
        "Grafana:3000"
        "Prometheus:9090"
    )
    
    for interface in "${interfaces[@]}"; do
        name=$(echo "$interface" | cut -d: -f1)
        port=$(echo "$interface" | cut -d: -f2)
        
        print_test "Web interface: $name"
        
        if curl -s -o /dev/null -w "%{http_code}" "http://localhost:$port" | grep -q "200\|302\|401"; then
            print_pass "$name is accessible on port $port"
        else
            print_fail "$name is not accessible on port $port"
        fi
    done
}

# Function to test RADIUS ports
test_radius_ports() {
    ports=("1812" "1813" "3799")
    port_names=("Authentication" "Accounting" "CoA")
    
    for i in "${!ports[@]}"; do
        port="${ports[$i]}"
        name="${port_names[$i]}"
        
        print_test "RADIUS port: $port ($name)"
        
        if netstat -ln 2>/dev/null | grep -q ":$port "; then
            print_pass "Port $port is listening"
        elif ss -ln 2>/dev/null | grep -q ":$port "; then
            print_pass "Port $port is listening"
        else
            print_fail "Port $port is not listening"
        fi
    done
}

# Function to test sample data
test_sample_data() {
    print_test "Sample users in database"
    
    user_count=$(docker-compose exec -T mysql mysql -uradius -pradiuspass123 -sN -e "SELECT COUNT(*) FROM radcheck WHERE username IN ('testuser', 'admin')" radius 2>/dev/null || echo "0")
    
    if [[ "$user_count" -ge 2 ]]; then
        print_pass "Sample users found in database"
    else
        print_fail "Sample users not found in database"
    fi
    
    print_test "Service packages in database"
    
    package_count=$(docker-compose exec -T mysql mysql -uradius -pradiuspass123 -sN -e "SELECT COUNT(*) FROM service_packages" radius 2>/dev/null || echo "0")
    
    if [[ "$package_count" -gt 0 ]]; then
        print_pass "Service packages found in database"
    else
        print_fail "No service packages found in database"
    fi
}

# Function to test MikroTik dictionary
test_mikrotik_dictionary() {
    print_test "MikroTik dictionary"
    
    if docker-compose exec -T freeradius grep -q "Mikrotik-Rate-Limit" /etc/freeradius/3.0/dictionary.mikrotik 2>/dev/null; then
        print_pass "MikroTik dictionary loaded"
    else
        print_fail "MikroTik dictionary not loaded"
    fi
}

# Main test execution
echo "Starting comprehensive RADIUS tests..."
echo ""

# Check if docker-compose is running
if ! docker-compose ps >/dev/null 2>&1; then
    echo "Error: Docker Compose services are not running"
    echo "Please run: ./scripts/start.sh"
    exit 1
fi

# Wait for services to be ready
print_info "Waiting for services to be ready..."
sleep 5

# Install radtest in client container if needed
print_info "Installing RADIUS client tools..."
docker-compose exec -T radius_client sh -c "apk add --no-cache freeradius-client 2>/dev/null || true"

echo ""
echo "=== Service Status Tests ==="
test_services

echo ""
echo "=== Database Tests ==="
test_database

echo ""
echo "=== RADIUS Port Tests ==="
test_radius_ports

echo ""
echo "=== RADIUS Authentication Tests ==="
test_radius_auth "testuser" "testpass" "accept"
test_radius_auth "admin" "adminpass" "accept"
test_radius_auth "baduser" "badpass" "reject"
test_radius_auth "testuser" "wrongpass" "reject"

echo ""
echo "=== Web Interface Tests ==="
test_web_interfaces

echo ""
echo "=== Sample Data Tests ==="
test_sample_data

echo ""
echo "=== MikroTik Integration Tests ==="
test_mikrotik_dictionary

echo ""
echo "======================================="
echo "Test Results Summary"
echo "======================================="
echo "Total Tests: $TESTS_TOTAL"
echo "Passed: $TESTS_PASSED"
echo "Failed: $TESTS_FAILED"

if [ $TESTS_FAILED -eq 0 ]; then
    print_pass "All tests passed! ✅"
    echo ""
    echo "Your RADIUS infrastructure is ready for production use!"
    echo ""
    echo "Next steps:"
    echo "1. Configure your MikroTik devices with mikrotik/radius-config.rsc"
    echo "2. Update RADIUS server IP in MikroTik config"
    echo "3. Add your production users via phpMyAdmin"
    echo "4. Monitor using Grafana dashboards"
    exit 0
else
    print_fail "Some tests failed! ❌"
    echo ""
    echo "Please check the failed tests above and fix any issues."
    echo "Common solutions:"
    echo "- Wait longer for services to start"
    echo "- Check Docker container logs: docker-compose logs"
    echo "- Verify network connectivity"
    echo "- Check firewall settings"
    exit 1
fi
