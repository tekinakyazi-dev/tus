# TUS Defterim (Flutter)

TUS'a hazırlananlar için kişisel çalışma defteri. Her şey telefonda saklanır, internet gerekmez.

## Özellikler

**İstenenler**
- **12 ders, ana başlık ve alt başlıklar** — Temel (Anatomi, Histoloji ve Embriyoloji, Fizyoloji, Biyokimya, Mikrobiyoloji, Patoloji, Farmakoloji) ve Klinik (Dahiliye, Pediatri, Genel Cerrahi, Kadın Doğum, Küçük Stajlar). 77 ana başlık altında 853 alt başlık hazır gelir; her alt başlık not, fotoğraf ve tekrar tutulan bir konudur. Konular eklenebilir, adı değiştirilebilir, silinebilir.
- **Konu sayfası** — fotoğraf çek / galeriden çoklu seç / not yaz. Fotoğraflar tam ekran açılır, iki parmakla yakınlaştırılır, sağa-sola kaydırılır (çift dokun: yakınlaştırmayı sıfırla). Fotoğraflara açıklama eklenebilir, kayıtlar yukarı-aşağı taşınabilir.
- **Günlük plan** — haftalık şerit, tarih seçimi, görevi ders/konuya bağlama, süre, ilerleme çubuğu.
- **Kronometre** — günlük hedef halkası, derse göre süre kaydı, bugünkü oturumlar.
- **"Uzun süredir tekrar etmiyorsunuz" bildirimi** — açılırsa her gün seçilen saatte, en uzun süredir bakılmayan konudan hatırlatma gelir; bildirime dokununca o konu açılır.

**Eklenenler**
- **Aralıklı tekrar (spaced repetition)** — "Tekrar ettim" tuşu; aralık 1-2-4-7-15-30-60 gün diye uzar. Zayıf işaretli konular daha sık, iyi işaretliler daha seyrek gelir. Ana sayfada "bugün tekrar zamanı gelenler" kartı.
- **Zayıf / Orta / İyi** işaretleme ve **yıldızlama**; konu listesinde sıralama (en uzun süredir bakılmayan, zayıflar önce, yıldızlılar).
- **Arama** — konu adı, not ve fotoğraf açıklamalarında (Türkçe harflere duyarlı).
- **Pomodoro** — odak/mola süreleri ayarlanır, süre bitince uygulama kapalıyken de bildirim gelir.
- **Plana akıllı ekleme** — tekrar zamanı gelen konuları tek tuşla plana ekle; dünden kalan görevleri bugüne taşı; konuyu tekrar edince plandaki görev kendiliğinden işaretlenir.
- **Elle süre ekleme** (kütüphanede telefonsuz çalışılan süre için).
- **İstatistik** — gün serisi, son 7 gün grafiği, ders bazında süre ve kapsam yüzdesi, zayıf konular.
- **Sınav geri sayımı**, açık/koyu tema.
- **Soru takibi** — soru setleri (ders, doğru/yanlış/boş) ve denemeler; derslere göre son 30 günün doğru oranı, deneme netleri (net = doğru − yanlış ÷ 4) ve net grafiği. Soru kaydı olan gün seriye sayılır.
- **Yedekle ve geri yükle** — tüm defter (notlar, fotoğraflar, plan, süreler, soru kayıtları, kartlar, ayarlar) tek bir zip dosyasına yazılır; telefona kaydedilir ya da Drive/e-postayla paylaşılır. Yeni telefonda aynı dosyadan geri yüklenir. 30 günden uzun süredir yedek alınmadıysa ana sayfada hatırlatılır.

## Sosyal özellikler (Supabase)

Sunucu: Supabase projesi `tus-defterim` (eu-central-1). Defter telefonda kalır; sadece paylaşılanlar sunucuya gider.

- **Hesap:** e-posta + şifre, benzersiz kullanıcı adı (3-20 karakter, a-z 0-9 _ .), ad, okul/dönem, hakkında, profil fotoğrafı
- **Takip:** hesaplar varsayılan **gizli**; takip isteği gönderilir, karşı taraf onaylayınca paylaşımlar görünür. Herkese açık hesaplar istek beklemeden takip edilir. Takipçi çıkarma, isteği reddetme
- **Paylaşım:** bir konunun sayfasındaki paylaş düğmesiyle o konunun not/fotoğraflarından seç ya da yeni fotoğraf çek (en fazla 10)
- **Akış:** Takip ettiklerim / Keşfet (herkese açık hesaplar), sonsuz kaydırma, çift dokunarak beğeni
- **Beğeni, yorum, bildirimler:** takip isteği, kabul, beğeni ve yorum bildirimleri; okunmamış rozetleri
- **Defterime ekle:** başkasının paylaşımını kendi defterinde aynı ders/konuya kopyalar (internetsiz de durur)
- **Haftalık çalışma sıralaması:** sen + takip ettiklerin, son 7 gün (profilden gizlenebilir)
- **Hesabı sil:** tüm sunucu verisi silinir

Güvenlik veritabanı kurallarıyla (RLS) sağlanır: gizli hesabın paylaşımı, fotoğrafı, beğenisi ve yorumu yalnızca onaylı takipçilere görünür; sayaçlar istemciden değiştirilemez.

**Supabase panelinde önerilen ayar:** Authentication › Sign In / Providers › Email › *Confirm email* kapalı (yoksa her kayıtta onay e-postası gider; ücretsiz e-posta gönderimi saatte birkaç e-postayla sınırlı).

## Derleme

**GitHub'da (otomatik):** `main` dalına her gönderimde GitHub Actions APK derler. Telefonundan
deponun **Releases** sayfasına girip en son `app-release.apk` dosyasını indirip kurabilirsin
(Android "bilinmeyen kaynaklara izin ver" diye sorabilir).

**Kendi bilgisayarında:** Flutter 3.44+ gerekli.

```bash
flutter create . --org com.tusdefterim --project-name tus_defterim --platforms android,ios
python3 tool/ci_setup.py   # bildirim izinleri, desugaring, iOS izin metinleri
flutter run
```

iOS'ta uygulama açıkken de bildirim görünsün diye `ios/Runner/AppDelegate.swift` içinde
`didFinishLaunchingWithOptions`'a, `return`'den önce şunu ekle:

```swift
UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
```

## Dosya yapısı

```
lib/
  main.dart                 Uygulama, tema, alt menü
  models.dart               Ders, konu, not/fotoğraf, plan, oturum, ayar modelleri + tekrar algoritması
  store.dart                Tüm veri ve işlemler (JSON dosyası + fotoğraf klasörü)
  backup.dart               Yedek zip'i yazma / okuma (ayrı iş parçacığında)
  notifications.dart        Tekrar hatırlatmaları ve pomodoro bildirimi
  tus_data.dart             12 ders (eski konu adları da, veri taşıma için)
  tus_curriculum.dart       ana başlık / alt başlık listesi (tool/build_curriculum.py üretir)
  widgets.dart              Ortak yardımcılar
  screens/
    subjects_screen.dart    Ana sayfa: dersler, geri sayım, tekrar kartı
    topics_screen.dart      Bir dersin konuları
    topic_detail_screen.dart Konu sayfası, not editörü, tam ekran fotoğraf
    review_screen.dart      Tekrar zamanı gelenler / uzun süredir bakılmayanlar
    search_screen.dart      Arama
    plan_screen.dart        Günlük plan
    timer_screen.dart       Kronometre ve pomodoro
    stats_screen.dart       İstatistik
    questions_screen.dart   Soru ve deneme takibi
    backup_screen.dart      Yedekle ve geri yükle
    settings_screen.dart    Ayarlar
```

## Notlar

- Veriler `uygulama klasörü/tus_data.json`, fotoğraflar `tus_images/` içinde durur. Her sağlam açılışta `tus_data.json.son_iyi` kopyası alınır. Dosya bozulursa silinmez, `.bozuk_...` adıyla saklanır ve uygulama son sağlam kopyadan açılır (kullanıcıya haber verilir).
- Yedekten geri yüklemeden önce mevcut dosyanın `.ice_aktarma_oncesi_...` kopyası alınır; telefondaki fotoğraflar silinmez.
- Kamera açıkken Android uygulamayı kapatırsa, çekilen fotoğraf bir sonraki açılışta konusuna eklenir.
- Tekrar hatırlatmaları önümüzdeki 14 gün için kurulur (o gün tekrar zamanı gelen konu sayısı + en uzun süredir bakılmayan konu) ve uygulama her açıldığında / bir konu tekrar edildiğinde yenilenir.
- Android 14+'da "tam zamanlı alarm" izni kapalıysa pomodoro bildirimi birkaç dakika gecikebilir; Ayarlar › Uygulamalar › TUS Defterim › Alarmlar ve hatırlatıcılar'dan açılabilir.
