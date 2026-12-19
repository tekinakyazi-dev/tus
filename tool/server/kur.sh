#!/usr/bin/env bash
# TUS Defterim sunucu kurulumu
#
# Türkiye'deki bir Ubuntu 22.04/24.04 sunucusunda root olarak çalıştır:
#   curl -fsSL https://raw.githubusercontent.com/tekinakyazi-dev/tus/main/tool/server/kur.sh -o kur.sh && sudo bash kur.sh
#
# Yaptıkları:
#   - Docker'ı kurar, Supabase'i (sabit sürüm) /opt/tus-sunucu içine kurar
#   - Bütün şifreleri ve anahtarları bu sunucunun içinde üretir; hiçbiri dışarı gönderilmez
#   - Ücretsiz HTTPS adresi (IP'den üretilen sslip.io adresi) ve sertifika alır
#   - Veritabanı şemasını (tablolar, güvenlik kuralları, 5651 kayıtları) kurar
#   - Güvenlik duvarını açar (yalnızca SSH, 80, 443) ve her gece yedek alır
# Sonunda yalnızca sunucu adresini ve uygulamanın herkese açık anahtarını gösterir.
#
# Kendi alan adın varsa önce A kaydını bu sunucuya yönlendir, sonra:
#   sudo TUS_ALAN_ADI=api.ornek.com bash kur.sh
set -euo pipefail

main() {

SB_REF="self-hosted/v0.8.6"
SCHEMA_URL="https://raw.githubusercontent.com/tekinakyazi-dev/tus/main/tool/supabase/schema"
SCHEMA_FILES="01_social_core.sql 02_social_counters_notifications.sql 03_social_security.sql 04_social_rpc_storage.sql 05_terms_and_reports.sql 06_blocks.sql 07_growth_features.sql 08_faculty_options.sql 09_activity_log_5651.sql"
DIR=/opt/tus-sunucu
YEDEK=/opt/tus-yedek

adim() { printf '\n\033[1;35m==> %s\033[0m\n' "$*"; }
hata() { printf '\n\033[1;31mHATA: %s\033[0m\n' "$*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || hata "Bu komutu root olarak çalıştır (başına sudo ekle)."
. /etc/os-release
[ "${ID:-}" = ubuntu ] || echo "Uyarı: Bu betik Ubuntu için yazıldı, $PRETTY_NAME üzerinde denenmedi."
mem=$(awk '/MemTotal/{print int($2/1024)}' /proc/meminfo)
[ "$mem" -ge 3500 ] || hata "En az 4 GB RAM gerekli, bu sunucuda $mem MB var."

adim "1/7 Gerekli paketler kuruluyor"
export DEBIAN_FRONTEND=noninteractive
apt-get update -y -q
apt-get install -y -q ca-certificates curl git openssl ufw unattended-upgrades >/dev/null
if ! command -v docker >/dev/null 2>&1; then
  curl -fsSL https://get.docker.com | sh >/dev/null
fi
systemctl enable --now docker >/dev/null
if ! swapon --show | grep -q .; then
  fallocate -l 2G /swapfile && chmod 600 /swapfile && mkswap /swapfile >/dev/null && swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

IP=$(curl -4 -fsS https://api.ipify.org || true)
[ -n "$IP" ] || hata "Sunucunun IPv4 adresi bulunamadı."
DOMAIN="${TUS_ALAN_ADI:-$(echo "$IP" | tr . -).sslip.io}"

adim "2/7 Supabase dosyaları hazırlanıyor ($SB_REF)"
if [ ! -f "$DIR/.env" ]; then
  tmp=$(mktemp -d)
  git clone -q --depth 1 --branch "$SB_REF" https://github.com/supabase/supabase "$tmp/sb"
  mkdir -p "$DIR"
  cp -rf "$tmp/sb/docker/." "$DIR"
  rm -rf "$tmp"
  cd "$DIR"
  cp .env.example .env
  printf 'ref=%s\n' "$SB_REF" > .supabase-version

  adim "3/7 Şifreler ve anahtarlar bu sunucuda üretiliyor"
  sh utils/generate-keys.sh --update-env >/dev/null
  sh utils/add-new-auth-keys.sh --update-env >/dev/null
  rm -f .env.old
  setenv() {
    if grep -q "^$1=" .env; then sed -i "s|^$1=.*|$1=$2|" .env; else echo "$1=$2" >> .env; fi
  }
  setenv DASHBOARD_PASSWORD "tus$(openssl rand -hex 16)"
  setenv SUPABASE_PUBLIC_URL "https://$DOMAIN"
  setenv API_EXTERNAL_URL "https://$DOMAIN/auth/v1"
  setenv SITE_URL "https://$DOMAIN"
  setenv PROXY_DOMAIN "$DOMAIN"
  setenv ENABLE_EMAIL_SIGNUP true
  setenv ENABLE_EMAIL_AUTOCONFIRM true
  setenv ENABLE_PHONE_SIGNUP false
  setenv ENABLE_ANONYMOUS_USERS false
  chmod 600 .env
  # Veritabanı portları dışarıya kapalı: yalnızca sunucunun içinden erişilir.
  sed -i -E \
    -e 's#^([[:space:]]*- )\$\{POSTGRES_PORT\}:5432#\1127.0.0.1:${POSTGRES_PORT}:5432#' \
    -e 's#^([[:space:]]*- )\$\{POOLER_PROXY_PORT_TRANSACTION\}:6543#\1127.0.0.1:${POOLER_PROXY_PORT_TRANSACTION}:6543#' \
    docker-compose.yml
  sh run.sh config add caddy >/dev/null
else
  cd "$DIR"
  echo "Zaten kurulu, mevcut ayarlar korunuyor."
  DOMAIN=$(grep '^PROXY_DOMAIN=' .env | cut -d= -f2-)
fi

adim "4/7 Güvenlik duvarı ayarlanıyor"
for p in $(ss -Htlnp 2>/dev/null | awk '/sshd/{n=split($4,a,":"); print a[n]}' | sort -u) 22; do
  ufw allow "$p/tcp" >/dev/null
done
ufw allow 80/tcp >/dev/null
ufw allow 443/tcp >/dev/null
ufw --force enable >/dev/null

adim "5/7 Servisler indiriliyor ve başlatılıyor (birkaç dakika sürebilir)"
sh run.sh start </dev/null

adim "6/7 Veritabanı şeması kuruluyor"
PW=$(grep '^POSTGRES_PASSWORD=' .env | cut -d= -f2-)
psql_db() { docker exec -i -e PGPASSWORD="$PW" supabase-db psql -q -v ON_ERROR_STOP=1 -h 127.0.0.1 -U supabase_admin -d postgres "$@"; }
for i in $(seq 1 60); do
  psql_db -c "select 1 from storage.buckets limit 1" </dev/null >/dev/null 2>&1 && break
  sleep 5
done
if [ ! -f "$DIR/.sema_kuruldu" ]; then
  for f in $SCHEMA_FILES; do
    echo "  $f"
    curl -fsSL "$SCHEMA_URL/$f" | psql_db
  done
  psql_db -c "notify pgrst, 'reload schema';" </dev/null >/dev/null
  touch "$DIR/.sema_kuruldu"
else
  echo "Şema daha önce kurulmuş, atlanıyor."
fi

adim "7/7 Gece yedeği ayarlanıyor"
mkdir -p "$YEDEK" && chmod 700 "$YEDEK"
cat > /etc/cron.daily/tus-yedek <<EOF
#!/bin/sh
# Her gece veritabanının sıkıştırılmış kopyası; son 14 gün tutulur.
cd $DIR || exit 1
PW=\$(grep '^POSTGRES_PASSWORD=' .env | cut -d= -f2-)
docker exec -e PGPASSWORD="\$PW" supabase-db pg_dump -h 127.0.0.1 -U supabase_admin -d postgres -Fc > $YEDEK/tus-\$(date +%F).dump
find $YEDEK -name 'tus-*.dump' -mtime +14 -delete
# 5651 kayıtlarının 2 yılda silinmesi (pg_cron çalışmasa bile)
docker exec -i -e PGPASSWORD="\$PW" supabase-db psql -q -h 127.0.0.1 -U supabase_admin -d postgres -c "delete from public.activity_log where created_at < now() - interval '2 years'"
EOF
chmod 700 /etc/cron.daily/tus-yedek

printf 'HTTPS sertifikası bekleniyor'
kod=000
for i in $(seq 1 30); do
  kod=$(curl -s -o /dev/null -w '%{http_code}' "https://$DOMAIN/auth/v1/health" || true)
  [ "$kod" = 200 ] || [ "$kod" = 401 ] && break
  printf '.'; sleep 5
done
echo

KEY=$(grep '^SUPABASE_PUBLISHABLE_KEY=' .env | cut -d= -f2-)
printf '\n\033[1;32mKurulum bitti.\033[0m\n\n'
echo "Bu iki satırı Claude'a gönder (ikisi de gizli değil):"
echo "  Sunucu adresi: https://$DOMAIN"
echo "  Uygulama anahtarı: $KEY"
if [ "$kod" != 200 ] && [ "$kod" != 401 ]; then
  echo
  echo "Not: HTTPS henüz yanıt vermedi (kod $kod). Birkaç dakika sonra bu komutu tekrar çalıştırabilirsin, ayarlar korunur."
fi
echo
echo "Yönetim paneli: https://$DOMAIN  (kullanıcı adı: supabase)"
echo "Panel şifresini görmek için:  grep DASHBOARD_PASSWORD $DIR/.env"
echo "Bu şifreyi ve $DIR/.env dosyasını kimseyle paylaşma."
}

main "$@"
