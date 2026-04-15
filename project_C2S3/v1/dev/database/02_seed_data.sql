-- RDS Database Seed Data
-- This script initializes the database with sample data for testing
-- Run AFTER 01_failed_auth_tracking.sql

-- Seed: Failed Authentication Attempts (simulating real login failures)
INSERT INTO failed_auth_attempts (ip_address, service, username, attempt_timestamp, reason, created_at)
VALUES
  ('192.168.1.100', 'grafana', 'admin', NOW() - INTERVAL '45 minutes', 'invalid_password', NOW()),
  ('192.168.1.100', 'grafana', 'admin', NOW() - INTERVAL '40 minutes', 'invalid_password', NOW()),
  ('192.168.1.100', 'grafana', 'admin', NOW() - INTERVAL '35 minutes', 'invalid_password', NOW()),
  ('192.168.1.100', 'grafana', 'admin', NOW() - INTERVAL '30 minutes', 'invalid_password', NOW()),
  ('192.168.1.100', 'grafana', 'admin', NOW() - INTERVAL '25 minutes', 'invalid_password', NOW()),
  ('192.168.1.101', 'grafana', 'monitor_user', NOW() - INTERVAL '20 minutes', 'user_not_found', NOW()),
  ('192.168.1.102', 'grafana', 'admin', NOW() - INTERVAL '15 minutes', 'account_locked', NOW()),
  ('10.235.1.50', 'grafana', 'guest', NOW() - INTERVAL '10 minutes', 'invalid_password', NOW()),
  ('10.235.1.50', 'grafana', 'guest', NOW() - INTERVAL '5 minutes', 'invalid_password', NOW());

-- Seed: Blocked IPs (showing examples of blocked systems)
INSERT INTO blocked_ips (ip_address, service, reason, blocked_at, unblock_at, status, blocked_by, created_at, updated_at)
VALUES
  ('203.0.113.50', 'grafana', 'Brute force attack - 5+ failed attempts', NOW() - INTERVAL '2 hours', NOW() + INTERVAL '1 hour', 'active', 'ip_blocking_engine', NOW(), NOW()),
  ('198.51.100.75', 'grafana', 'Suspicious activity - rapid auth attempts', NOW() - INTERVAL '90 minutes', NOW() + INTERVAL '90 minutes', 'active', 'ip_blocking_engine', NOW(), NOW()),
  ('172.16.0.100', 'grafana', 'Automated scan detected', NOW() - INTERVAL '4 hours', NOW() - INTERVAL '1 hour', 'expired', 'ip_blocking_engine', NOW() - INTERVAL '1 hour', NOW() - INTERVAL '1 hour'),
  ('10.0.0.50', 'grafana', 'Internal test - manual whitelist', NOW() - INTERVAL '24 hours', NULL, 'manual_whitelist', 'admin', NOW(), NOW());

-- Seed: Sample configuration data
INSERT INTO blocked_ips (ip_address, service, reason, blocked_at, unblock_at, status, blocked_by, created_at, updated_at)
VALUES
  ('192.168.100.0/24', 'grafana', 'Test network - allowed for monitoring', NOW(), NULL, 'manual_whitelist', 'system', NOW(), NOW())
ON CONFLICT (ip_address, service) DO UPDATE SET
  status = EXCLUDED.status,
  updated_at = CURRENT_TIMESTAMP;

-- Seed: Grafana users data (for reference - actual users managed in Grafana UI)
CREATE TABLE IF NOT EXISTS grafana_users (
  id SERIAL PRIMARY KEY,
  username VARCHAR(255) NOT NULL UNIQUE,
  email VARCHAR(255) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  is_admin BOOLEAN DEFAULT FALSE,
  is_active BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO grafana_users (username, email, password_hash, is_admin, is_active)
VALUES
  ('admin', 'admin@example.com', 'placeholder_hash_do_not_use', TRUE, TRUE),
  ('monitor_user', 'monitor@example.com', 'placeholder_hash_do_not_use', FALSE, TRUE),
  ('readonly_user', 'readonly@example.com', 'placeholder_hash_do_not_use', FALSE, TRUE)
ON CONFLICT (username) DO NOTHING;

-- Seed: Audit log table for tracking blocked IP actions
CREATE TABLE IF NOT EXISTS ip_blocking_audit_log (
  id SERIAL PRIMARY KEY,
  action VARCHAR(50) NOT NULL,
  ip_address INET NOT NULL,
  service VARCHAR(100),
  reason TEXT,
  actor_type VARCHAR(50),
  actor_name VARCHAR(255),
  result VARCHAR(20),
  details JSONB,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO ip_blocking_audit_log (action, ip_address, service, reason, actor_type, actor_name, result, details)
VALUES
  ('BLOCK_IP', '203.0.113.50'::inet, 'grafana', 'Automatic: 5+ failed attempts within 1 hour', 'SYSTEM', 'ip_blocking_engine', 'SUCCESS', '{"threshold": 5, "window_hours": 1, "failed_attempts": 5}'),
  ('BLOCK_IP', '198.51.100.75'::inet, 'grafana', 'Automatic: Rapid auth attempts detected', 'SYSTEM', 'ip_blocking_engine', 'SUCCESS', '{"requests_per_minute": 12, "threshold": 5}'),
  ('UNBLOCK_IP', '172.16.0.100'::inet, 'grafana', 'Automatic: 3-hour auto-unblock timer expired', 'SYSTEM', 'query_unblock_ips', 'SUCCESS', '{"unblock_timer_hours": 3}'),
  ('WHITELIST_IP', '10.0.0.50'::inet, 'grafana', 'Manual whitelist for internal testing', 'ADMIN', 'admin', 'SUCCESS', '{"manual_override": true}');

-- Create index on audit log for efficient queries
CREATE INDEX IF NOT EXISTS idx_audit_log_ip ON ip_blocking_audit_log(ip_address);
CREATE INDEX IF NOT EXISTS idx_audit_log_action ON ip_blocking_audit_log(action);
CREATE INDEX IF NOT EXISTS idx_audit_log_created ON ip_blocking_audit_log(created_at);

-- Seed: Configuration table for system settings
CREATE TABLE IF NOT EXISTS system_config (
  config_key VARCHAR(255) PRIMARY KEY,
  config_value TEXT NOT NULL,
  description TEXT,
  updated_by VARCHAR(255),
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO system_config (config_key, config_value, description, updated_by)
VALUES
  ('ip_blocking_failure_threshold', '5', 'Number of failed attempts to trigger IP block', 'system'),
  ('ip_blocking_tracking_window_hours', '1', 'Time window (hours) to count failed attempts', 'system'),
  ('ip_blocking_auto_unblock_hours', '3', 'Time before automatic IP unblock (hours)', 'system'),
  ('ip_blocking_enabled', 'true', 'Enable/disable IP blocking system', 'system'),
  ('grafana_security_group_id', 'sg-xxxxxxxxx', 'AWS Security Group ID for Grafana (update after deployment)', 'system')
ON CONFLICT (config_key) DO UPDATE SET
  updated_at = CURRENT_TIMESTAMP;

-- Verify data was inserted
SELECT 'failed_auth_attempts' as table_name, COUNT(*) as row_count FROM failed_auth_attempts
UNION ALL
SELECT 'blocked_ips', COUNT(*) FROM blocked_ips
UNION ALL
SELECT 'grafana_users', COUNT(*) FROM grafana_users
UNION ALL
SELECT 'ip_blocking_audit_log', COUNT(*) FROM ip_blocking_audit_log
UNION ALL
SELECT 'system_config', COUNT(*) FROM system_config;

-- Verify active blocks
SELECT 'Active Blocks:' as status, COUNT(*) as count FROM blocked_ips WHERE status = 'active'
UNION ALL
SELECT 'Expired Blocks:', COUNT(*) FROM blocked_ips WHERE status = 'expired'
UNION ALL
SELECT 'Whitelisted IPs:', COUNT(*) FROM blocked_ips WHERE status = 'manual_whitelist';
