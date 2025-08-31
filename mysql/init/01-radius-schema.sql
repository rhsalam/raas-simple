-- RADIUS Database Schema for FreeRADIUS with MikroTik Support
-- Based on FreeRADIUS MySQL schema with MikroTik extensions

USE radius;

-- radcheck table - User authentication data
CREATE TABLE radcheck (
    id INT PRIMARY KEY AUTO_INCREMENT,
    username VARCHAR(64) NOT NULL DEFAULT '',
    attribute VARCHAR(64) NOT NULL DEFAULT '',
    op CHAR(2) NOT NULL DEFAULT '==',
    value VARCHAR(253) NOT NULL DEFAULT '',
    service_type ENUM('pppoe', 'hotspot', 'both') DEFAULT 'pppoe',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX username_idx (username),
    INDEX service_type_idx (service_type)
);

-- radreply table - User authorization data
CREATE TABLE radreply (
    id INT PRIMARY KEY AUTO_INCREMENT,
    username VARCHAR(64) NOT NULL DEFAULT '',
    attribute VARCHAR(64) NOT NULL DEFAULT '',
    op CHAR(2) NOT NULL DEFAULT '==',
    value VARCHAR(253) NOT NULL DEFAULT '',
    priority INT DEFAULT 1,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX username_idx (username),
    INDEX priority_idx (priority)
);

-- radgroupcheck table - Group authentication data
CREATE TABLE radgroupcheck (
    id INT PRIMARY KEY AUTO_INCREMENT,
    groupname VARCHAR(64) NOT NULL DEFAULT '',
    attribute VARCHAR(64) NOT NULL DEFAULT '',
    op CHAR(2) NOT NULL DEFAULT '==',
    value VARCHAR(253) NOT NULL DEFAULT ''
);

-- radgroupreply table - Group authorization data  
CREATE TABLE radgroupreply (
    id INT PRIMARY KEY AUTO_INCREMENT,
    groupname VARCHAR(64) NOT NULL DEFAULT '',
    attribute VARCHAR(64) NOT NULL DEFAULT '',
    op CHAR(2) NOT NULL DEFAULT '==',
    value VARCHAR(253) NOT NULL DEFAULT '',
    priority INT DEFAULT 1
);

-- radusergroup table - User to group mapping
CREATE TABLE radusergroup (
    username VARCHAR(64) NOT NULL DEFAULT '',
    groupname VARCHAR(64) NOT NULL DEFAULT '',
    priority INT DEFAULT 1,
    INDEX username_idx (username)
);

-- radacct table - Accounting data with partitioning
CREATE TABLE radacct (
    radacctid BIGINT PRIMARY KEY AUTO_INCREMENT,
    acctsessionid VARCHAR(64) NOT NULL DEFAULT '',
    acctuniqueid VARCHAR(32) NOT NULL DEFAULT '',
    username VARCHAR(64) NOT NULL DEFAULT '',
    nasipaddress VARCHAR(15) NOT NULL DEFAULT '',
    nasportid VARCHAR(15),
    nasporttype VARCHAR(32),
    acctstarttime DATETIME NULL DEFAULT NULL,
    acctupdatetime DATETIME NULL DEFAULT NULL,
    acctstoptime DATETIME NULL DEFAULT NULL,
    acctsessiontime INT NULL DEFAULT NULL,
    acctinputoctets BIGINT NULL DEFAULT NULL,
    acctoutputoctets BIGINT NULL DEFAULT NULL,
    calledstationid VARCHAR(50) NOT NULL DEFAULT '',
    callingstationid VARCHAR(50) NOT NULL DEFAULT '',
    acctterminatecause VARCHAR(32) NOT NULL DEFAULT '',
    servicetype VARCHAR(32),
    framedprotocol VARCHAR(32),
    framedipaddress VARCHAR(15) NOT NULL DEFAULT '',
    -- MikroTik specific fields
    mikrotik_rate_limit VARCHAR(64),
    mikrotik_group VARCHAR(32),
    mikrotik_recv_limit BIGINT,
    mikrotik_xmit_limit BIGINT,
    INDEX username_idx (username),
    INDEX acctsessionid_idx (acctsessionid),
    INDEX acctstarttime_idx (acctstarttime),
    INDEX nasipaddress_idx (nasipaddress),
    INDEX acctstoptime_idx (acctstoptime)
);

-- radpostauth table - Post-authentication logging
CREATE TABLE radpostauth (
    id INT PRIMARY KEY AUTO_INCREMENT,
    username VARCHAR(64) NOT NULL DEFAULT '',
    pass VARCHAR(64) NOT NULL DEFAULT '',
    reply VARCHAR(32) NOT NULL DEFAULT '',
    authdate TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX username_idx (username),
    INDEX authdate_idx (authdate)
);

-- nas table - Network Access Servers (MikroTik devices)
CREATE TABLE nas (
    id INT PRIMARY KEY AUTO_INCREMENT,
    nasname VARCHAR(128) NOT NULL,
    shortname VARCHAR(32),
    type VARCHAR(30) DEFAULT 'other',
    ports INT,
    secret VARCHAR(60) NOT NULL DEFAULT 'secret',
    server VARCHAR(64),
    community VARCHAR(50),
    description VARCHAR(200) DEFAULT 'RADIUS Client',
    INDEX nasname_idx (nasname)
);

-- Service packages table
CREATE TABLE service_packages (
    id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL,
    service_type ENUM('pppoe', 'hotspot', 'both') NOT NULL,
    download_speed INT NOT NULL COMMENT 'Kbps',
    upload_speed INT NOT NULL COMMENT 'Kbps',
    burst_download INT DEFAULT 0,
    burst_upload INT DEFAULT 0,
    burst_threshold INT DEFAULT 0,
    burst_time INT DEFAULT 0,
    data_quota BIGINT DEFAULT 0 COMMENT 'Bytes, 0=unlimited',
    time_quota INT DEFAULT 0 COMMENT 'Seconds, 0=unlimited',
    simultaneous_use INT DEFAULT 1,
    session_timeout INT DEFAULT 0,
    idle_timeout INT DEFAULT 0,
    price DECIMAL(10,2),
    validity_days INT DEFAULT 30,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Users table for web portal
CREATE TABLE users (
    id INT PRIMARY KEY AUTO_INCREMENT,
    username VARCHAR(64) NOT NULL UNIQUE,
    full_name VARCHAR(100),
    email VARCHAR(100),
    phone VARCHAR(20),
    address TEXT,
    service_type ENUM('pppoe', 'hotspot', 'both') DEFAULT 'pppoe',
    package_id INT,
    status ENUM('active', 'suspended', 'expired', 'disabled') DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    expires_at DATETIME NULL,
    FOREIGN KEY (package_id) REFERENCES service_packages(id),
    INDEX username_idx (username),
    INDEX status_idx (status)
);

-- Insert sample NAS (MikroTik devices)
INSERT INTO nas (nasname, shortname, type, secret, description) VALUES
('192.168.1.1', 'mikrotik-main', 'mikrotik', 'testing123', 'Main MikroTik Router'),
('192.168.1.2', 'mikrotik-branch', 'mikrotik', 'testing123', 'Branch Office Router');

-- Insert sample service packages
INSERT INTO service_packages (name, service_type, download_speed, upload_speed, price, validity_days) VALUES
('PPPoE Basic 1Mbps', 'pppoe', 1024, 512, 150000, 30),
('PPPoE Standard 5Mbps', 'pppoe', 5120, 2048, 300000, 30),
('PPPoE Premium 10Mbps', 'pppoe', 10240, 5120, 500000, 30),
('Hotspot Basic 2Mbps', 'hotspot', 2048, 1024, 100000, 30),
('Hotspot Premium 5Mbps', 'hotspot', 5120, 2048, 200000, 30),
('Combo Package 8Mbps', 'both', 8192, 4096, 400000, 30);

-- Insert sample users
INSERT INTO users (username, full_name, email, phone, package_id, status) VALUES
('testuser', 'Test User', 'test@example.com', '081234567890', 1, 'active'),
('admin', 'Administrator', 'admin@example.com', '081234567891', 3, 'active');

-- Insert RADIUS check data for test users
INSERT INTO radcheck (username, attribute, op, value) VALUES
('testuser', 'Cleartext-Password', ':=', 'testpass'),
('admin', 'Cleartext-Password', ':=', 'adminpass');

-- Insert RADIUS reply data with MikroTik attributes
INSERT INTO radreply (username, attribute, op, value, priority) VALUES
('testuser', 'Mikrotik-Rate-Limit', ':=', '1024k/512k', 1),
('testuser', 'Service-Type', ':=', 'Framed-User', 2),
('testuser', 'Framed-Protocol', ':=', 'PPP', 3),
('admin', 'Mikrotik-Rate-Limit', ':=', '10240k/5120k', 1),
('admin', 'Service-Type', ':=', 'Framed-User', 2),
('admin', 'Framed-Protocol', ':=', 'PPP', 3);

-- Insert group configurations
INSERT INTO radgroupcheck (groupname, attribute, op, value) VALUES
('basic', 'Simultaneous-Use', ':=', '1'),
('premium', 'Simultaneous-Use', ':=', '3');

INSERT INTO radgroupreply (groupname, attribute, op, value, priority) VALUES
('basic', 'Mikrotik-Rate-Limit', ':=', '1024k/512k', 1),
('basic', 'Session-Timeout', ':=', '3600', 2),
('premium', 'Mikrotik-Rate-Limit', ':=', '10240k/5120k', 1),
('premium', 'Session-Timeout', ':=', '7200', 2);

-- Assign users to groups
INSERT INTO radusergroup (username, groupname, priority) VALUES
('testuser', 'basic', 1),
('admin', 'premium', 1);
