# Network Infrastructure Health Monitoring System Contract

A Clarity smart contract for real-time monitoring of distributed network nodes with automated alerting and health scoring capabilities.

## Overview

This smart contract provides a comprehensive monitoring platform for tracking performance metrics across multiple network nodes. It includes configurable threshold-based alerting, historical analytics, and system-wide health assessment.

## Features

- Node registration and management
- Real-time performance metrics recording
- Configurable threshold monitoring
- Automated alert generation
- Health scoring system
- Historical data tracking
- Batch operations support
- System-wide health assessment

## Monitored Metrics

The system tracks six key performance indicators for each node:

- Latency (milliseconds)
- Packet Loss (percentage)
- Bandwidth (Mbps)
- CPU Utilization (percentage)
- Memory Utilization (percentage)
- Uptime (seconds)

## Access Control

All write operations require administrator privileges. Only the contract owner (deployer) can:

- Register and deregister nodes
- Update node status
- Configure alert thresholds
- Record metrics
- Resolve alerts
- Perform batch updates

## Error Codes

- `u100` - Unauthorized access attempt
- `u101` - Invalid metric data provided
- `u102` - Node not found in registry
- `u103` - Invalid threshold values
- `u104` - Alert not found
- `u105` - Duplicate node ID

## Core Functions

### Node Management

**register-node**
```clarity
(register-node (node-id (string-ascii 64)) 
               (display-name (string-ascii 128)) 
               (ip-address (string-ascii 45)))
```
Registers a new node in the monitoring system. Returns the node ID on success.

**update-node-status**
```clarity
(update-node-status (node-id (string-ascii 64)) 
                    (new-status (string-ascii 16)))
```
Updates the operational status of a registered node.

**deregister-node**
```clarity
(deregister-node (node-id (string-ascii 64)))
```
Removes a node from the monitoring system and cleans up associated data.

### Threshold Configuration

**set-thresholds**
```clarity
(set-thresholds (node-id (string-ascii 64))
                (max-latency uint) 
                (max-packet-loss uint) 
                (min-bandwidth uint)
                (max-cpu uint) 
                (max-memory uint) 
                (min-uptime uint))
```
Configures alert thresholds for a specific node. Percentage values must be between 0-100.

### Metrics Recording

**record-metrics**
```clarity
(record-metrics (node-id (string-ascii 64))
                (latency uint) 
                (packet-loss uint) 
                (bandwidth uint)
                (cpu-usage uint) 
                (memory-usage uint) 
                (uptime uint))
```
Records performance metrics for a node at the current block height. Automatically triggers threshold validation and alert generation if violations are detected.

### Alert Management

**resolve-alert**
```clarity
(resolve-alert (alert-id uint))
```
Marks an alert as resolved and records the resolution timestamp.

**get-alert-history**
```clarity
(get-alert-history (node-id (string-ascii 64)))
```
Retrieves all alerts (resolved and unresolved) for a specific node.

### Health Monitoring

**get-health-score**
```clarity
(get-health-score (node-id (string-ascii 64)))
```
Calculates a health score (0-100) based on current metrics against configured thresholds. Each metric contributes 20 points when within acceptable ranges.

**get-system-health**
```clarity
(get-system-health)
```
Provides comprehensive system-wide health assessment including:
- Total nodes registered
- Total alerts generated
- Active unresolved alerts
- Overall health percentage
- System status (healthy, warning, critical, or no-nodes-registered)

### Data Retrieval

**get-node-info**
```clarity
(get-node-info (node-id (string-ascii 64)))
```
Retrieves complete node registration information.

**get-latest-metrics**
```clarity
(get-latest-metrics (node-id (string-ascii 64)))
```
Returns the most recent metrics recorded for a node.

**get-metrics-at**
```clarity
(get-metrics-at (node-id (string-ascii 64)) (timestamp uint))
```
Retrieves historical metrics at a specific timestamp.

**get-metrics-range**
```clarity
(get-metrics-range (node-id (string-ascii 64)) 
                   (start-time uint) 
                   (end-time uint))
```
Fetches metrics within a specified time range at 300-block intervals.

**get-average-metrics**
```clarity
(get-average-metrics (node-id (string-ascii 64)) 
                     (period-blocks uint))
```
Calculates average metrics over a specified time period.

### Batch Operations

**batch-update-status**
```clarity
(batch-update-status (node-list (list 10 (string-ascii 64))) 
                     (new-status (string-ascii 16)))
```
Updates status for multiple nodes in a single transaction. Maximum 10 nodes per batch.

## Alert System

Alerts are automatically generated when metrics violate configured thresholds. Each alert includes:

- Associated node ID
- Alert category
- Severity level (critical or warning)
- Description
- Creation timestamp
- Resolution status

### Alert Categories

- `high-network-latency` (critical)
- `excessive-packet-loss` (critical)
- `insufficient-bandwidth` (warning)
- `high-cpu-utilization` (warning)
- `high-memory-utilization` (warning)
- `insufficient-uptime` (warning)

## Health Scoring

The system uses a 100-point scale for health assessment:

- Node-level: 20 points per metric when within thresholds
- System-level: Based on active alert count relative to registered nodes
  - Healthy: 80 or above
  - Warning: 50-79
  - Critical: Below 50

## Constants

- `max-percentage`: 100
- `points-per-metric`: 20
- `max-health-points`: 100
- `healthy-status-threshold`: 80
- `warning-status-threshold`: 50
- `block-interval`: 300 blocks
- `alert-weight-factor`: 5

## Usage Example

```clarity
;; Register a node
(contract-call? .network-monitor register-node 
  "node-001" 
  "Production Server 1" 
  "192.168.1.100")

;; Set thresholds
(contract-call? .network-monitor set-thresholds 
  "node-001" 
  u100    ;; max latency 100ms
  u5      ;; max packet loss 5%
  u100    ;; min bandwidth 100 Mbps
  u80     ;; max CPU 80%
  u85     ;; max memory 85%
  u86400) ;; min uptime 1 day

;; Record metrics
(contract-call? .network-monitor record-metrics 
  "node-001" 
  u45     ;; latency
  u2      ;; packet loss
  u150    ;; bandwidth
  u65     ;; CPU
  u70     ;; memory
  u172800) ;; uptime

;; Check health score
(contract-call? .network-monitor get-health-score "node-001")

;; View system health
(contract-call? .network-monitor get-system-health)
```

## Limitations

- Maximum 10 nodes in batch operations
- Alert history limited to 30 most recent alerts per node
- Metrics range queries return up to 10 data points
- Active alert counting limited to 20 alerts per node
- Historical data stored at block-level granularity

## Security Considerations

- All administrative functions are restricted to contract owner
- Input validation on all percentage values (0-100 range)
- Non-empty string validation for IDs and names
- Duplicate node ID prevention
- Threshold validation ensures logical values

## Data Storage

The contract uses four primary data maps:

- `node-registry`: Node metadata and configuration
- `metrics-history`: Time-series performance data
- `threshold-config`: Alert threshold settings per node
- `alert-registry`: Alert records with resolution tracking