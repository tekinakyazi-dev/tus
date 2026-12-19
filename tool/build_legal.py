"""lib/social/terms.dart içindeki metinlerden docs/index.html üretir (mağaza gizlilik/hesap silme sayfası)."""
import html, pathlib, re
root = pathlib.Path(__file__).resolve().parent.parent
src = (root / 'lib/social/terms.dart').read_text()
ver = re.search(r'kTermsVersion = (\d+)', src).group(1)
sec_re = re.compile(r"TermsSection\(\s*'((?:[^'\\]|\\.)*)',\s*((?:'(?:[^'\\]|\\.)*'\s*)+),?\s*\)", re.S)
def unq(s): return s.replace("\\'", "'").replace('\\n', '\n')
def sections(block):
    out = []
    for m in sec_re.finditer(block):
        body = ''.join(unq(x) for x in re.findall(r"'((?:[^'\\]|\\.)*)'", m.group(2)))
        out.append((unq(m.group(1)), body))
    return out
terms = sections(src[src.index('termsSections'):src.index('privacyTitle')])
priv = sections(src[src.index('privacySections'):])
def render(secs):
    return ''.join(f'<h3>{html.escape(t)}</h3>' + ''.join(f'<p>{html.escape(p)}</p>' for p in b.split('\n\n')) for t, b in secs)
CONTACT = 'drtekinakyazi@gmail.com'
OWNER = 'Tekin AKYAZI'
page = f'''<!DOCTYPE html>
<html lang="tr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>TUS Defterim — Gizlilik, Koşullar ve Hesap Silme</title>
<meta name="claude:search" content="TUS Defterim uygulamasının gizlilik politikası, kullanım koşulları ve hesap silme sayfası. Uygulama mağazalarının istediği yasal metinleri ve hesabın nasıl silineceğini tek sayfada, mor başlıklı sade kartlarla gösterir.">
<style>
:root{{color-scheme:light dark;--p:light-dark(#4A35E8,#A99FFF);--t:light-dark(#15122B,#F1EFFA);--m:light-dark(#5C5873,#B9B5CF);--b:light-dark(#E6E3F2,#2A2740);--bg:light-dark(#F6F5FB,#0E0C18);--c:light-dark(#fff,#17152A)}}
:root[data-theme=light]{{color-scheme:light}}:root[data-theme=dark]{{color-scheme:dark}}
*{{box-sizing:border-box}}body{{margin:0;font-family:system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;color:var(--t);background:var(--bg);line-height:1.6}}
header{{background:linear-gradient(135deg,#7062FF,#4A2FE0);color:#fff;padding:48px 20px 40px}}
.w{{max-width:760px;margin:0 auto}}header h1{{margin:0 0 6px;font-size:32px;letter-spacing:-.5px}}header p{{margin:0;opacity:.85}}
nav{{display:flex;gap:10px;flex-wrap:wrap;margin-top:20px}}nav a{{color:#fff;background:rgba(255,255,255,.18);padding:8px 14px;border-radius:99px;text-decoration:none;font-weight:600;font-size:14px}}
main{{padding:24px 20px 60px}}section{{background:var(--c);border:1px solid var(--b);border-radius:20px;padding:24px 26px;margin:0 0 20px}}
h2{{margin:0 0 4px;font-size:24px}}h3{{margin:22px 0 6px;font-size:17px}}p,li{{color:var(--m)}}.muted{{font-size:14px;color:var(--m)}}
ol li{{margin-bottom:6px}}a{{color:var(--p)}}
</style></head><body>
<header><div class="w"><h1>TUS Defterim</h1><p>Gizlilik politikası, kullanım koşulları ve hesap silme</p>
<nav><a href="#gizlilik">Gizlilik</a><a href="#kosullar">Kullanım koşulları</a><a href="#hesap-silme">Hesap silme</a></nav></div></header>
<main class="w">
<section id="gizlilik"><h2>Gizlilik Politikası ve Aydınlatma Metni</h2><p class="muted">Sürüm {ver} · Veri sorumlusu: {OWNER} · İletişim: {CONTACT}</p>{render(priv)}
</section>
<section id="kosullar"><h2>Kullanım Koşulları ve Telif Sorumluluğu Beyanı</h2><p class="muted">Sürüm {ver}</p>{render(terms)}</section>
<section id="hesap-silme"><h2>Hesabını ve verilerini silme</h2>
<p>Hesabını uygulamanın içinden, istediğin zaman silebilirsin:</p>
<ol><li>TUS Defterim'i aç ve <b>Profil</b> sekmesine gir.</li><li><b>Profili düzenle</b>'ye dokun.</li><li>En alttaki <b>Hesabı sil</b>'e dokun ve onayla.</li></ol>
<p><b>Silinenler:</b> profil bilgilerin, kullanıcı adın, profil fotoğrafın, paylaşımların ve fotoğrafları, yorumların, beğenilerin, kaydettiklerin, takip ilişkilerin, bildirimlerin, çalışma süresi kayıtların, seri ve rozetlerin, şikâyet ve engelleme kayıtların ve koşul onay kaydın. Silme işlemi hemen yapılır; ayrıca saklanan bir kopya tutulmaz.</p>
<p><b>Kanun gereği bir süre kalanlar:</b> paylaşım ve yorum eklediğin, değiştirdiğin ya da sildiğin anlara ait erişim kayıtları (hesap, tarih, saat, IP adresi, cihaz bilgisi; içeriğin kendisi değil) 5651 sayılı Kanun gereği oluştukları tarihten itibaren 2 yıl saklanır ve süre dolunca otomatik silinir.</p>
<p><b>Silinmeyenler:</b> telefonundaki defter (notlar, fotoğraflar, plan, tekrar geçmişi, kartlar, soru ve deneme kayıtları) zaten sunucuda değildir; uygulamayı kaldırdığında telefonundan silinir. Kendi aldığın yedek dosyaları ve telefonunun Google yedeği sende kalır; onları sen silersin.</p>
<p>Uygulamaya erişemiyorsan, hesabına kayıtlı e-posta adresinden <b>{CONTACT}</b> adresine "Hesap silme talebi" konulu bir e-posta gönder; talebin en geç 30 gün içinde yerine getirilir.</p></section>
<p class="muted">Son güncelleme: Aralık 2026</p>
</main></body></html>'''
(root / 'docs/index.html').write_text(page)
print('docs/index.html', len(page), 'karakter;', len(terms), 'koşul,', len(priv), 'gizlilik bölümü')
