# Baykar DevOps Case: K8s Dağıtımı (Yerel + Bulut)

**Repo**: https://github.com/avakado0/baykar_case_file

MERN CRUD uygulaması ve Python ETL scriptinin, Terraform kullanılarak Kubernetes'e production tarzı dağıtımı. Proje iki fazda ilerledi:

- **Faz 1 (yerel)** — minikube üzerinde tam uçtan uca dağıtım: Dockerize edilmiş MERN app + Python ETL, Terraform ile provizyonlanan K8s kaynakları, nginx Ingress, webhook uyarılı saatlik ETL CronJob. Stub'ın kendi acceptance kriterlerini karşılıyor. Detay: `_plans/FINISHED_01_local-k8s-implementation.md`.
- **Faz 2 (bulut)** — Faz 1'in üzerine gerçek bulut ortamı (GCP/GKE Autopilot) + otomatik CI/CD (GitHub Actions) + self-hosted MongoDB + GCP Secret Manager eklendi. Brief'in asıl gerektirdiği bulut dağıtımı ve CI/CD boru hattı gereksinimlerini karşılıyor (Faz 1 tek başına stub'ın kendi kriterlerini karşılıyordu, ama gerçek case brief'i daha fazlasını istiyor). Detay: `_plans/02_cloud-cicd-implementation.md`.

Aşağıdaki mimari, dağıtım adımları ve doğrulama checklist'i her iki fazı da kapsıyor; ilerleyen bölümler hangi fazın parçası olduğunu belirtiyor.

## Mimari Genel Bakış

```
┌──────────────────────────────────────────────────────────┐
│           nginx Ingress Controller                        │
│   (minikube addons enable ingress)                       │
│                                                          │
│   GET / → React Frontend                                │
│   GET /record, /api, /healthcheck → Express Backend    │
└──────────────────────────────────────────────────────────┘
                ↓                            ↓
         ┌──────────────┐            ┌─────────────────┐
         │   Frontend   │            │   Backend       │
         │   (React)    │            │   (Express)     │
         │   Port 3000  │            │   Port 5050     │
         │ 2x Replicas  │            │   2x Replicas   │
         │  Deployment  │            │   Deployment    │
         └──────────────┘            └─────────────────┘
                                             ↓
                                    ┌──────────────────┐
                                    │    MongoDB       │
                                    │   Port 27017     │
                                    │  1x Deployment   │
                                    │  PersistentVol   │
                                    └──────────────────┘

ETL CronJob: Saatlik zamanlanmış (0 * * * *)
  ├─ Kubernetes Pod içinde çalışır
  ├─ GitHub API'den veri çeker
  └─ Hata durumunda webhook ile uyarı verir (Discord/Slack)
```

## Ekran Görüntüleri

### Bulut (GKE, gerçek public IP'ler — aşağıdaki Faz 2'ye bakın)

**API Durumu — adres çubuğunda gerçek LoadBalancer IP'si görünür, tarayıcı tarafından backend'in kendi IP'sinden canlı olarak çekildi:**

![Bulut API Durumu](screenshots/health_check_live.png)

**Kayıt Listesi — self-hosted MongoDB'den canlı olarak render edilen CRUD verisi, port-forward veya workaround gerekmeden:**

![Bulut Kayıt Listesi](screenshots/records_list.png)

**Kayıt Oluşturma formu — canlı frontend'den:**

![Bulut Kayıt Oluştur](screenshots/create_new_record_live.png)

**Cloud Monitoring Dashboard — GKE Autopilot'un yerleşik izlemesi (CPU/bellek kullanımı, pod uyarı olayları, container hata logları), brief'in izleme gereksinimini karşılar, ekstra Terraform veya kurulum gerekmeden:**

![Cloud Monitoring](screenshots/cloud-monitoring.png)

### Yerel (minikube, Faz 1)

**Frontend — API Durumu sayfası (minikube üzerinde nginx Ingress ile sunulur):**

![Frontend](screenshots/frontend.png)

**Kayıt Listesi — MongoDB'den canlı olarak render edilen CRUD verisi:**

![Kayıt Listesi](screenshots/record-list.png)

**Kayıt Oluşturma formu:**

![Kayıt Oluştur](screenshots/create-record.png)

**Küme durumu (`kubectl get all,pvc,cronjob`):**

```
$ cat screenshots/kubectl-state.txt
```

## Kabul Kriterleri (Brief)

✅ MERN Uygulaması:
- [x] MongoDB bağlı
- [x] Tüm endpoint'ler çalışıyor (GET, POST, PATCH, DELETE)
- [x] Tüm sayfalar işlevsel (React client yükleniyor)

✅ Python ETL:
- [x] K8s CronJob üzerinden her 1 saatte bir çalışıyor
- [x] Hata durumunda webhook ile uyarı

## Dağıtım Adımları

### Ön Koşullar

```bash
# Gerekli araçları kur
brew install minikube kubectl terraform

# Sürümleri doğrula
minikube version
kubectl version --client
terraform version
```

### 1. minikube'u başlat

```bash
minikube start --driver=docker
eval $(minikube docker-env)
minikube addons enable ingress
```

### 2. Docker imajlarını minikube'a build et

```bash
cd terraform/local

# İmajları doğrudan minikube'un Docker daemon'ına build et
docker build -t mern-backend ../../mern-project/server -f ../../mern-project/server/Dockerfile
docker build -t mern-client ../../mern-project/client -f ../../mern-project/client/Dockerfile
docker build -t etl-script ../../python-project -f ../../python-project/Dockerfile

# İmajları doğrula
docker images | grep -E "mern|etl"
```

### 3. Terraform ile dağıt

```bash
cd terraform/local

# Terraform'u başlat
terraform init

# Planı gözden geçir
terraform plan

# Konfigürasyonu uygula
terraform apply

# Kaynakları doğrula
kubectl get all
kubectl get pvc
kubectl get ingress
```

### 4. Uygulamaya erişim

```bash
# Ingress IP'sini al
INGRESS_IP=$(minikube ip)

# Tarayıcı veya curl ile erişim
curl http://$INGRESS_IP/              # Frontend
curl http://$INGRESS_IP/record        # CRUD API
curl http://$INGRESS_IP/healthcheck   # Health check
```

### 5. CRUD işlemlerini test et

```bash
# Oluştur
curl -X POST http://$INGRESS_IP/record \
  -H "Content-Type: application/json" \
  -d '{"name":"Alice","position":"Engineer","level":"Senior"}'

# Tümünü oku
curl http://$INGRESS_IP/record

# Birini oku (ID'yi değiştirin)
curl http://$INGRESS_IP/record/<id>

# Güncelle
curl -X PATCH http://$INGRESS_IP/record/<id> \
  -H "Content-Type: application/json" \
  -d '{"name":"Bob","position":"Manager","level":"Lead"}'

# Sil
curl -X DELETE http://$INGRESS_IP/record/<id>
```

### 6. ETL CronJob'ı test et

```bash
# Manuel olarak bir çalıştırma tetikle
kubectl create job --from=cronjob/etl-cronjob manual-etl-test

# Logları görüntüle
kubectl logs job/manual-etl-test
kubectl logs -f job/manual-etl-test

# CronJob zamanlamasını kontrol et
kubectl get cronjob etl-cronjob
kubectl describe cronjob etl-cronjob

# Webhook uyarısını test et (geçici olarak zorla hata ver)
# 1. ETL.py'yi sıfır olmayan exit kodu döndürecek şekilde düzenle
# 2. Job'ı manuel tetikle
# 3. Webhook, Discord/Slack'e POST atmalı
```

### 7. Smoke testlerini çalıştır

```bash
./scripts/smoke-test.sh

# Opsiyonel: özel bir Ingress IP belirt
./scripts/smoke-test.sh 192.168.1.100
```

## Temel Teknik Kararlar

| Karar | Gerekçe |
|----------|-----------|
| **minikube** | Yerel geliştirme için `kind` yerine seçildi: bulut maliyeti yok, daha basit kurulum |
| **Terraform** | Kubernetes orkestrasyonu için Helm yerine seçildi: açık kaynak kontrolü, templating katmanı yok |
| **imagePullPolicy: Never** | İmajlar minikube daemon'ına build ediliyor, daha hızlı iterasyon |
| **PersistentVolumeClaim** | Tek Mongo replikası için StatefulSet yerine seçildi: yeterli ve yerelde daha basit |
| **nginx Ingress** | Standart K8s ingress, tek giriş noktasından routing |
| **Webhook ile uyarı** | Minimal altyapı, Prometheus/Loki/Grafana yığını yok |
| **CronJob** (harici zamanlayıcı değil) | Native Kubernetes, dahili retry + geçmiş kaydı |

## Zorluklar & Çözümler

### Zorluk 1: Docker Compose'da MongoDB Kimlik Doğrulaması
**Problem**: docker-compose root kimlik bilgileriyle kimlik doğrulamaya çalışıyordu ama bağlantı string'i auth bilgisi içermiyordu.
**Çözüm**: Yerel geliştirme için `--noauth` bayrağıyla auth devre dışı bırakıldı (`mongod --noauth`). Production'da uygun auth kullanılır.

### Zorluk 2: minikube'da Image Pull Policy
**Problem**: Kubernetes imajları registry'den çekmeye çalışıyordu ama imajlar yerelde build edilmişti.
**Çözüm**: Deployment'larda `imagePullPolicy: Never` ayarlandı, imajlara isimle referans verildi (örn. `mern-backend`).

### Zorluk 3: Çok Aşamalı Frontend Build
**Problem**: React build çıktısının sunulması gerekiyor; final imaj build bağımlılıklarını içerirse konteyner şişer.
**Çözüm**: Çok aşamalı Dockerfile: 1. aşama `npm run build` çalıştırır, 2. aşama build çıktısını kopyalar ve `serve` ile sunar.

### Zorluk 4: Servisler Arası Bağımlılıklar
**Problem**: Backend, Mongo'nun hazır olmasına bağımlı; frontend backend'e bağımlı.
**Çözüm**: K8s liveness/readiness probe'ları kullanıldı; deployment sırası için Terraform `depends_on`.

### Zorluk 5: Pod Yeniden Başlatmalarında Kalıcı Veri
**Problem**: Pod yeniden başlatılırsa MongoDB verisi kayboluyordu.
**Çözüm**: PersistentVolumeClaim, Mongo konteynerinde `/data/db`'yi mount ediyor; veri pod yaşam döngüsünden bağımsız kalıcı.

### Zorluk 6: ETL Hata Uyarısının Konteynere Bağlanması
**Problem**: `alert-webhook.sh` bağımsız bir script olarak vardı ama ETL konteynerinde hata durumunda onu gerçekten çağıran hiçbir şey yoktu — CronJob doğrudan `python ETL.py` çalıştırıyordu.
**Çözüm**: `python-project/entrypoint.sh`, konteynerin `CMD`'si olarak eklendi: `ETL.py`'yi çalıştırır, stdout/stderr ve exit kodunu yakalar, sıfır olmayan exit'te job adı, durum ve son ~1.5KB logla `alert-webhook.sh`'i çağırır. `WEBHOOK_URL`, bir Terraform değişkeni üzerinden CronJob'ın pod env'ine enjekte edilir. Ayrıca bir shebang hatasıyla karşılaşıldı — `alert-webhook.sh` `#!/bin/bash` idi ama `python:3.11-alpine` base imajında bash yok, sadece `sh` var; script'te bash'e özgü hiçbir şey olmadığı için `#!/bin/sh`'e geçildi.

**Uçtan uca doğrulandı**: `ETL.py` kasıtlı olarak bozuldu (404 dönen bir endpoint'e yönlendirilip `raise_for_status()` eklendi), imaj yeniden build edildi, `kubectl create job --from=cronjob/etl-cronjob` çalıştırıldı ve pod'un traceback'inin yakalanıp bir test webhook'una ([webhook.site](https://webhook.site) üzerinden) Discord formatlı bir embed olarak POST edildiği doğrulandı — istek doğru job adı, zaman damgası ve log parçasıyla ulaştı. Planlanmamış bir bonus olarak, gerçek saatlik zamanlanmış CronJob çalışması da bu pencerede tetiklendi ve aynı uyarıyı otomatik olarak ateşledi, bu da yolun manuel tetikleme olmadan uçtan uca çalıştığını kanıtladı. Ardından `ETL.py` eski haline döndürüldü ve imaj yeniden build edilerek başarı yolunun sessiz kaldığı (exit 0'da uyarı yok) doğrulandı.

### Faz 2 Zorlukları (Bulut)

Faz 2, gerçek bulut altyapısına geçince ortaya çıkan, minikube'de hiç görülmemiş beş gerçek sorunla karşılaştı:

**Zorluk 7: MongoDB Atlas Organizasyonunun Ödeme Gecikmesi Kilidi**
**Problem**: Plan MongoDB Atlas (M0 free tier) kullanmayı öngörüyordu, ama kullanılabilir tek Atlas organizasyonu, $0 bekleyen fatura olsa bile Public API'yi devre dışı bırakan bir ödeme-gecikmesi bayrağıyla kilitliydi (`PUBLIC_API_DISABLED_DELINQUENT_ORG`, HTTP 402).
**Çözüm**: Kalan teslim süresinde MongoDB desteğiyle çözülmesi riskli görüldü; Atlas tamamen bırakıldı, MongoDB `terraform/k8s-gcp/mongo.tf` ile GKE üzerinde self-hosted olarak çalıştırıldı (`terraform/local/mongo.tf` ile aynı Deployment+PVC+Service şekli, GKE'nin `standard-rwo` storage class'ı ile).

**Zorluk 8: GCE Ingress Hiçbir Şey Provizyonlamadı**
**Problem**: `terraform apply` başarıyla tamamlanıyordu ama `Ingress` nesnesi 10+ dakika boyunca hiçbir event almadı; kümede "gce" adında bir `IngressClass` hiç kayıtlı değildi ve GCP'de backend-service/url-map hiç oluşmadı.
**Çözüm**: Kök neden netleşmedi (bu GKE sürümünün varsayılan L7 yolunu Gateway API'ye kaydırmış olması muhtemel), ama zaman kısıtı yüzünden daha fazla araştırılmadı. `frontend` ve `backend` doğrudan `type: LoadBalancer` Service olarak açıldı — GCP cloud-controller-manager'ın temel, Ingress-GCE eklentisine bağımlı olmayan davranışı. Trade-off: tek IP + path routing yerine iki ayrı external IP (frontend `:3000`, backend `:5050`).

**Zorluk 9: Frontend'in Sabitlenmiş `localhost:5050` Fetch'i Gerçek Tarayıcıda Kırıldı**
**Problem**: Stub client tüm fetch çağrılarında `http://localhost:5050` kullanıyordu — minikube'de zararsızdı, ama frontend gerçek bir public IP'den sunulunca Chrome'un Private Network Access politikası, public bir sayfanın loopback adresine fetch atmasını blokladı. `curl` tabanlı smoke testler (sunucu-sunucu) sorunsuz geçiyordu, ama gerçek bir tarayıcıda her API çağrısı "Failed to fetch" veriyordu.
**Çözüm**: 4 client dosyası `process.env.REACT_APP_API_URL`'i okuyacak şekilde güncellendi (yoksa `localhost:5050`'e düşer, yerel davranış değişmedi); backend'in LoadBalancer IP'si `ci.yml`'de bir Docker build-arg olarak build zamanında gömülüyor. Gerekçe: `docs/adr/0004-frontend-api-url-build-arg.md`.

**Zorluk 10: `deploy.yml`'de Eksik `gke-gcloud-auth-plugin`**
**Problem**: "LoadBalancer IP'sini bekle" adımı, IP'ler gerçekte atanmış ve erişilebilir olsa bile tutarlı şekilde zaman aşımına uğruyordu. `terraform apply` başarıyla tamamlanıyordu çünkü kubernetes provider token'ı doğrudan API server'a geçiyordu, ama sonraki çıplak `kubectl` çağrıları, kurulu olmayan bir exec plugin'e bağımlı kimlik doğrulaması üzerinden sessizce başarısız oluyordu.
**Çözüm**: `setup-gcloud` adımına `install_components: gke-gcloud-auth-plugin` eklendi, job seviyesinde `USE_GKE_GCLOUD_AUTH_PLUGIN=True` env'i eklendi. Düzeltme sonrası `deploy.yml` 2m23s'de tamamen yeşil geçti (kendi smoke-test kapısı dahil).

**Zorluk 11: K8s Secret'ta Çift Base64 Encoding**
**Problem**: Backend, `ATLAS_URI`'yi `secretKeyRef` ile enjekte edilen bir Secret'tan okuyunca `MongoParseError: Invalid scheme` ile CrashLoopBackOff'a giriyordu — bu path Faz 1'de hiç test edilmemişti (env değeri o zaman doğrudan plaintext geçiliyordu).
**Çözüm**: `kubernetes_secret` kaynağının `data` alanı, Terraform provider tarafından gönderilmeden önce zaten base64'e çevriliyor; `secrets.tf`'te ayrıca `base64encode()` çağırmak değeri iki kez encode ediyordu. Çağrı kaldırıldı.

## İzleme & Loglar

### Pod loglarını görüntüle
```bash
# Backend logları
kubectl logs -f deployment/backend

# Frontend logları
kubectl logs -f deployment/frontend

# MongoDB logları
kubectl logs -f deployment/mongo

# CronJob logları
kubectl logs -f job/etl-cronjob-<job-id>
```

### Yerel test için port-forward
```bash
# Backend'e doğrudan erişim
kubectl port-forward svc/backend 5050:5050

# Mongo'ya doğrudan erişim
kubectl port-forward svc/mongo 27017:27017

# Ardından: curl localhost:5050/healthcheck
```

### Kaynak kullanımını kontrol et
```bash
kubectl top nodes
kubectl top pods
```

## Faz 2: Bulut Dağıtımı (GCP) + CI/CD

Brief, gerçek bir bulut ortamına dağıtım ile otomatik bir build/test/deploy boru hattı istiyor. Yukarıdaki Faz 1, uygulama seviyesindeki kabul kriterlerini yerelde karşılıyor; bu faz brief'in bulut, CI/CD, ölçekleme ve izleme gereksinimlerini karşılıyor. Tam gerekçe: `_plans/02_cloud-cicd-implementation.md`, `docs/adr/0001-phase2-cloud-architecture.md`, `docs/adr/0002-self-hosted-mongo-on-gke.md`.

### 🔴 Canlı Demo (kapatıldı)

Değerlendirme penceresi boyunca aşağıdaki adresler gerçek GKE Autopilot kümesinde canlı ve erişilebildi (ekran görüntüleri yukarıda bu adreslerin adres çubuğunda görünür şekilde alındı). İnceleme tamamlandıktan sonra maliyeti durdurmak için `terraform destroy` ile kapatıldı — adresler artık yanıt vermiyor:

- ~~Frontend: http://34.53.254.50:3000~~
- ~~Backend API / Health check: http://207.175.21.137:5050/healthcheck~~

Yeniden canlandırmak için "Tek Seferlik Bulut Kurulumu" ve "Deploy tetikleyicisi" adımlarını tekrar çalıştırmak yeterli — altyapı tamamen Terraform ile tanımlı, elle yapılan hiçbir adım yok.

### Mimari

```
GitHub Actions (ci.yml)          GitHub Actions (deploy.yml)
  backend/frontend/etl build →     yalnızca workflow_dispatch
  Artifact Registry'ye push        terraform apply terraform/k8s-gcp
  (auth: Workload Identity          → GKE Autopilot cluster
   Federation, keyless)             → frontend + backend LoadBalancer
                                       Service olarak, her biri kendi
                                       external IP'siyle (GCE Ingress
                                       bu GKE sürümünde provision
                                       olmadı — bkz. ADR-0003)
                                     → HPA: backend + frontend
                                       (min 1 / max 3 / %70 CPU)
                                     → Webhook secret'ı apply anında
                                       GCP Secret Manager'dan çekilir
                                            ↓
                                     MongoDB (GKE kümesi içinde
                                     self-hosted Deployment + PVC —
                                     önce Atlas denendi, bkz. ADR-0002)
```

### Terraform Yapısı

| Dizin | Amaç |
|---|---|
| `terraform/local/` | minikube yolu, Faz 1'den değişmedi |
| `terraform/modules/mern-app/` | Backend/Frontend Deployment+Service, Ingress, ETL CronJob, HPA — local ve cloud tarafından paylaşılır, tanımlar birbirinden ayrışamaz |
| `terraform/infra-gcp/` | Bulut kaynakları: GKE Autopilot, Artifact Registry, Workload Identity Federation, Secret Manager (webhook URL) |
| `terraform/k8s-gcp/` | `modules/mern-app`'i bulut değerleriyle çağırır (Artifact Registry imajları, Ingress yerine LoadBalancer Service'ler, Secret Manager kaynaklı webhook env) + self-hosted `mongo.tf` |

### Tek Seferlik Bulut Kurulumu (manuel, seyrek)

```bash
cd terraform/infra-gcp
cp terraform.tfvars.example terraform.tfvars   # GCP project ID, github_repo, webhook URL'i doldurun
terraform init
terraform plan
terraform apply
terraform output   # artifact_registry_repo_url, secret ID'ler, WIF provider, SA email'i kopyalayın
```

Çıktıları repo'nun GitHub Actions **Variables**'ına kopyalayın (Settings → Secrets and variables → Actions → Variables): `GCP_WIF_PROVIDER`, `GCP_SERVICE_ACCOUNT`, `GCP_PROJECT_ID`, `GCP_REGION`, `ARTIFACT_REGISTRY_REPO`, `GKE_CLUSTER_NAME`.

### CI/CD Boru Hattı

- **`.github/workflows/ci.yml`** — main'e her push'ta: backend, frontend ve ETL imajlarını build eder. Stub uygulamanın hiç unit testi olmadığından (Faz 1 kararı: stub mantığı değiştirilmedi), başarısız bir `docker build` test kapısı görevi görür. Başarılı olursa, üç imajı da keyless Workload Identity Federation ile Artifact Registry'ye push eder.
- **`.github/workflows/deploy.yml`** — **yalnızca manuel tetiklenir** (`workflow_dispatch`), her push'ta değil. `terraform/k8s-gcp`'ye karşı `terraform apply` çalıştırır, frontend ve backend `LoadBalancer` Service'lerinin her birinin external IP almasını bekler (GCE Ingress bu GKE sürümünde provision olmadı — bkz. `docs/adr/0003-loadbalancer-services-not-ingress.md`), sonra post-deploy kapısı olarak her ikisine karşı `scripts/smoke-test.sh` çalıştırır. Bu kasıtlı bir maliyet kontrolü kararıdır, eksik bir otomasyon değil: GKE Autopilot sürekli faturalandırılır ve brief'in gereksinimi boru hattının build/test/deploy'u *otomatikleştirmesi* — her push'un canlı bir bulut deploy'u tetiklemesini şart koşmuyor. Boru hattı tetiklendiğinde deploy adımını tam olarak otomatikleştiriyor; sadece her commit'te değil, bilinçli olarak çağrılıyor.

### Ölçekleme

Backend ve frontend, `terraform/modules/mern-app/hpa.tf` üzerinden birer `HorizontalPodAutoscaler` taşıyor (min 1, max 3 replika, hedef %70 CPU), bu da brief'in orkestrasyon aracının ölçeklemeyi de yönetmesi gereksinimini karşılıyor — sadece deployment değil. GKE Autopilot, CPU `resource` metriğini native olarak destekler; yerelde bunun için `minikube addons enable metrics-server` gerekir.

```bash
kubectl get hpa
```

### İzleme

GKE Autopilot, varsayılan olarak Cloud Monitoring ve Cloud Logging'i etkinleştirir — ekstra Terraform veya kurulu bir yığın gerekmez. Bu, brief'in izleme gereksinimini karşılar (webhook tarafından zaten karşılanan uyarı gereksiniminden ayrı olarak). Aşağıdaki Cloud Monitoring dashboard ekran görüntüsüne bakın.

### Secret'lar

Uyarı webhook URL'i `terraform/infra-gcp` tarafından **GCP Secret Manager**'a yerleştirilir, ardından `terraform/k8s-gcp` apply anında bir `google_secret_manager_secret_version` data source üzerinden okunur — bulut için hiçbir zaman plaintext tfvar olarak yeniden girilmez. MongoDB küme içinde self-hosted (önce Atlas denendi — bkz. `docs/adr/0002-self-hosted-mongo-on-gke.md`), dolayısıyla bağlantı string'i sadece küme içi DNS adı `mongodb://mongo:27017`, bir secret değil.

## Doğrulama Checklist'i

### Faz 1 (yerel) — tamamlandı
- [x] `docker-compose up` → CRUD çalışıyor, Mongo bağlı, frontend yükleniyor
- [x] `minikube start` → küme hazır
- [x] `minikube addons enable ingress` → ingress controller çalışıyor
- [x] İmajlar build edildi: `docker images | grep -E "mern|etl"`
- [x] `terraform init` → provider başlatıldı
- [x] `terraform plan` → hata yok
- [x] `terraform apply` → kaynaklar oluşturuldu
- [x] `kubectl get all` → pod'lar çalışıyor, servisler oluşturuldu
- [x] Ingress IP erişilebilir → `curl http://$(minikube ip)/`
- [x] CRUD uçtan uca Ingress üzerinden çalışıyor
- [x] CronJob zamanlandı → `kubectl get cronjob`
- [x] Manuel CronJob tetikleme çalışıyor → `kubectl create job --from=cronjob/etl-cronjob test-run`
- [x] Hata durumunda webhook uyarısı ateşleniyor (webhook.site ile doğrulandı, bkz. Zorluk 6)
- [x] Smoke testleri geçiyor → `./scripts/smoke-test.sh`

### Faz 2 (bulut) — GCP'de canlı
- [x] `terraform -chdir=terraform/infra-gcp apply` → GKE, Artifact Registry, Secret Manager, WIF provision edildi
- [x] `main`'e push → `ci.yml` üç imajı da build edip push ediyor
- [x] `deploy.yml`'i manuel tetikle → `k8s-gcp` apply oluyor, frontend + backend LoadBalancer Service'lerinin her biri external IP alıyor
- [x] CRUD bu iki IP üzerinden uçtan uca çalışıyor (gerçek bir tarayıcıda doğrulandı, sadece curl değil — bkz. ADR-0004)
- [x] `kubectl get hpa` → backend + frontend HPA'ları aktif, gerçek CPU kullanımını raporluyor
- [x] ETL CronJob başarısı + zorla hata + webhook testi (Secret Manager kaynaklı URL) ikisi de geçti — uyarı POST'u webhook.site istek logu üzerinden doğrulandı
- [x] `scripts/smoke-test.sh <frontend-ip> <backend-ip>` → 7 kontrolün tümü geçiyor (hem manuel hem `deploy.yml`'in kendi post-deploy kapısı içinde)
- [x] Ekran görüntüleri çekildi (canlı uygulama)
- [x] Cloud Monitoring dashboard ekran görüntüsü
- [x] `k8s-gcp` ve `infra-gcp`'nin ikisinde de `terraform destroy` → temiz teardown, atıl faturalandırma kalmaz (7 kaynak destroy edildi, `gcloud container clusters list` ve `gcloud artifacts repositories list` boş döndü — doğrulandı)

## Temizlik

```bash
# Yerel
terraform -chdir=terraform/local destroy
minikube stop
minikube delete

# Bulut (seanslar arası faturalandırmayı durdurmak için)
terraform -chdir=terraform/k8s-gcp destroy
terraform -chdir=terraform/infra-gcp destroy
```

## Proje Yapısı

```
.
├── README.md                       # Bu dosya
├── CLAUDE.md                       # Claude Code talimatları
├── docker-compose.yml              # Yerel sanity check (K8s olmadan)
├── .gitignore                      # node_modules, terraform state, .env'i yok sayar
│
├── mern-project/
│   ├── client/                     # React frontend
│   │   ├── src/
│   │   ├── public/
│   │   ├── package.json
│   │   └── Dockerfile              # Çok aşamalı build
│   │
│   └── server/                     # Express backend
│       ├── server.mjs              # Giriş noktası (ES modules)
│       ├── routes/
│       │   ├── record.mjs          # CRUD endpoint'leri
│       │   └── healthcheck.mjs     # Health check
│       ├── db/
│       │   └── conn.mjs            # MongoDB bağlantısı
│       ├── package.json
│       └── Dockerfile              # Node 18 alpine
│
├── python-project/
│   ├── ETL.py                      # GitHub API'den veri çekme
│   ├── entrypoint.sh                # ETL.py'yi çalıştırır, sıfır olmayan exit'te alert-webhook.sh'i POST eder
│   ├── alert-webhook.sh            # scripts/alert-webhook.sh'in kopyası (Docker build context)
│   ├── requirements.txt            # requests kütüphanesi
│   └── Dockerfile                  # Python 3.11 alpine
│
├── terraform/
│   ├── local/                      # minikube yolu (Faz 1)
│   │   ├── main.tf, variables.tf, mongo.tf, app.tf
│   │   └── terraform.tfvars.example / terraform.tfvars (gitignored)
│   ├── modules/mern-app/           # Paylaşılan modül: Backend/Frontend/Ingress/CronJob/HPA
│   │   ├── backend.tf, frontend.tf, ingress.tf, etl-cronjob.tf, hpa.tf, secrets.tf
│   │   └── variables.tf, outputs.tf
│   ├── infra-gcp/                  # GKE Autopilot, Artifact Registry, WIF, Secret Manager (webhook)
│   │   └── *.tf, terraform.tfvars.example
│   └── k8s-gcp/                    # modules/mern-app'i bulut değerleriyle çağırır
│       └── *.tf, terraform.tfvars.example
│
├── .github/workflows/
│   ├── ci.yml                      # Build (=test kapısı) + Artifact Registry'ye push, main'e her push'ta
│   └── deploy.yml                  # workflow_dispatch: terraform apply k8s-gcp + smoke-test.sh
│
├── scripts/
│   ├── alert-webhook.sh            # Discord/Slack'e hata uyarısı POST eder
│   └── smoke-test.sh               # Endpoint sanity check + CronJob testi
│
├── screenshots/                     # Dağıtım kanıtı (frontend, kayıtlar, küme durumu)
│
├── docs/adr/                        # Mimari karar kayıtları
├── CONTEXT.md                       # Çözülmüş domain terimleri sözlüğü
│
└── _plans/
    ├── FINISHED_01_local-k8s-implementation.md  # Faz 1 stratejisi & kararları
    └── 02_cloud-cicd-implementation.md          # Faz 2 stratejisi & kararları
```

## Referanslar

- **Kubernetes**: https://kubernetes.io/docs/
- **minikube**: https://minikube.sigs.k8s.io/
- **Terraform Kubernetes Provider**: https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs
- **Express.js**: https://expressjs.com/
- **React**: https://react.dev/
- **MongoDB**: https://docs.mongodb.com/
