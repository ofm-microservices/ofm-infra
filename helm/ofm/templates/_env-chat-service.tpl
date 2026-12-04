{{- define "ofm.serviceEnv.chat-service" -}}
{{- $host := include "ofm.externalHost" . -}}
{{- $service := index .Values.services "chat-service" | default dict -}}
- name: APP_NAME
  value: chat-service
- name: APP_ENV
  value: local
- name: APP_LOG_LEVEL
  value: info
- name: KAFKA_BROKERS
  value: {{ include "ofm.kafkaHost" . }}:9092
- name: KAFKA_CHAT_GROUP_ID
  value: chat-service
- name: CHAT_RECOVERY_TOPIC
  value: migration.recovery.commands.chat
- name: CHAT_RECOVERY_GROUP
  value: chat-service-recovery
- name: CHAT_RECOVERY_COMPLETED_TOPIC
  value: migration.recovery.completed
- name: GRPC_HOST
  value: 0.0.0.0
- name: GRPC_PORT
  value: "9512"
- name: DB_HOST
  value: {{ $host }}
- name: DB_PORT
  value: "5438"
- name: DB_USER
  value: admin
- name: DB_PASSWORD
  value: admin
- name: DB_NAME
  value: chat_service
- name: CURSOR_SECRET
  value: 4b0970e1c2d84722a07a3d05df6017f7c6d1b424f8ce3a2ef3a4283d1d26f8d8
- name: CRYPTO_SECRET
  value: {{ required "global.chat.messageSecret is required" .Values.global.chat.messageSecret | quote }}
- name: FILE_SERVICE_ADDRESS
  value: file-service.{{ .Release.Namespace }}.svc.{{ .Values.global.clusterDomain }}:9504
- name: NATS_USER
  value: ""
- name: NATS_PASSWORD
  value: ""
- name: NATS_STREAM_CHAT_LIFECYCLE
  value: CHAT_LIFECYCLE
- name: NATS_STREAM_REALTIME
  value: REALTIME
- name: NATS_SUBJECT_CHAT_CREATE
  value: chat.create
- name: NATS_SUBJECT_CHAT_CLOSE
  value: chat.close
- name: NATS_SUBJECT_REALTIME
  value: realtime
- name: METRICS_ENABLED
  value: "true"
- name: METRICS_HOST
  value: 0.0.0.0
- name: METRICS_PORT
  value: "9613"
- name: METRICS_PATH
  value: /metrics
- name: TRACING_ENABLED
  value: "true"
- name: OTEL_EXPORTER_OTLP_ENDPOINT
  value: http://otel-collector.{{ .Release.Namespace }}.svc.{{ .Values.global.clusterDomain }}:4318
- name: OTEL_EXPORTER_OTLP_PROTOCOL
  value: http/protobuf
- name: SERVICE_VERSION
  value: k3s
{{- end -}}
