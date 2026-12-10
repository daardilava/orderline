{{- define "orderline.labels" -}}
app.kubernetes.io/name: orderline
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{- define "orderline.image" -}}
{{ .Values.image.repository }}@{{ required "image.digest is required: deploy by digest, never by tag" .Values.image.digest }}
{{- end }}

{{/* Environment shared by the API, the worker and the migration job. */}}
{{- define "orderline.env" -}}
- name: DATABASE_URL
  valueFrom:
    secretKeyRef:
      name: {{ .Values.secrets.database }}
      key: DATABASE_URL
{{- end }}

{{- define "orderline.envFrom" -}}
- configMapRef:
    name: {{ .Release.Name }}-config
{{- if .Values.secrets.awsCredentials }}
- secretRef:
    name: {{ .Values.secrets.awsCredentials }}
{{- end }}
{{- end }}

{{- define "orderline.podSecurity" -}}
runAsNonRoot: true
runAsUser: 10001
runAsGroup: 10001
seccompProfile:
  type: RuntimeDefault
{{- end }}

{{- define "orderline.containerSecurity" -}}
allowPrivilegeEscalation: false
readOnlyRootFilesystem: true
capabilities:
  drop: ["ALL"]
{{- end }}
