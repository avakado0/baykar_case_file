---
status: accepted
---

# Atlas yerine GKE üzerinde self-hosted MongoDB

ADR-0001, bulut yolu için MongoDB Atlas'ı (M0 ücretsiz tier) seçmişti; gerekçe uygulamanın `ATLAS_URI` env değişkeni adının orijinal amaçlanan mimariyi işaret etmesi ve Autopilot'tan stateful bir workload'ı kaldırmasıydı. Pratikte, kullanılabilir tek Atlas organizasyonu, $0 bekleyen fatura olsa bile Public API'sini devre dışı bırakan bir ödeme-gecikmesi bayrağıyla kilitliydi (`PUBLIC_API_DISABLED_DELINQUENT_ORG`, HTTP 402) — teslim tarihinden önce kalan birkaç saatte UI üzerinden çözülemedi, ve deploy ortasında yeni bir Atlas hesabı/organizasyonu oluşturmak, kaldırdığından daha fazla dış bağımlılık riski ekliyordu.

MongoDB'yi GKE kümesi içinde self-host etmeye geri döndük (`terraform/k8s-gcp/mongo.tf`): `terraform/local/mongo.tf` ile aynı Deployment + PersistentVolumeClaim + Service şekli, minikube'nin `standard` storage class'ı yerine GKE'nin `standard-rwo`'su ile. Bu, `mongodbatlas` Terraform provider'ını, Atlas ile ilgili Secret Manager secret'ını, ve her Atlas-özel değişkeni kaldırıyor — deploy yolunda bir dış hesap ve API bağımlılığı daha az.

## Sonuçlar

- Küme artık tamamen stateless değil; bir Mongo pod'u bir PVC taşıyor. Kabul edilebilir bir trade-off, çünkü GKE Autopilot her halükârda pod başına aynı şekilde faturalandırıyor, ve seanslar arası silme faturalandırmayı hâlâ durduruyor (PVC/PersistentDisk maliyeti küçük ve `terraform destroy`'da da yok ediliyor).
- Bulut yolu için `mongo_uri` artık düz bir `mongodb://mongo:27017` string'i (bir secret değil — sadece küme içi bir DNS adı), bu yüzden Secret Manager'dan çekilmek yerine doğrudan modüle geçiliyor. Secret Manager şimdi sadece webhook URL'ini tutuyor.
- Atlas ileride yeniden ele alınırsa (örn. temiz bir organizasyon kullanılabilir olursa), yeniden getirmek `atlas.tf`'i, `mongodbatlas` provider bloğunu, ve burada kaldırılan Atlas Secret Manager bağlantısını geri getirmek anlamına gelir — kaldırılan şekil için bu ADR çevresindeki git geçmişine bakın.
