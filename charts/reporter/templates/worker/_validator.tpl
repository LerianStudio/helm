{{/*
reporter.worker.validatorSidecar: the BCB validator as a native sidecar (init container with restartPolicy: Always,
Kubernetes 1.29+), so a KEDA ScaledJob pod still completes when the worker exits. Empty when off.
*/}}
{{- define "reporter.worker.validatorSidecar" -}}
{{- with .Values.worker.validator }}
{{- if .enabled }}
- name: validator
  image: "{{ .image.repository }}:{{ required "worker.validator.image.tag is required when worker.validator.enabled=true" .image.tag }}"
  imagePullPolicy: {{ .image.pullPolicy }}
  restartPolicy: Always
  securityContext:
    runAsUser: 10001
    runAsGroup: 10001
    runAsNonRoot: true
    capabilities:
      drop:
        - ALL
    readOnlyRootFilesystem: true
    allowPrivilegeEscalation: false
    seccompProfile:
      type: RuntimeDefault
  volumeMounts:
    - name: validator-tmp
      mountPath: /tmp
  resources:
    {{- toYaml .resources | nindent 4 }}
{{- end }}
{{- end }}
{{- end -}}
