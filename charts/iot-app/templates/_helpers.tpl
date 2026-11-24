{{/* 공통 라벨 (원시 매니페스트와 같은 두 개만. Helm이 설치 때 managed-by · release 주석을 따로 붙인다) */}}
{{- define "iot.labels" -}}
app.kubernetes.io/name: {{ . }}
app.kubernetes.io/part-of: iot
{{- end }}

{{/* 이미지 주소: <registry>/<이름>:<tag>
     step4.0.5: registry(ECR 주소)는 values.yaml에 둔다. 비면 렌더링을 멈춘다 (빈 주소로 배포되지 않게) */}}
{{- define "iot.registry" -}}
{{ required "image.registry가 비어 있다: values.yaml의 image.registry(ECR 주소)를 확인한다" .Values.image.registry }}
{{- end }}

{{- define "iot.image" -}}
{{ include "iot.registry" .root }}/{{ .image }}:{{ .root.Values.image.tag }}
{{- end }}

{{/* 3.9 무중단 롤링 (Deployment spec) */}}
{{- define "iot.rollout" -}}
strategy:
  type: RollingUpdate
  rollingUpdate:
    maxUnavailable: {{ .Values.rollout.maxUnavailable }}
    maxSurge: {{ .Values.rollout.maxSurge }}
minReadySeconds: {{ .Values.rollout.minReadySeconds }}
progressDeadlineSeconds: {{ .Values.rollout.progressDeadlineSeconds }}
revisionHistoryLimit: {{ .Values.rollout.revisionHistoryLimit }}
{{- end }}

{{/* 3.10 노드마다 1개씩. 인자: dict "root" $ "name" 앱이름
     4.6 spread.zone: true(EKS)면 가용 영역마다도 1개씩 (반드시: DoNotSchedule) */}}
{{- define "iot.spread" -}}
{{- if .root.Values.spread.enabled }}
topologySpreadConstraints:
  {{- if .root.Values.spread.zone }}
  - topologyKey: topology.kubernetes.io/zone
    maxSkew: 1
    minDomains: {{ .root.Values.spread.zoneCount }}   # 노드가 한 영역에만 있어도 영역 2개로 센다 → 다른 영역에 노드를 만들게 한다
    whenUnsatisfiable: DoNotSchedule
    nodeTaintsPolicy: Honor
    matchLabelKeys: [pod-template-hash]
    labelSelector:
      matchLabels:
        app.kubernetes.io/name: {{ .name }}
  {{- end }}
  - topologyKey: kubernetes.io/hostname
    maxSkew: 1
    whenUnsatisfiable: DoNotSchedule
    nodeTaintsPolicy: Honor
    matchLabelKeys: [pod-template-hash]
    labelSelector:
      matchLabels:
        app.kubernetes.io/name: {{ .name }}
{{- end }}
{{- end }}

{{/* 3.11 전용 SA · 토큰 끔 + Pod 보안 */}}
{{- define "iot.podSecurity" -}}
serviceAccountName: {{ . }}
automountServiceAccountToken: false
securityContext:
  runAsNonRoot: true
  seccompProfile:
    type: RuntimeDefault
{{- end }}

{{/* 컨테이너 보안 (모든 컨테이너 같음) */}}
{{- define "iot.containerSecurity" -}}
securityContext:
  allowPrivilegeEscalation: false
  readOnlyRootFilesystem: true
  capabilities:
    drop: ["ALL"]
{{- end }}

{{/* 앱 키 Secret (step3만). 인자: dict "root" $ "secret" 이름 */}}
{{- define "iot.awsSecretRef" -}}
{{- if .root.Values.aws.useSecret -}}
- secretRef:
    name: {{ .secret }}
{{- end }}
{{- end }}

{{/* DynamoDB 시작 전 확인 init container (dashboard-api · sensor-worker, 3.6). 인자: dict "root" $ "app" 앱값 */}}
{{- define "iot.checkDynamodb" -}}
- name: check-dynamodb
  image: {{ include "iot.image" (dict "root" .root "image" .app.image) }}
  resources:
    {{- toYaml .app.resources | nindent 4 }}
  command:
    - python
    - -c
    - |
      import os, boto3
      table = boto3.resource("dynamodb").Table(os.environ.get("TABLE_PREFIX", "iot_") + "thresholds")
      item = table.get_item(Key={"sensor_type": "temp"}).get("Item")
      assert item, f"{table.name} 에 temp 항목이 없다 (3.5 seed 확인)"
      print(f"DynamoDB OK: {table.name} temp crit_high={item['crit_high']}", flush=True)
  envFrom:
    - configMapRef:
        name: iot-app-config
    {{- with include "iot.awsSecretRef" (dict "root" .root "secret" .app.secretName) }}{{ . | nindent 4 }}{{ end }}
  {{- include "iot.containerSecurity" . | nindent 2 }}
{{- end }}
