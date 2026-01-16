;; Network Infrastructure Health Monitoring System Smart Contract
;; Real-time monitoring platform for distributed network nodes with automated alerting.
;; Tracks performance metrics (latency, bandwidth, CPU, memory, uptime) and validates against
;; configurable thresholds. Provides health scoring, historical analytics, and alert management.

;; Error constants for access control and validation
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INVALID-METRIC-DATA (err u101))
(define-constant ERR-NODE-NOT-FOUND (err u102))
(define-constant ERR-INVALID-THRESHOLD-VALUES (err u103))
(define-constant ERR-ALERT-NOT-FOUND (err u104))
(define-constant ERR-DUPLICATE-NODE-ID (err u105))

;; System configuration constants
(define-constant max-percentage u100)
(define-constant points-per-metric u20)
(define-constant max-health-points u100)
(define-constant healthy-status-threshold u80)
(define-constant warning-status-threshold u50)
(define-constant alert-weight-factor u5)
(define-constant block-interval u300)

;; Contract administrator for access control
(define-constant contract-owner tx-sender)

;; Registry storing metadata and configuration for monitored nodes
(define-map node-registry
  { node-id: (string-ascii 64) }
  {
    display-name: (string-ascii 128),
    ip-address: (string-ascii 45),
    status: (string-ascii 16),
    registered-at: uint,
    updated-at: uint
  }
)

;; Time-series storage for node performance measurements
(define-map metrics-history
  { node-id: (string-ascii 64), timestamp: uint }
  {
    latency-ms: uint,
    packet-loss-percent: uint,
    bandwidth-mbps: uint,
    cpu-percent: uint,
    memory-percent: uint,
    uptime-seconds: uint
  }
)

;; Configurable alert thresholds per monitored node
(define-map threshold-config
  { node-id: (string-ascii 64) }
  {
    max-latency: uint,
    max-packet-loss: uint,
    min-bandwidth: uint,
    max-cpu: uint,
    max-memory: uint,
    min-uptime: uint
  }
)

;; Alert tracking system with resolution status
(define-map alert-registry
  { alert-id: uint }
  {
    node-id: (string-ascii 64),
    category: (string-ascii 32),
    severity: (string-ascii 16),
    description: (string-ascii 256),
    created-at: uint,
    resolved: bool,
    resolved-at: (optional uint)
  }
)

;; System state tracking variables
(define-data-var next-alert-id uint u1)
(define-data-var total-nodes uint u0)
(define-data-var total-alerts uint u0)

;; Fetch complete node information from registry
(define-read-only (get-node-info (node-id (string-ascii 64)))
  (map-get? node-registry { node-id: node-id })
)

;; Retrieve latest performance metrics for a node
(define-read-only (get-latest-metrics (node-id (string-ascii 64)))
  (let ((current-block block-height))
    (map-get? metrics-history { 
      node-id: node-id, 
      timestamp: current-block 
    })
  )
)

;; Get historical metrics at specific timestamp
(define-read-only (get-metrics-at (node-id (string-ascii 64)) (timestamp uint))
  (map-get? metrics-history { 
    node-id: node-id, 
    timestamp: timestamp 
  })
)

;; Retrieve alert threshold configuration for a node
(define-read-only (get-thresholds (node-id (string-ascii 64)))
  (map-get? threshold-config { node-id: node-id })
)

;; Fetch complete alert information by ID
(define-read-only (get-alert-info (alert-id uint))
  (map-get? alert-registry { alert-id: alert-id })
)

;; Get aggregate system statistics
(define-read-only (get-system-stats)
  {
    total-nodes: (var-get total-nodes),
    total-alerts: (var-get total-alerts),
    next-alert-id: (var-get next-alert-id)
  }
)

;; Verify administrator privileges for caller
(define-read-only (is-admin (caller principal))
  (is-eq caller contract-owner)
)

;; Create new alert and store in registry
(define-private (create-alert 
    (node-id (string-ascii 64)) 
    (category (string-ascii 32)) 
    (severity (string-ascii 16)) 
    (description (string-ascii 256)))
  (let (
    (alert-id (var-get next-alert-id))
    (current-block block-height)
  )
    (begin
      (map-set alert-registry
        { alert-id: alert-id }
        {
          node-id: node-id,
          category: category,
          severity: severity,
          description: description,
          created-at: current-block,
          resolved: false,
          resolved-at: none
        }
      )
      (var-set next-alert-id (+ alert-id u1))
      (var-set total-alerts (+ (var-get total-alerts) u1))
      (ok alert-id)
    )
  )
)

;; Validate metrics against thresholds and trigger alerts
(define-private (check-thresholds 
    (node-id (string-ascii 64)) 
    (metrics {
      latency-ms: uint,
      packet-loss-percent: uint,
      bandwidth-mbps: uint,
      cpu-percent: uint,
      memory-percent: uint,
      uptime-seconds: uint
    }))
  (let (
    (thresholds (unwrap! (get-thresholds node-id) (err u0)))
  )
    (begin
      ;; Check latency threshold violation
      (if (> (get latency-ms metrics) (get max-latency thresholds))
        (begin 
          (unwrap-panic (create-alert node-id "high-network-latency" "critical" 
            "Network latency has exceeded the configured threshold"))
          u0)
        u0)
      
      ;; Check packet loss threshold violation
      (if (> (get packet-loss-percent metrics) (get max-packet-loss thresholds))
        (begin
          (unwrap-panic (create-alert node-id "excessive-packet-loss" "critical"
            "Packet loss percentage has exceeded the configured threshold"))
          u0)
        u0)
      
      ;; Check bandwidth below minimum threshold
      (if (< (get bandwidth-mbps metrics) (get min-bandwidth thresholds))
        (begin
          (unwrap-panic (create-alert node-id "insufficient-bandwidth" "warning"
            "Network bandwidth has fallen below the minimum threshold"))
          u0)
        u0)
      
      ;; Check CPU utilization threshold violation
      (if (> (get cpu-percent metrics) (get max-cpu thresholds))
        (begin
          (unwrap-panic (create-alert node-id "high-cpu-utilization" "warning"
            "CPU utilization has exceeded the configured threshold"))
          u0)
        u0)
      
      ;; Check memory utilization threshold violation
      (if (> (get memory-percent metrics) (get max-memory thresholds))
        (begin
          (unwrap-panic (create-alert node-id "high-memory-utilization" "warning"
            "Memory utilization has exceeded the configured threshold"))
          u0)
        u0)
      
      ;; Check uptime below minimum threshold
      (if (< (get uptime-seconds metrics) (get min-uptime thresholds))
        (begin
          (unwrap-panic (create-alert node-id "insufficient-uptime" "warning"
            "System uptime has fallen below the minimum threshold"))
          u0)
        u0)
      
      (ok true)
    )
  )
)

;; Register new node in monitoring system
(define-public (register-node 
    (node-id (string-ascii 64)) 
    (display-name (string-ascii 128)) 
    (ip-address (string-ascii 45)))
  (let ((current-block block-height))
    (begin
      (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (> (len node-id) u0) ERR-INVALID-METRIC-DATA)
      (asserts! (> (len display-name) u0) ERR-INVALID-METRIC-DATA)
      (asserts! (> (len ip-address) u0) ERR-INVALID-METRIC-DATA)
      (asserts! (is-none (get-node-info node-id)) ERR-DUPLICATE-NODE-ID)
      
      (map-set node-registry
        { node-id: node-id }
        {
          display-name: display-name,
          ip-address: ip-address,
          status: "active",
          registered-at: current-block,
          updated-at: current-block
        }
      )
      (var-set total-nodes (+ (var-get total-nodes) u1))
      (ok node-id)
    )
  )
)

;; Update operational status of registered node
(define-public (update-node-status 
    (node-id (string-ascii 64)) 
    (new-status (string-ascii 16)))
  (let ((current-block block-height))
    (begin
      (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (> (len node-id) u0) ERR-INVALID-METRIC-DATA)
      (asserts! (> (len new-status) u0) ERR-INVALID-METRIC-DATA)
      
      (let ((node-data (unwrap! (get-node-info node-id) ERR-NODE-NOT-FOUND)))
        (begin
          (map-set node-registry
            { node-id: node-id }
            {
              display-name: (get display-name node-data),
              ip-address: (get ip-address node-data),
              status: new-status,
              registered-at: (get registered-at node-data),
              updated-at: current-block
            }
          )
          (ok true)
        )
      )
    )
  )
)

;; Set alert thresholds for specific node
(define-public (set-thresholds 
    (node-id (string-ascii 64))
    (max-latency uint) 
    (max-packet-loss uint) 
    (min-bandwidth uint)
    (max-cpu uint) 
    (max-memory uint) 
    (min-uptime uint))
  (begin
    (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
    (asserts! (and (<= max-packet-loss max-percentage) 
                   (<= max-cpu max-percentage)
                   (<= max-memory max-percentage)) ERR-INVALID-THRESHOLD-VALUES)
    (asserts! (> max-latency u0) ERR-INVALID-THRESHOLD-VALUES)
    (asserts! (> min-bandwidth u0) ERR-INVALID-THRESHOLD-VALUES)
    (asserts! (> min-uptime u0) ERR-INVALID-THRESHOLD-VALUES)
    
    (map-set threshold-config
      { node-id: node-id }
      {
        max-latency: max-latency,
        max-packet-loss: max-packet-loss,
        min-bandwidth: min-bandwidth,
        max-cpu: max-cpu,
        max-memory: max-memory,
        min-uptime: min-uptime
      }
    )
    (ok true)
  )
)

;; Record performance metrics and trigger threshold validation
(define-public (record-metrics 
    (node-id (string-ascii 64))
    (latency uint) 
    (packet-loss uint) 
    (bandwidth uint)
    (cpu-usage uint) 
    (memory-usage uint) 
    (uptime uint))
  (let (
    (current-block block-height)
    (metric-data {
      latency-ms: latency,
      packet-loss-percent: packet-loss,
      bandwidth-mbps: bandwidth,
      cpu-percent: cpu-usage,
      memory-percent: memory-usage,
      uptime-seconds: uptime
    })
  )
    (begin
      (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
      (asserts! (and (<= packet-loss max-percentage)
                     (<= cpu-usage max-percentage)
                     (<= memory-usage max-percentage)) ERR-INVALID-METRIC-DATA)
      
      (map-set metrics-history
        { node-id: node-id, timestamp: current-block }
        metric-data
      )
      
      ;; Validate against thresholds if configured
      (if (is-some (get-thresholds node-id))
        (try! (check-thresholds node-id metric-data))
        true)
      
      (ok current-block)
    )
  )
)

;; Mark alert as resolved with timestamp
(define-public (resolve-alert (alert-id uint))
  (let (
    (alert-data (unwrap! (get-alert-info alert-id) ERR-ALERT-NOT-FOUND))
    (current-block block-height)
  )
    (begin
      (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (is-eq (get resolved alert-data) false) ERR-ALERT-NOT-FOUND)
      
      (map-set alert-registry
        { alert-id: alert-id }
        (merge alert-data {
          resolved: true,
          resolved-at: (some current-block)
        })
      )
      (ok true)
    )
  )
)

;; Remove node from monitoring system
(define-public (deregister-node (node-id (string-ascii 64)))
  (begin
    (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
    
    (map-delete node-registry { node-id: node-id })
    (map-delete threshold-config { node-id: node-id })
    (var-set total-nodes (- (var-get total-nodes) u1))
    (ok true)
  )
)

;; Calculate health score based on threshold compliance (0-100)
(define-public (get-health-score (node-id (string-ascii 64)))
  (let (
    (metrics (unwrap! (get-latest-metrics node-id) ERR-NODE-NOT-FOUND))
    (thresholds (unwrap! (get-thresholds node-id) ERR-NODE-NOT-FOUND))
  )
    (let (
      (latency-score (if (<= (get latency-ms metrics) (get max-latency thresholds)) 
            points-per-metric u0))
      (packet-loss-score (if (<= (get packet-loss-percent metrics) (get max-packet-loss thresholds)) 
            points-per-metric u0))
      (bandwidth-score (if (>= (get bandwidth-mbps metrics) (get min-bandwidth thresholds)) 
            points-per-metric u0))
      (cpu-score (if (<= (get cpu-percent metrics) (get max-cpu thresholds)) 
            points-per-metric u0))
      (memory-score (if (<= (get memory-percent metrics) (get max-memory thresholds)) 
            points-per-metric u0))
    )
      (ok (+ latency-score packet-loss-score bandwidth-score cpu-score memory-score))
    )
  )
)

;; Count unresolved alerts for specific node
(define-public (count-active-alerts (node-id (string-ascii 64)))
  (begin
    (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
    (ok (fold count-node-alerts 
         (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20) 
         { node-id: node-id, count: u0 }))
  )
)

;; Helper to accumulate unresolved alerts for node
(define-private (count-node-alerts 
    (alert-id uint) 
    (acc { node-id: (string-ascii 64), count: uint }))
  (let ((alert (map-get? alert-registry { alert-id: alert-id })))
    (match alert
      data (if (and (is-eq (get node-id data) (get node-id acc))
                    (is-eq (get resolved data) false))
              (merge acc { count: (+ (get count acc) u1) })
              acc)
      acc)
  )
)

;; Fetch metrics within time range
(define-public (get-metrics-range 
    (node-id (string-ascii 64)) 
    (start-time uint) 
    (end-time uint))
  (begin
    (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
    (asserts! (> end-time start-time) ERR-INVALID-METRIC-DATA)
    (ok (fold collect-range-metrics 
         (list start-time (+ start-time block-interval) 
               (+ start-time (* block-interval u2)) 
               (+ start-time (* block-interval u3)) 
               (+ start-time (* block-interval u4)) 
               (+ start-time (* block-interval u5)) 
               (+ start-time (* block-interval u6)) 
               (+ start-time (* block-interval u7)))
         { node-id: node-id, metrics: (list), end-time: end-time }))
  )
)

;; Helper to collect metrics in time range
(define-private (collect-range-metrics 
    (timestamp uint) 
    (acc { 
      node-id: (string-ascii 64), 
      metrics: (list 10 (optional {
        latency-ms: uint, 
        packet-loss-percent: uint, 
        bandwidth-mbps: uint,
        cpu-percent: uint, 
        memory-percent: uint, 
        uptime-seconds: uint
      })), 
      end-time: uint 
    }))
  (if (<= timestamp (get end-time acc))
    (let ((data (map-get? metrics-history 
          { node-id: (get node-id acc), timestamp: timestamp })))
      (merge acc { 
        metrics: (unwrap-panic (as-max-len? (append (get metrics acc) data) u10))
      }))
    acc)
)

;; Comprehensive system health assessment
(define-public (get-system-health)
  (let (
    (nodes (var-get total-nodes))
    (alerts (var-get total-alerts))
  )
    (if (> nodes u0)
      (let (
        (active-alerts (fold count-unresolved-alerts 
             (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20 
                   u21 u22 u23 u24 u25 u26 u27 u28 u29 u30 u31 u32 u33 u34 u35 u36 u37 u38 u39 u40
                   u41 u42 u43 u44 u45 u46 u47 u48 u49 u50) u0))
        (health-percent (if (> active-alerts u0)
                           (if (>= (* active-alerts max-health-points) 
                                   (* nodes points-per-metric))
                             u0
                             (- max-health-points 
                                (/ (* active-alerts max-health-points) 
                                   (* nodes alert-weight-factor))))
                           max-health-points))
      )
        (ok {
          total-nodes: nodes,
          total-alerts: alerts,
          active-alerts: active-alerts,
          health-percentage: health-percent,
          system-status: (if (>= health-percent healthy-status-threshold) "healthy" 
                    (if (>= health-percent warning-status-threshold) "warning" "critical"))
        }))
      (ok {
        total-nodes: u0,
        total-alerts: u0,
        active-alerts: u0,
        health-percentage: max-health-points,
        system-status: "no-nodes-registered"
      }))
  )
)

;; Helper to count all unresolved alerts
(define-private (count-unresolved-alerts (alert-id uint) (count uint))
  (let ((alert (map-get? alert-registry { alert-id: alert-id })))
    (match alert
      data (if (is-eq (get resolved data) false)
              (+ count u1)
              count)
      count)
  )
)

;; Get complete alert history for node
(define-public (get-alert-history (node-id (string-ascii 64)))
  (begin
    (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
    (ok (fold collect-node-alerts 
         (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20
               u21 u22 u23 u24 u25 u26 u27 u28 u29 u30)
         { node-id: node-id, history: (list) }))
  )
)

;; Helper to collect all node alerts
(define-private (collect-node-alerts 
    (alert-id uint) 
    (acc { node-id: (string-ascii 64), history: (list 30 uint) }))
  (let ((alert (map-get? alert-registry { alert-id: alert-id })))
    (match alert
      data (if (is-eq (get node-id data) (get node-id acc))
              (merge acc { 
                history: (unwrap-panic (as-max-len? (append (get history acc) alert-id) u30))
              })
              acc)
      acc)
  )
)

;; Batch update node status for multiple nodes
(define-public (batch-update-status 
    (node-list (list 10 (string-ascii 64))) 
    (new-status (string-ascii 16)))
  (let ((current-block block-height))
    (begin
      (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (> (len new-status) u0) ERR-INVALID-METRIC-DATA)
      (ok (fold apply-batch-update node-list 
           { status: new-status, updated: u0, block: current-block }))
    )
  )
)

;; Helper for batch status updates
(define-private (apply-batch-update 
    (node-id (string-ascii 64)) 
    (acc { status: (string-ascii 16), updated: uint, block: uint }))
  (let ((node (map-get? node-registry { node-id: node-id })))
    (match node
      data (begin
        (map-set node-registry
          { node-id: node-id }
          (merge data {
            status: (get status acc),
            updated-at: (get block acc)
          })
        )
        (merge acc { updated: (+ (get updated acc) u1) }))
      acc)
  )
)

;; Calculate average metrics over time period
(define-public (get-average-metrics 
    (node-id (string-ascii 64)) 
    (period-blocks uint))
  (let (
    (current-block block-height)
    (start-time (- current-block period-blocks))
  )
    (begin
      (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
      (ok (fold accumulate-averages
           (list start-time (+ start-time block-interval) 
                 (+ start-time (* block-interval u2)) 
                 (+ start-time (* block-interval u3)) 
                 (+ start-time (* block-interval u4)) 
                 (+ start-time (* block-interval u5)) 
                 (+ start-time (* block-interval u6)) 
                 (+ start-time (* block-interval u7)) 
                 (+ start-time (* block-interval u8)) 
                 (+ start-time (* block-interval u9)))
           { 
             node-id: node-id, 
             sum-latency: u0, 
             sum-cpu: u0, 
             sum-memory: u0, 
             sample-count: u0,
             end-time: current-block
           }))
    )
  )
)

;; Helper to accumulate metrics for averaging
(define-private (accumulate-averages 
    (timestamp uint) 
    (acc { 
      node-id: (string-ascii 64), 
      sum-latency: uint, 
      sum-cpu: uint, 
      sum-memory: uint, 
      sample-count: uint, 
      end-time: uint 
    }))
  (if (<= timestamp (get end-time acc))
    (let ((data (map-get? metrics-history 
          { node-id: (get node-id acc), timestamp: timestamp })))
      (match data
        metrics (merge acc {
          sum-latency: (+ (get sum-latency acc) (get latency-ms metrics)),
          sum-cpu: (+ (get sum-cpu acc) (get cpu-percent metrics)),
          sum-memory: (+ (get sum-memory acc) (get memory-percent metrics)),
          sample-count: (+ (get sample-count acc) u1)
        })
        acc))
    acc)
)