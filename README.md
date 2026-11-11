# iot-manifests
Argo CD가 감시하는 배포 상태

## 배포 규칙 (CI 전후 동일)
1. 이미지 태그는 git 커밋 SHA (latest 금지)
2. 배포는 이 레포의 overlays/aws 태그 수정 → push → Argo CD 반영 (kubectl apply 직접 금지)
3. 빌드/푸시는 iot-app/scripts/build-push.sh (지금은 수동, 나중에 Jenkins가 호출)

이름 규칙: https://github.com/goungbast251/iot-infra/blob/main/docs/naming.md
