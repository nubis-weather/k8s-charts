{{/*
Expand the name of the chart.
*/}}
{{- define "microservice.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Use the release name for resources unless explicitly overridden.
*/}}
{{- define "microservice.fullname" -}}
{{- default .Release.Name .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Allow the release namespace to be overridden for multi-namespace deployments in combined charts.
*/}}
{{- define "microservice.namespace" -}}
{{- default .Release.Namespace .Values.namespaceOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "microservice.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "microservice.labels" -}}
helm.sh/chart: {{ include "microservice.chart" . }}
{{ include "microservice.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "microservice.selectorLabels" -}}
app.kubernetes.io/name: {{ include "microservice.name" . | quote }}
app.kubernetes.io/instance: {{ .Release.Name | quote }}
{{- end }}

{{/*
The URL path prefix as normalized by podinfo, empty for the root.
*/}}
{{- define "microservice.prefix" -}}
{{- $prefix := clean (printf "/%s" (.Values.prefix | default "" | trim)) }}
{{- if ne $prefix "/" }}
{{- $prefix }}
{{- end }}
{{- end }}

{{/*
Labels of the test pods, with a name that the podinfo selectors do not match.
*/}}
{{- define "microservice.testLabels" -}}
helm.sh/chart: {{ include "microservice.chart" . }}
app.kubernetes.io/name: {{ include "microservice.fullname" . | trunc 53 | trimSuffix "-" }}-helm-test
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Format a scalar. Numbers from values files are floats, large whole ones would print in scientific notation.
*/}}
{{- define "microservice.scalar" -}}
{{- if and (kindIs "float64" .) (eq (floor .) .) -}}
{{- printf "%.0f" . -}}
{{- else -}}
{{- . -}}
{{- end -}}
{{- end }}

{{/*
The service image reference, optionally pinned by digest.
*/}}
{{- define "microservice.image" -}}
{{- $repository := required "image.repository is required" .Values.image.repository }}
{{- $tag := required "image.tag is required" .Values.image.tag }}
{{- printf "%s:%s" $repository (include "microservice.scalar" $tag) }}
{{- with .Values.image.digest }}@{{ . }}{{ end }}
{{- end }}

{{/*
The image of the Helm test pods and hook jobs, which provides sh, curl and podcli.
*/}}
{{- define "microservice.testsImage" -}}
{{- required "tests.image is required" .Values.tests.image }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "microservice.serviceAccountName" -}}
{{- if .Values.serviceAccount.enabled }}
{{- default (include "microservice.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Create the name of the TLS secret for the secure port.
*/}}
{{- define "microservice.tlsSecretName" -}}
{{- $fullname := include "microservice.fullname" . -}}
{{- default (printf "%s-tls" $fullname) .Values.tls.secretName }}
{{- end }}

{{/*
The directory of the SPIFFE Workload API socket, where the CSI volume is mounted.
*/}}
{{- define "microservice.spiffeSocketDir" -}}
{{- dir (trimPrefix "unix://" .Values.spiffe.endpointSocket) }}
{{- end }}

{{/*
The sampler argument as a string, where zero is a valid value.
*/}}
{{- define "microservice.otelSamplerArg" -}}
{{- if not (kindIs "invalid" .Values.otel.samplerArg) }}
{{- toString .Values.otel.samplerArg }}
{{- end }}
{{- end }}

{{/*
The OpenTelemetry environment variables, except the ones set in extraEnvs.
The Kubernetes resource attributes are set from the downward API.
*/}}
{{- define "microservice.otelEnv" -}}
{{- $fullname := include "microservice.fullname" . }}
{{- $namespace := include "microservice.namespace" . }}
{{- $attributes := dict
  "k8s.namespace.name" $namespace
  "k8s.deployment.name" $fullname
  "k8s.container.name" .Chart.Name
  "k8s.pod.name" "$(OTEL_RESOURCE_ATTRIBUTES_POD_NAME)"
  "k8s.pod.uid" "$(OTEL_RESOURCE_ATTRIBUTES_POD_UID)"
  "k8s.node.name" "$(OTEL_RESOURCE_ATTRIBUTES_NODE_NAME)"
  "service.namespace" $namespace
}}
{{- $pairs := list }}
{{- range $key, $value := mergeOverwrite $attributes .Values.otel.resourceAttributes }}
{{- $pairs = append $pairs (printf "%s=%s" $key (include "microservice.scalar" $value)) }}
{{- end }}
{{- $env := list
  (dict "name" "OTEL_SERVICE_NAME" "value" (default $fullname .Values.otel.serviceName))
  (dict "name" "OTEL_EXPORTER_OTLP_ENDPOINT" "value" (required "otel.endpoint is required when otel.enabled" .Values.otel.endpoint))
}}
{{- with .Values.otel.protocol }}
{{- $env = append $env (dict "name" "OTEL_EXPORTER_OTLP_PROTOCOL" "value" .) }}
{{- end }}
{{- with .Values.otel.sampler }}
{{- $env = append $env (dict "name" "OTEL_TRACES_SAMPLER" "value" .) }}
{{- end }}
{{- with include "microservice.otelSamplerArg" . }}
{{- $env = append $env (dict "name" "OTEL_TRACES_SAMPLER_ARG" "value" .) }}
{{- end }}
{{- $env = concat $env (list
  (dict "name" "OTEL_RESOURCE_ATTRIBUTES_POD_NAME" "valueFrom" (dict "fieldRef" (dict "fieldPath" "metadata.name")))
  (dict "name" "OTEL_RESOURCE_ATTRIBUTES_POD_UID" "valueFrom" (dict "fieldRef" (dict "fieldPath" "metadata.uid")))
  (dict "name" "OTEL_RESOURCE_ATTRIBUTES_NODE_NAME" "valueFrom" (dict "fieldRef" (dict "fieldPath" "spec.nodeName")))
  (dict "name" "OTEL_RESOURCE_ATTRIBUTES" "value" (join "," $pairs))
) }}
{{- $overrides := list }}
{{- range .Values.extraEnvs }}
{{- $overrides = append $overrides .name }}
{{- end }}
{{- $out := list }}
{{- range $env }}
{{- if not (has .name $overrides) }}
{{- $out = append $out . }}
{{- end }}
{{- end }}
{{- with $out }}
{{- toYaml . }}
{{- end }}
{{- end }}
