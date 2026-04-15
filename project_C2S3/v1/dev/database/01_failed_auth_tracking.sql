-- Migration: Add failed authentication tracking and blocked IPs tables for SOAR
-- Purpose: Track Grafana login failures and auto-block IPs after 5 failures in 1 hour

-- Table to track failed authentication attempts
CREATE TABLE IF NOT EXISTS failed_auth_attempts (
    id SERIAL PRIMARY KEY,
    ip_address INET NOT NULL,
    service VARCHAR(50) NOT NULL,  -- 'grafana', 'event-listener', etc.
    username VARCHAR(255),
    attempt_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    reason TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Create index for faster lookups when counting failures
CREATE INDEX IF NOT EXISTS idx_failed_auth_ip_time 
    ON failed_auth_attempts(ip_address, service, attempt_timestamp DESC);

-- Table to track blocked IPs with automatic expiration
CREATE TABLE IF NOT EXISTS blocked_ips (
    id SERIAL PRIMARY KEY,
    ip_address INET NOT NULL UNIQUE,
    service VARCHAR(50) NOT NULL,  -- 'grafana', 'alb', etc.
    reason TEXT,
    blocked_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    unblock_at TIMESTAMP,  -- Automatically unblock after this time (NULL = permanent)
    status VARCHAR(20) DEFAULT 'active',  -- 'active', 'expired', 'manual_whitelist'
    blocked_by VARCHAR(255) DEFAULT 'soar-rule-engine',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Create index for faster lookups
CREATE INDEX IF NOT EXISTS idx_blocked_ip_status 
    ON blocked_ips(ip_address, service, status);

CREATE INDEX IF NOT EXISTS idx_blocked_ip_unblock_time 
    ON blocked_ips(unblock_at) WHERE status = 'active' AND unblock_at IS NOT NULL;

-- Add comment to tables for documentation
COMMENT ON TABLE failed_auth_attempts IS 'Tracks failed authentication attempts for SOAR IP blocking system';
COMMENT ON TABLE blocked_ips IS 'Stores blocked IPs with auto-unblock timestamps (3 hour default)';
COMMENT ON COLUMN blocked_ips.unblock_at IS 'Timestamp when IP auto-unblocks (NULL means manually managed or permanent block)';
COMMENT ON COLUMN blocked_ips.status IS 'active=currently blocked, expired=unblock time passed, manual_whitelist=permanently allowed';
