# 🖥️ Linux System Monitoring

![Ubuntu](https://img.shields.io/badge/Ubuntu-E95420?style=flat-square&logo=ubuntu&logoColor=white)
![AWS EC2](https://img.shields.io/badge/AWS_EC2-FF9900?style=flat-square&logo=amazonec2&logoColor=white)
![Bash](https://img.shields.io/badge/Bash-4EAA25?style=flat-square&logo=gnubash&logoColor=white)
![UFW](https://img.shields.io/badge/UFW-Firewall-blue?style=flat-square)

> **여러 사용자가 함께 쓰는 Ubuntu 서버에서 역할별 접근 권한과 네트워크 보안을 설정하고, Bash 스크립트로 서비스 점검과 로그 관리를 자동화했습니다.**

AWS EC2 한 대에 `agent-app`을 배포했습니다. 운영·개발·테스트 계정이 각자 필요한 파일에만 접근하도록 권한을 나누고, AWS 보안 그룹과 UFW로 SSH 관리용 포트와 앱 서비스용 포트의 접근을 제어했습니다.

운영자가 매번 서버에 접속하지 않아도 앱 실행 당시의 서버 상태를 확인할 수 있도록 `cron`으로 매분 `monitor.sh`를 실행합니다. TCP 15034에서 연결을 기다리는 프로세스가 `agent-app`인지 확인한 뒤, 해당 프로세스의 PID와 서버 전체의 CPU·메모리 사용률, 루트 파일시스템 사용률을 `monitor.log`에 기록합니다. 로그는 파일당 10 MiB, 최대 10개까지 보관합니다.

---

## 📌 핵심 결과 요약

- **자동화 검증 완료:** 수동 개입 없이 `23:55 ~ 23:58`까지 매분 정상 로그가 누적됨을 확인
- **다층 보안 적용:** AWS 보안 그룹 + 호스트 UFW 이중 방화벽 및 SSH 포트 변경(`20022`), `root` 로그인 차단
- **최소 권한 격리:** 역할별 그룹(`agent-common`, `agent-core`)과 ACL을 분리해 테스트 계정의 키·로그 접근 차단

| 점검 영역                | 적용 내용                                                                      |
| ------------------------ | ------------------------------------------------------------------------------ |
| **원격 접속 / 방화벽**   | SSH `TCP 20022`, `PermitRootLogin no`, UFW 기본 거부 (`20022`, `15034`만 허용) |
| **권한 / ACL**           | 3개 계정이 `upload_files` 공유, 운영·개발 계정만 `api_keys` 및 로그 경로 접근  |
| **모니터링 스크립트**    | PID·포트 불일치 시 즉시 종료(`exit 1`), 자원 임계치 초과 시 경고 출력 후 기록  |
| **로그 로테이션 / Cron** | 10MiB 초과 시 로테이션(최대 10개 유지), `agent-admin` crontab 매분 실행        |

---

## 🏗️ 아키텍처 & 개발 환경

- **Infra:** AWS EC2 (ap-southeast-2, Sydney) / Ubuntu Linux (`x86_64`, vCPU 2)
- **Client:** Windows PowerShell (OpenSSH)
- **Timezone:** 서버 기본 `UTC` / 모니터링 로그 `KST (Asia/Seoul)`

```mermaid
flowchart TB
    PC["노트북 · SSH 클라이언트"] -->|TCP 20022| SG
    subgraph VPC["AWS VPC · 퍼블릭 서브넷"]
        SG["EC2 보안 그룹"]
        subgraph EC2["Ubuntu 서버"]
            FW["UFW"] -->|20022| SSH["SSH 서버"]
            FW -->|15034| APP["Agent 앱"]
            CR["cron · agent-admin"] -->|매분| MON["monitor.sh"]
            MON -.->|프로세스와 소켓 조회| APP
            MON -->|점검 통과| LOG["monitor.log"]
        end
        SG --> FW
    end
```
