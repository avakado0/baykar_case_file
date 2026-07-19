# Baykar Case File

Bir MERN CRUD uygulaması ve bir Python ETL scriptini önce yerel olarak (minikube), sonra GCP'ye, CI/CD ile Kubernetes'e dağıtan portfolio çalışması. Bu glossary, her iki faz'ın planları ve Terraform yapısı boyunca kullanılan terimleri çözer.

## Terimler

**Faz (Phase)**:
Case brief'inin gereksinimlerinin, bağımsız olarak yürütülüp doğrulanan kapsamlı bir dilimi. Faz 1 = yerel minikube dağıtımı. Faz 2 = bulut (GCP) + CI/CD.
_Kaçın_: Milestone, sprint

**local path** / `terraform/local/`:
minikube'u hedefleyen Terraform kök konfigürasyonu: self-hosted Mongo, `imagePullPolicy: Never`, nginx Ingress. Faz 2'den değişmedi.
_Kaçın_: "orijinal terraform klasörü"

**cloud path**:
GCP'yi hedefleyen Terraform kökleri (`infra-gcp` + `k8s-gcp`) ve onları çalıştıran GitHub Actions workflow'ları. Mongo, GKE üzerinde self-hosted (bkz. [[0002-self-hosted-mongo-on-gke]]) — Atlas önce denendi, kilitli bir faturalandırma bloğu sonrası bırakıldı.
_Kaçın_: "GKE işleri"

**`modules/mern-app`**:
Backend/Frontend Deployment+Service, Ingress, ETL CronJob ve HPA'yı tanımlayan paylaşılan Terraform modülü. Hem local path hem cloud path onu farklı girdilerle (imaj referansları, pull policy, ingress class, secret değerleri) çağırır, böylece iki yol sessizce birbirinden ayrışamaz.
_Kaçın_: "terraform modülü" (yalnızca bir tane var, ama yine de kesin olun)

**`infra-gcp`**:
Nadiren değişen bulut altyapısını provizyonlayan Terraform kökü: GKE Autopilot kümesi, Artifact Registry, Workload Identity Federation, GCP Secret Manager secret'ı (webhook URL). Manuel olarak, seyrek uygulanır.
_Kaçın_: "GCP terraform'u"

**`k8s-gcp`**:
`modules/mern-app`'i çağırarak GKE üzerindeki gerçek uygulama workload'larını provizyonlayan Terraform kökü. Her manuel tetiklemede `deploy.yml` tarafından uygulanır. `infra-gcp`'nin en az bir kez uygulanmış olmasına bağımlıdır (çıktılarını `terraform_remote_state` üzerinden değil, düz değişkenler olarak okur — bkz. [[0001-phase2-cloud-architecture]]).
_Kaçın_: bunu `infra-gcp` ile karıştırmak — biri seyrek/manuel, diğeri tekrarlayan deploy hedefi

**deploy tetikleyicisi**:
`deploy.yml`'in (yani `k8s-gcp`'nin gerçek `terraform apply`'ının) çalışmasına sebep olan olay. **Manuel** (`workflow_dispatch`) olarak çözüldü — `ci.yml`'in **build tetikleyicisi**'nden ayrı, o `main`'e her push'ta otomatik.
_Kaçın_: ikisi için de "CI/CD tetikleyicisi" kullanmak — bunlar kasıtlı olarak farklı olaylar

## İlişkiler

- Bir **Faz**'ın `_plans/` içinde bir **plan**'ı vardır, bir grilling session ile kilitlenir, ve `CLAUDE.md`/`README.md`'de bir **Doğrulama Checklist'i** vardır
- **cloud path** ve **local path** ikisi de `modules/mern-app`'e bağımlıdır, ama birbirlerine hiç bağımlı değildir
- `k8s-gcp`, `infra-gcp`'nin çıktılarına bağımlıdır (Artifact Registry URL'i, Secret Manager secret ID'leri, GKE cluster adı/konumu), paylaşılan Terraform state üzerinden okunmaz, tfvars/GitHub Actions değişkenlerine manuel olarak kopyalanır

## Örnek diyalog

> **Geliştirici:** "`deploy.yml`, `ci.yml` gibi her push'ta çalışmalı mı?"
> **Domain uzmanı:** "Hayır — **build tetikleyicisi** otomatik, **deploy tetikleyicisi** manuel. GKE sürekli faturalandırıyor; her commit'te bir bulut deploy'u istemiyoruz."

## İşaretlenen belirsizlikler

- "the plan" plan-mode'un scratch dosyası ile checked-in `_plans/` kopyası arasında belirsizdi — çözüldü: `_plans/` kanonik olan (bkz. `CLAUDE.md` → Planning & Documentation).
