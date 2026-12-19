{{- define "generic.dbName" -}}
{{- default (.Release.Name | replace "-" "_") .Values.database.name }}
{{- end }}

{{- define "generic.pvcName" -}}
{{- default (printf "%s-data" .Release.Name) .Values.persistence.existingClaim }}
{{- end }}
