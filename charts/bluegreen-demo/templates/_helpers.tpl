{{/* The release name is the live Service name, so scripts can address it without a lookup. */}}
{{- define "bluegreen-demo.name" -}}
{{- .Release.Name | trunc 50 | trimSuffix "-" -}}
{{- end -}}

{{- define "bluegreen-demo.selectorLabels" -}}
app.kubernetes.io/name: bluegreen-demo
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{- define "bluegreen-demo.labels" -}}
{{ include "bluegreen-demo.selectorLabels" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version }}
{{- end -}}

{{/* Fails the render for any value other than blue or green. */}}
{{- define "bluegreen-demo.activeColor" -}}
{{- if not (has .Values.activeColor (list "blue" "green")) -}}
{{- fail (printf "activeColor must be blue or green, got %q" (toString .Values.activeColor)) -}}
{{- end -}}
{{- .Values.activeColor -}}
{{- end -}}

{{- define "bluegreen-demo.previewColor" -}}
{{- if eq (include "bluegreen-demo.activeColor" .) "blue" -}}green{{- else -}}blue{{- end -}}
{{- end -}}
