/// Kullanım koşulları ve aydınlatma metni. Metin değişirse sürümü artır:
/// eski sürümü onaylamış kullanıcılardan yeniden onay istenir.
const kTermsVersion = 3;

class TermsSection {
  final String title;
  final String body;
  const TermsSection(this.title, this.body);
}

const termsTitle = 'Kullanım Koşulları ve Telif Sorumluluğu Beyanı';

const termsSections = <TermsSection>[
  TermsSection(
    '1. Hizmet',
    'TUS Defterim, kullanıcıların kendi çalışma notlarını tutmasına ve isterlerse bu notları takipçileriyle '
        'paylaşmasına imkân veren bir uygulamadır. Defterine eklediğin notlar ve fotoğraflar yalnızca senin '
        'telefonunda saklanır. Bir içerik ancak sen "Paylaş" dediğinde sunucuya yüklenir.',
  ),
  TermsSection(
    '2. Paylaşılan içeriğin sorumluluğu',
    'Paylaştığın her türlü yazı, fotoğraf, tablo ve görselin tüm hukuki ve cezai sorumluluğu sana aittir. '
        'Uygulama, kullanıcıların paylaştığı içerikleri önceden kontrol etmez, düzenlemez ve sahiplenmez; '
        'yalnızca paylaşım için yer sağlar.',
  ),
  TermsSection(
    '3. Telif hakları',
    'TUS kitapları, soru bankaları, ders notları, yayınevi ve kurs materyalleri ile bunlardan alınan sayfa, '
        'tablo, şema ve görseller ilgili yayıncının ya da yazarın fikri mülkiyetidir. Bu içerikleri hak sahibinin '
        'izni olmadan paylaşmamayı kabul edersin.\n\n'
        'Telifli içerikleri kendi çalışman için defterinde tutabilirsin; bunlar telefonunda kalır ve kimseyle '
        'paylaşılmaz. Bu tür kayıtları "Sadece bende kalsın" olarak işaretlersen paylaşım ekranında hiç görünmez.\n\n'
        'Paylaşım yalnızca kendi hazırladığın özetler, kendi el yazın, kendi çizdiğin tablolar ya da paylaşma '
        'iznin olan içerikler için yapılmalıdır. Telif hakkını ihlal eden paylaşımlardan doğabilecek her türlü '
        'talep, tazminat ve yaptırımdan paylaşımı yapan kullanıcı sorumludur.',
  ),
  TermsSection(
    '4. Bildirim ve kaldırma',
    'Bir paylaşımın hakkını ihlal ettiğini düşünen herkes paylaşımdaki "Bildir" seçeneğini kullanabilir. '
        'Birden fazla bildirim alan paylaşımlar incelenene kadar otomatik olarak gizlenir. Hak sahiplerinden '
        'gelen başvurular üzerine ilgili içerik kaldırılabilir ve tekrarlayan ihlallerde hesap kapatılabilir.',
  ),
  TermsSection(
    '5. Davranış kuralları',
    'Hakaret, taciz, nefret söylemi, başkasının kişisel verilerini ya da hasta bilgisi içeren görüntüleri '
        'paylaşmak, reklam ve spam yapmak yasaktır. Rahatsız olduğun bir kullanıcıyı profilinden ya da paylaşımından '
        'engelleyebilirsin; engellediğin kişi seni bulamaz ve içeriklerinizi birbiriniz göremezsiniz. Hasta mahremiyetine dikkat et: hasta adı, yüzü, dosya '
        'numarası gibi bilgiler içeren fotoğraf paylaşma.',
  ),
  TermsSection(
    '6. Hesap',
    'Kullanıcı adın benzersizdir ve başkasını taklit edecek şekilde seçilemez. Hesabını dilediğin zaman '
        'Profil › Profili düzenle › Hesabı sil adımlarıyla silebilirsin; bu durumda sunucudaki paylaşım, yorum, '
        'beğeni ve takip bilgilerin kalıcı olarak silinir. Kanunen tutulması gereken erişim kayıtları (tarih, '
        'saat, IP adresi) ise 2 yıl dolunca silinir.',
  ),
  TermsSection(
    '7. Değişiklikler',
    'Bu koşullar güncellenebilir. Önemli bir değişiklikte, sosyal özellikleri kullanmaya devam etmeden önce '
        'yeni metni onaylaman istenir.',
  ),
  TermsSection(
    '8. Yaş sınırı',
    'TUS Defterim tıp fakültesi öğrencileri, mezunları ve TUS adayları için hazırlanmıştır. Hesap '
        'açıp sosyal özellikleri kullanabilmen için 18 yaşını doldurmuş olman gerekir.',
  ),
  TermsSection(
    '9. ÖSYM ile ilişki',
    'TUS Defterim bağımsız bir çalışma aracıdır. ÖSYM ya da herhangi bir kamu kurumu, yayınevi veya kurs '
        'ile bağlantısı yoktur. Sınav tarihleri ve resmî duyurular için ÖSYM\'nin kendi kaynaklarını takip et.',
  ),
  TermsSection(
    '10. İletişim',
    'Koşullarla, telif başvurularıyla ya da hesabınla ilgili her konuda drtekinakyazi@gmail.com adresine '
        'yazabilirsin.',
  ),
];

const privacyTitle = 'Kişisel Verilerin Korunması Aydınlatma Metni';

const privacySections = <TermsSection>[
  TermsSection(
    'Veri sorumlusu',
    'Bu metin, 6698 sayılı Kişisel Verilerin Korunması Kanunu (KVKK) kapsamında hazırlanmıştır. Veri '
        'sorumlusu Tekin AKYAZI\'dır. İletişim: drtekinakyazi@gmail.com',
  ),
  TermsSection(
    'Hangi veriler işlenir?',
    'Hesap bilgileri: e-posta adresin ve kullanıcı adın. İsteğe bağlı olarak adın, okulun/dönemin, '
        'fakülten, profil fotoğrafın ve hakkında yazın.\n\nPaylaşım ve etkileşim bilgileri: paylaşımların ve '
        'fotoğrafları, yorumların, beğenilerin, kaydettiğin paylaşımlar, takip ilişkilerin, uygulama içi '
        'bildirimlerin, gün serin ve rozetlerin. Bir davet koduyla katıldıysan seni davet eden '
        'kullanıcı.\n\nÇalışma bilgileri: "çalışma süremi göster" açıksa günlük toplam çalışma süren. '
        'Kronometre çalışırken hangi derse çalıştığın ve başlama saatin; "çalışma süremi göster" açıksa bunu '
        'yalnızca onaylı takipçilerin "Şu an çalışıyor" bölümünde görür, kronometre durunca '
        'silinir.\n\nGüvenlik bilgileri: şikâyet ettiğin paylaşımlar ve şikâyet nedenin, engellediğin '
        'kullanıcılar. Giriş sırasında hizmet sağlayıcımızın sunucuları güvenlik amacıyla bağlantı kayıtları '
        '(IP adresi gibi) tutar.\n\nErişim kayıtları: bir paylaşım ya da yorum eklediğinde, değiştirdiğinde '
        'veya sildiğinde; bunu hangi hesabın, hangi tarih ve saatte, hangi IP adresinden ve hangi cihaz '
        'bilgisiyle (tarayıcı/uygulama sürümü) yaptığı kaydedilir. İçeriğin kendisi bu kayda yazılmaz. Bu '
        'kayıtları uygulamada kimse göremez; yalnızca yasal bir talep ya da kötüye kullanım incelemesi '
        'olduğunda açılır.',
  ),
  TermsSection(
    'Hangi veriler işlenmez?',
    'Defterine eklediğin ama paylaşmadığın notlar ve fotoğraflar, planların, tekrar geçmişin, bilgi '
        'kartların, soru ve deneme kayıtların, tahmini puanların ve günün soruları yalnızca telefonunda kalır; '
        'sunucuya gönderilmez. Uygulamada reklam, analitik ya da konum takibi yoktur.\n\n'
        'Yedekle ve geri yükle ile oluşturduğun yedek dosyası sana aittir; nereye kaydedeceğine ya da kime '
        'göndereceğine sen karar verirsin. Telefonunun Google yedeği açıksa Android, defter dosyanı (fotoğraflar '
        'hariç) senin Google hesabına yedekler; bu yedek Google\'ın kendi koşullarına tabidir ve bize ulaşmaz. '
        'İstemezsen telefonunun Ayarlar › Google › Yedekleme bölümünden kapatabilirsin.',
  ),
  TermsSection(
    'Neden ve hangi hukuki sebeple işlenir?',
    'Hesabının oluşturulması, paylaşımlarının yalnızca izin verdiğin kişilere gösterilmesi, takip, '
        'bildirim ve çalışma sıralaması özelliklerinin çalışması için; bu veriler kullanım koşullarını kabul '
        'ederek kurduğumuz sözleşmenin kurulması ve ifası için gereklidir (KVKK m.5/2-c).\n\nHesap güvenliği, '
        'şikâyetlerin incelenmesi, engelleme ve kötüye kullanımın önlenmesi için; bu işleme veri sorumlusunun '
        'meşru menfaatine dayanır (KVKK m.5/2-f).\n\nHukuka aykırı içeriklerle ilgili yasal yükümlülüklerin '
        'yerine getirilmesi ve yetkili mercilerin talepleri için (KVKK m.5/2-ç). Erişim kayıtları, 5651 sayılı '
        'Kanun\'un yer sağlayıcılara getirdiği trafik bilgisi saklama yükümlülüğü için tutulur (KVKK m.5/2-a '
        've m.5/2-ç).',
  ),
  TermsSection(
    'Nerede saklanır, kimlere aktarılır?',
    'Veriler, hizmet sağlayıcımız Supabase\'in Avrupa Birliği (Frankfurt, Almanya) bölgesindeki '
        'sunucularında saklanır; bu nedenle verilerin yurt dışına aktarılmış olur. Bağlantılar şifrelidir '
        '(HTTPS).\n\nVerilerin reklam amacıyla kullanılmaz, satılmaz ve üçüncü kişilerle paylaşılmaz. '
        'Yalnızca kanunen zorunlu olduğunda yetkili kamu kurum ve kuruluşlarına verilebilir.',
  ),
  TermsSection(
    'Ne kadar saklanır?',
    'Verilerin hesabın açık kaldığı sürece saklanır. Hesabını sildiğinde sunucudaki tüm verilerin hemen '
        've kalıcı olarak silinir. Bir paylaşımı sildiğinde o paylaşıma ait fotoğraf, yorum, beğeni ve '
        'şikâyet kayıtları da silinir.\n\nTek istisna erişim kayıtlarıdır: kanun gereği her kayıt oluştuğu '
        'tarihten itibaren 2 yıl saklanır, hesabını silsen de bu süre dolmadan silinmez. Süresi dolan kayıtlar '
        'her gün otomatik olarak silinir.',
  ),
  TermsSection(
    'Hakların',
    'KVKK m.11 uyarınca verilerinin işlenip işlenmediğini öğrenme, işlenmişse bilgi isteme, işlenme '
        'amacını ve amacına uygun kullanılıp kullanılmadığını öğrenme, aktarıldığı kişileri bilme, eksik ya '
        'da yanlışsa düzeltilmesini, silinmesini isteme, bu işlemlerin aktarıldığı kişilere bildirilmesini '
        'isteme, otomatik analiz sonucu aleyhine bir sonuç çıkmasına itiraz etme ve kanuna aykırı işleme '
        'nedeniyle zarara uğrarsan zararının giderilmesini isteme hakların vardır.\n\nProfil bilgilerini '
        'uygulamadan düzenleyebilir, hesabını uygulama içinden silebilirsin. Diğer taleplerin için kayıtlı '
        'e-posta adresinden drtekinakyazi@gmail.com adresine yazabilirsin; talebin en geç 30 gün içinde '
        'ücretsiz olarak sonuçlandırılır. Yanıttan memnun kalmazsan Kişisel Verileri Koruma Kurulu\'na '
        'şikâyette bulunabilirsin.',
  ),
];
