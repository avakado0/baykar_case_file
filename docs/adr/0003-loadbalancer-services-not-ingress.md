---
status: accepted
---

# GKE'de doğrudan LoadBalancer Service, GCE Ingress değil

ADR-0001, bulut erişimi için native GKE Ingress (`ingressClassName: gce`) üzerinden bir GCE HTTP(S) Load Balancer seçmişti — bare external IP, sadece HTTP, en az kurulum. Pratikte, bu kümenin GKE sürümünde, legacy Ingress-GCE controller hiçbir şey provizyonlamadı: "gce" adında bir `IngressClass` hiç kayıtlı olmadı, `Ingress` nesnesi 10+ dakika sonra sıfır event biriktirdi, ve `gcloud compute backend-services list` / `url-maps list` boyunca boş kaldı. Kök neden doğrulanmadı (muhtemelen bu GKE sürümü varsayılan L7 yolunu Gateway API'ye kaydırmış), ama daha fazla teşhis etmek bir teslim tarihine karşı zamana değmedi.

`terraform/k8s-gcp`, `frontend` ve `backend`'i doğrudan `type: LoadBalancer` Service olarak açacak şekilde değiştirildi (`terraform/modules/mern-app`, bunu local/minikube yolunu değiştirmeden desteklemek için `create_ingress`, `frontend_service_type`, `backend_service_type` değişkenlerini kazandı — local yol çalışan nginx Ingress'ini değişmeden koruyor). `LoadBalancer` Service'ler doğrudan GCP cloud-controller-manager tarafından ele alınıyor — Ingress-GCE eklentisinde ne değiştiyse ona bağımlı olmayan, çekirdek ve iyi test edilmiş bir Kubernetes cloud-provider entegrasyonu.

## Sonuçlar

- Bir yerine iki external IP: frontend `:3000`'de, backend `:5050`'de. Tek host path routing (`/api`, `/record`, `/healthcheck` aynı IP'de `/` ile) artık yok.
- `scripts/smoke-test.sh` artık bulut durumu için `<frontend-ip> <backend-ip>` alıyor (sıfır veya bir argümanla çağrıldığında tek-IP nginx-Ingress moduna düşer, local/minikube yolu etkilenmez).
- Her iki LoadBalancer Service kendi GCP Forwarding Rule + external IP'sini provizyonluyor — paylaşılan tek bir Ingress IP'sine göre küçük bir ek maliyet. Seanslar arası yıkılan, kısa ömürlü bir dağıtım için kabul edilebilir.
- Gateway API, klasik Ingress'in çalışmamasının gerçek nedeni çıkarsa, bir `Gateway`+`HTTPRoute`'a geçiş tek-IP path routing'i geri getirir — zaman kısıtı yüzünden burada denenmedi.
