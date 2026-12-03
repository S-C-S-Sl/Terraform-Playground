{{/* Name aller Ressourcen = Release-Name (z. B. "rabbitmq") */}}
{{- define "rabbitmq.fullname" -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "rabbitmq.selectorLabels" -}}
app.kubernetes.io/name: rabbitmq
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{- define "rabbitmq.labels" -}}
{{ include "rabbitmq.selectorLabels" . }}
app.kubernetes.io/version: {{ .Values.image.tag | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version }}
{{- end -}}

{{/* Fester DNS-Name des Service, auch aus anderen Namespaces erreichbar */}}
{{- define "rabbitmq.host" -}}
{{ include "rabbitmq.fullname" . }}.{{ .Release.Namespace }}.svc.cluster.local
{{- end -}}

{{/* Dienste als "name:vhost name:vhost" für das postStart-Skript */}}
{{- define "rabbitmq.clientsList" -}}
{{- $list := list -}}
{{- range .Values.clients }}{{ $list = append $list (printf "%s:%s" .name .vhost) }}{{ end -}}
{{- join " " $list -}}
{{- end -}}

{{/* Dienste als "name:namespace:vhost" für den Provisioner */}}
{{- define "rabbitmq.provisionerClients" -}}
{{- $list := list -}}
{{- range .Values.clients }}{{ $list = append $list (printf "%s:%s:%s" .name .namespace .vhost) }}{{ end -}}
{{- join " " $list -}}
{{- end -}}
