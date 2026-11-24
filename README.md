# iot-manifests
IoT 모니터링 앱의 **배포 상태**: Helm chart와 환경별 값. 이미지는 `iot-app` 레포에서 만들어 ECR에 올린다.

```txt
charts/iot-app/
├── Chart.yaml        appVersion = 앱 이미지 태그
├── values.yaml       기본값 = EC2 개발/테스트 클러스터 (ECR 주소 · 태그 · 롤링 · 분산 · Secret 키)
├── values-eks.yaml   EKS(운영)에서 다른 것만 (Pod Identity → Secret 끔, 입구 Envoy → ALB)
└── templates/
```

## 환경

| 환경 | 하는 일 | 값 |
| --- | --- | --- |
| WSL Docker (로컬 개발) | 이미지 빌드 → ECR push (`iot-app/infra/step4/ecr/push-images.sh`) | - |
| EC2 kubeadm (개발/테스트) | ECR 이미지로 배포 · 검증 (`iot-app/infra/step4/deploy/helm-upgrade.sh`) | `values.yaml` |
| EKS (운영) | 같은 이미지 · 같은 chart로 서비스 (`iot-app/infra/step4/eks/deploy.sh`, ALB 허용 IP는 `--set-json`) | `values.yaml` + `values-eks.yaml` |

## 배포 규칙
1. 이미지 태그는 git 커밋 앞 7자리 (`latest` 금지, ECR은 덮어쓰기 금지)
2. 새 이미지: `iot-app`에서 push → 이 레포 `values.yaml`의 `image.tag` · `verify.tag`와 `Chart.yaml`의 `appVersion`을 같은 태그로 → 커밋 · push → EC2에서 배포 · 검증
3. 배포는 `helm upgrade`로만 한다 (Argo CD는 쓰지 않는다). `kubectl apply`로 chart 리소스를 직접 고치지 않는다
4. chart 밖 (kubectl로 직접): 네임스페이스 `iot`, Secret · ConfigMap `iot-aws`, PVC `verify-results`, GatewayClass `eg`(EC2) · `eks`(EKS), StorageClass `ebs`(EKS)

이름 규칙: https://github.com/goungbast251/iot-infra/blob/main/docs/naming.md
