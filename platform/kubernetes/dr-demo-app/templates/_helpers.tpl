{{- define "dr-demo-app.name" -}}
{{- .Chart.Name -}}
{{- end -}}

{{- define "dr-demo-app.fullname" -}}
{{- printf "%s-%s" .Release.Name (include "dr-demo-app.name" .) | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "dr-demo-app.labels" -}}
app.kubernetes.io/name: {{ include "dr-demo-app.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
dr.region: {{ .Values.region.name }}
{{- end -}}

{{- define "dr-demo-app.selectorLabels" -}}
app.kubernetes.io/name: {{ include "dr-demo-app.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{- define "dr-demo-app.postgresFullname" -}}
{{- printf "%s-postgres" (include "dr-demo-app.fullname" .) -}}
{{- end -}}

{{- define "dr-demo-app.dbSecretName" -}}
{{- if .Values.bundledPostgres.enabled -}}
{{- printf "%s-db" (include "dr-demo-app.fullname" .) -}}
{{- else -}}
{{- .Values.externalDatabase.secretName -}}
{{- end -}}
{{- end -}}
