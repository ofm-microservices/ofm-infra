{{- define "ofm.prometheus.config" -}}
global:
  scrape_interval: 15s
  evaluation_interval: 15s

scrape_configs:
  - job_name: prometheus
    static_configs:
      - targets: ["prometheus:9090"]
  - job_name: tempo
    static_configs:
      - targets: ["tempo:3200"]
  - job_name: otel-collector
    static_configs:
      - targets: ["otel-collector:8888"]
  - job_name: monolith
    kubernetes_sd_configs:
      - role: pod
        namespaces:
          names: ["{{ .Values.global.namespace }}"]
    relabel_configs:
      - action: keep
        source_labels: [__meta_kubernetes_pod_label_app_kubernetes_io_component]
        regex: monolith
      - action: keep
        source_labels: [__meta_kubernetes_pod_container_name]
        regex: monolith
      - action: keep
        source_labels: [__meta_kubernetes_pod_container_port_name]
        regex: metrics
      - action: keep
        source_labels: [__meta_kubernetes_pod_phase]
        regex: Running
      - action: keep
        source_labels: [__meta_kubernetes_pod_ready]
        regex: "true"
  - job_name: api-gateway
    static_configs:
      - targets: ["api-gateway:9606"]
  - job_name: auth-service
    static_configs:
      - targets: ["auth-service:9601"]
  - job_name: user-service
    static_configs:
      - targets: ["user-service:9602"]
  - job_name: registration-saga-service
    static_configs:
      - targets: ["registration-saga-service:9600"]
  - job_name: gig-service
    static_configs:
      - targets: ["gig-service:9603"]
  - job_name: file-service
    static_configs:
      - targets: ["file-service:9604"]
  - job_name: chat-service
    static_configs:
      - targets: ["chat-service:9613"]
  - job_name: payment-service
    static_configs:
      - targets: ["payment-service:9609"]
  - job_name: order-service
    static_configs:
      - targets: ["order-service:9608"]
  - job_name: order-saga-service
    static_configs:
      - targets: ["order-saga-service:9607"]
  - job_name: realtime-service
    static_configs:
      - targets: ["realtime-service:9610"]
  - job_name: mail-service
    static_configs:
      - targets: ["mail-service:9605"]
  - job_name: search-service
    static_configs:
      - targets: ["search-service:9612"]
  - job_name: node-exporter
    static_configs:
      - targets: ["node-exporter:9100"]
  - job_name: kube-state-metrics
    static_configs:
      - targets: ["kube-state-metrics:8080"]
  - job_name: kafka-exporter
    static_configs:
      - targets: ["kafka-exporter:9308"]
  - job_name: migration-bridge
    static_configs:
      - targets: ["{{ .Values.global.externalHost }}:9607", "{{ .Values.global.externalHost }}:9608"]
  - job_name: migration-health-exporter
    static_configs:
      - targets: ["{{ .Values.global.externalHost }}:9615"]
  - job_name: kubelet-cadvisor
    kubernetes_sd_configs:
      - role: node
    scheme: https
    metrics_path: /metrics/cadvisor
    bearer_token_file: /var/run/secrets/kubernetes.io/serviceaccount/token
    tls_config:
      insecure_skip_verify: true
    relabel_configs:
      - action: replace
        target_label: __address__
        replacement: kubernetes.default.svc:443
      - action: replace
        source_labels: [__meta_kubernetes_node_name]
        target_label: __metrics_path__
        replacement: /api/v1/nodes/$1/proxy/metrics/cadvisor
{{- end }}
