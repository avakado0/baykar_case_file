---
status: ADR-0002 tarafından değiştirildi (yalnızca Atlas kararı; aşağıdaki GKE Autopilot / WIF / manuel deploy kapısı kararları geçerliliğini koruyor)
---

# Faz 2 bulut mimarisi: GKE Autopilot, Atlas, keyless CI auth, paylaşımlı Terraform state yok

Faz 2, Faz 1'in yerel minikube kurulumunun üzerine gerçek bulut dağıtımı ve CI/CD eklemesi gerekiyordu; seanslar arasında bulut kaynaklarının faturalanmaya devam etmemesine güçlü bir öncelik verilen, zaman kısıtlı bir submission için. **GKE Autopilot**'u (pod başına faturalandırır, node-pool yönetimi yok — seanslar arasında workload'ları sıfıra ölçeklemek faturalandırmayı tamamen durdurur, GKE Standard'ın her zaman açık node pool'larından farklı olarak) GKE Standard veya EKS/AWS'ye tercih ettik. **MongoDB Atlas'ı (M0 ücretsiz tier)** kümede Mongo'yu self-host etmeye devam etmeye tercih ettik — uygulamanın kendi `ATLAS_URI` env değişkeni adı zaten bunun orijinal amaçlanan mimari olduğunu işaret ediyordu ve bu, aksi halde stateless olan bir Autopilot kümesinden stateful bir workload'ı kaldırıyor. CI, GCP'ye GitHub Secrets'ta uzun ömürlü bir service-account key değil, **Workload Identity Federation** üzerinden kimlik doğruluyor — keyless, brief'in güvenlik hususları satırını doğrudan karşılıyor ve rotate edilecek veya sızacak bir şey yok.

## Değerlendirilen seçenekler

- **`infra-gcp` ve `k8s-gcp` arasında `terraform_remote_state` ile Terraform state paylaşımı**: state yalnızca yerel olduğunda (varsayılan, GCS backend konfigüre edilmemiş) bir GitHub Actions runner'dan çalışmadığı keşfedildikten sonra reddedildi — runner'ın yalnızca geliştiricinin makinesinde var olan bir dosyaya erişimi yok. Bunun yerine, `k8s-gcp` gerek duyduğu bir avuç değeri (GKE cluster adı/konumu, Artifact Registry URL'i, Secret Manager secret ID'leri) düz Terraform değişkenleri olarak alıyor, `terraform output`'tan manuel olarak tfvars'a ve GitHub Actions repo değişkenlerine kopyalanıyor. Bir GCS remote backend bu manuel kopyalama adımını kaldırırdı ama bir bucket-provisioning ön koşulu ekler; bu ölçekte buna değmez.
- **`main`'e her push'ta `k8s-gcp`'yi otomatik deploy etmek**: gerçek deploy'u `workflow_dispatch`'in ardına gizlemek adına reddedildi. Brief, boru hattının build/test/deploy'u *otomatikleştirmesini* gerektiriyor, bir tıkla manuel tetikleme de bunu karşılıyor — her push'un canlı bir bulut deploy'u tetiklemesini gerektirmiyor. Her commit'te sürekli bulut faturalandırması, seanslar arası yıkılan bir proje için kabul edilebilir bir trade-off değildi.

## Sonuçlar

- `k8s-gcp` üzerinde yerelde veya CI üzerinden `terraform apply` çalıştıran herkesin `gke_cluster_name`, `gke_location` ve `artifact_registry_repo_url` için güncel değerlere sahip olması gerekir — `infra-gcp` farklı adlarla yeniden apply edilirse ve kopyalama tekrarlanmazsa bunlar sessizce eskir.
- Atlas ağ erişimi `0.0.0.0/0` (bkz. `terraform/infra-gcp/atlas.tf`) çünkü GKE Autopilot pod egress IP'leri statik/tahmin edilebilir değil. Bunu sıkılaştırmak (örn. rezerve statik IP'li Cloud NAT ile) belgelenmiş bir takip adımı, burada uygulanmadı.
