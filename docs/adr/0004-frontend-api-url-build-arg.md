---
status: accepted
---

# Frontend API URL, çalışma zamanında değil build zamanında gömülür

Stub client her yerde `fetch("http://localhost:5050/...")`'u sabitlemişti — her iki servisin özel bir küme IP alanını paylaştığı minikube'de zararsızdı, ama frontend gerçek bir public IP'de çalışınca kırıldı (`terraform/k8s-gcp`, frontend ve backend'i iki ayrı `LoadBalancer` Service olarak açıyor, bkz. ADR-0003): Chrome'un Private Network Access politikası, public bir adresten sunulan bir sayfanın `localhost`/loopback adresine fetch atmasını bloklar, bu yüzden canlı siteye giren gerçek bir tarayıcı her API çağrısında `Failed to fetch` alır — sunucu-sunucu curl kontrolleri (smoke testler) sorunsuz geçse bile.

Dört client dosyasında `process.env.REACT_APP_API_URL`'i okuyarak düzeltildi (yoksa `http://localhost:5050`'e düşer — local/minikube/docker-compose davranışı değişmedi), ve bunu bir `REACT_APP_API_URL` build arg'ı üzerinden Docker build zamanında gömerek (Create React App, `process.env.REACT_APP_*`'i build zamanında satır içi yapar, `serve` ile sunulan statik bir SPA için çalışma zamanı env enjeksiyonu yok). `ci.yml`, sadece `mern-client` build'i için `--build-arg REACT_APP_API_URL=${{ vars.BACKEND_URL }}` geçiyor; `BACKEND_URL`, backend LoadBalancer'ın external IP'sini tutan düz (secret olmayan) bir GitHub Actions repo değişkeni.

## Sonuçlar

- Backend Service silinip yeni bir external IP ile yeniden oluşturulursa `BACKEND_URL` güncellenmeli (ve frontend imajı `ci.yml` üzerinden yeniden build edilmeli) — GCP normalde Service güncellemeleri/pod rollout'ları boyunca aynı IP'yi korur, sadece Service silindiğinde yeniden atar.
- Bu bir build-time gömme, çalışma zamanı konfigürasyonu değil: sadece `BACKEND_URL`'i değiştirmek, `ci.yml` yeniden çalışıp yeni bir imaj üretene kadar hiçbir şey yapmaz.
- Split-LoadBalancer yaklaşımı (ADR-0003) daha sonra çalışan tek-IP bir Ingress veya Gateway ile değiştirilirse, bu build-arg mekanizmasının tamamı gereksiz hale gelir — frontend bunun yerine relative bir `fetch("/api/...")` path'ine dönebilir.
