/// Kullanım koşulları ve aydınlatma metni. Metin değişirse sürümü artır:
/// eski sürümü onaylamış kullanıcılardan yeniden onay istenir.
const kTermsVersion = 1;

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
        'beğeni ve takip bilgilerin kalıcı olarak silinir.',
  ),
  TermsSection(
    '7. Değişiklikler',
    'Bu koşullar güncellenebilir. Önemli bir değişiklikte, sosyal özellikleri kullanmaya devam etmeden önce '
        'yeni metni onaylaman istenir.',
  ),
];

const privacyTitle = 'Kişisel Verilerin Korunması Aydınlatma Metni';

const privacySections = <TermsSection>[
  TermsSection(
    'Hangi veriler işlenir?',
    'Hesap oluşturduğunda e-posta adresin, kullanıcı adın, isteğe bağlı olarak adın, okulun/dönemin, profil '
        'fotoğrafın ve hakkında yazın; uygulamayı kullandıkça paylaşımların, yorumların, beğenilerin, takip '
        'ilişkilerin ve "çalışma süremi göster" açıksa günlük toplam çalışma süren işlenir.',
  ),
  TermsSection(
    'Hangi veriler işlenmez?',
    'Defterine eklediğin ama paylaşmadığın notlar ve fotoğraflar, planların ve tekrar geçmişin yalnızca '
        'telefonunda kalır; sunucuya gönderilmez.',
  ),
  TermsSection(
    'Neden işlenir?',
    'Hesabının oluşturulması ve güvenliği, paylaşımlarının yalnızca izin verdiğin kişilere gösterilmesi, '
        'takip ve bildirim özelliklerinin çalışması ve çalışma sıralamasının hazırlanması için.',
  ),
  TermsSection(
    'Nerede saklanır?',
    'Veriler, hizmet sağlayıcımız Supabase\'in Avrupa Birliği (Frankfurt) bölgesindeki sunucularında saklanır. '
        'Bu nedenle verilerin yurt dışına aktarılmış olur.',
  ),
  TermsSection(
    'Hakların',
    'Verilerine erişme, düzeltme ve silinmesini isteme hakkın vardır. Profil bilgilerini uygulamadan '
        'düzenleyebilir, hesabını sildiğinde tüm sunucu verilerinin silinmesini sağlayabilirsin.',
  ),
];
