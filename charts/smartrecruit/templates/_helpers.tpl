{{/* Labels on every object of the release. */}}
{{- define "sr.labels" -}}
app.kubernetes.io/part-of: smartrecruit
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/instance: {{ .Release.Name }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/* Image reference. Usage: include "sr.image" (list $ "smartrecruit/identity-service" "tag") */}}
{{- define "sr.image" -}}
{{- $root := index . 0 -}}
{{- $repository := index . 1 -}}
{{- $tag := index . 2 | toString -}}
{{- if $root.Values.global.imageRegistry -}}
{{- printf "%s/%s:%s" $root.Values.global.imageRegistry $repository $tag -}}
{{- else -}}
{{- printf "%s:%s" $repository $tag -}}
{{- end -}}
{{- end }}

{{/* Public URL of the web app: https://1-2-3-4.sslip.io or http://smartrecruit.127.0.0.1.sslip.io:30080 */}}
{{- define "sr.publicUrl" -}}
{{- $scheme := ternary "https" "http" .Values.global.tls.enabled -}}
{{- if .Values.global.publicPort -}}
{{- printf "%s://%s:%v" $scheme .Values.global.host .Values.global.publicPort -}}
{{- else -}}
{{- printf "%s://%s" $scheme .Values.global.host -}}
{{- end -}}
{{- end }}

{{/* nodeSelector for a placement group. Usage: include "sr.nodeSelector" (list $ "data") */}}
{{- define "sr.nodeSelector" -}}
{{- $root := index . 0 -}}
{{- $group := index . 1 -}}
{{- with (index $root.Values.global.nodeSelectors $group) }}
nodeSelector:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- end }}

{{/* imagePullSecrets (ECR on AWS). Usage: include "sr.pullSecrets" $ */}}
{{- define "sr.pullSecrets" -}}
{{- with .Values.global.imagePullSecrets }}
imagePullSecrets:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- end }}

{{/* Container hardening shared by the Spring Boot services. */}}
{{- define "sr.containerSecurity" -}}
securityContext:
  allowPrivilegeEscalation: false
  capabilities:
    drop: ["ALL"]
{{- end }}
