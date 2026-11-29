{{- define "log.labels" -}}
app.kubernetes.io/part-of: smartrecruit-logging
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/instance: {{ .Release.Name }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "log.kibanaHost" -}}
{{- printf "kibana.%s" .Values.global.host -}}
{{- end }}

{{- define "log.kibanaUrl" -}}
{{- $scheme := ternary "https" "http" .Values.global.tls.enabled -}}
{{- if .Values.global.publicPort -}}
{{- printf "%s://%s:%v" $scheme (include "log.kibanaHost" .) .Values.global.publicPort -}}
{{- else -}}
{{- printf "%s://%s" $scheme (include "log.kibanaHost" .) -}}
{{- end -}}
{{- end }}

{{- define "log.nodeSelector" -}}
{{- with .Values.nodeSelector }}
nodeSelector:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- end }}
