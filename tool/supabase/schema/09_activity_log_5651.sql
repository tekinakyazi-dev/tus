-- 5651 erişim kaydı: paylaşım ve yorum ekleme/değiştirme/silme anlarında
-- hesap, tarih-saat, IP ve cihaz bilgisi tutulur. İçerik yazılmaz.
-- İstemciler (anon, authenticated) bu tabloyu okuyamaz. Kayıtlar 2 yıl sonra silinir.
-- Supabase'e 2026-12-19'da "activity_log_5651" migration'ı olarak uygulandı.
create table if not exists public.activity_log (
  id bigserial primary key,
  user_id uuid,
  action text not null,
  target_id uuid,
  ip text,
  user_agent text,
  created_at timestamptz not null default now()
);
create index if not exists activity_log_created_idx on public.activity_log (created_at);
create index if not exists activity_log_user_idx on public.activity_log (user_id);
alter table public.activity_log enable row level security;
revoke all on public.activity_log from anon, authenticated;
revoke all on sequence public.activity_log_id_seq from anon, authenticated;

create or replace function public.log_activity()
returns trigger language plpgsql security definer set search_path to ''
as $$
declare
  h json;
  ip text;
  ua text;
  rec record;
  act text;
begin
  begin
    h := nullif(current_setting('request.headers', true), '')::json;
  exception when others then h := null;
  end;
  if h is not null then
    ip := coalesce(h->>'cf-connecting-ip', split_part(h->>'x-forwarded-for', ',', 1), h->>'x-real-ip');
    ua := left(h->>'user-agent', 300);
  end if;
  if tg_op = 'DELETE' then rec := old; else rec := new; end if;
  act := tg_table_name || '_' || lower(tg_op);
  insert into public.activity_log (user_id, action, target_id, ip, user_agent)
  values (coalesce(auth.uid(), rec.user_id), act, rec.id, nullif(trim(ip), ''), ua);
  return null;
end $$;
revoke all on function public.log_activity() from public, anon, authenticated;

drop trigger if exists posts_log_activity on public.posts;
create trigger posts_log_activity after insert or update of body, images, topic_title, subject_id or delete on public.posts
  for each row execute function public.log_activity();
drop trigger if exists comments_log_activity on public.comments;
create trigger comments_log_activity after insert or update of body or delete on public.comments
  for each row execute function public.log_activity();

do $$
begin
  create extension if not exists pg_cron;
  perform cron.schedule('activity_log_2y_cleanup', '17 3 * * *',
    'delete from public.activity_log where created_at < now() - interval ''2 years''');
exception when others then
  raise warning 'pg_cron kurulamadı, 2 yıllık temizlik sunucudaki günlük görevle yapılacak: %', sqlerrm;
end $$;

-- Yasal talepte kayıtları görmek için (Supabase SQL editöründen, yönetici olarak):
-- select * from public.activity_log where user_id = '<kullanıcı id>' order by created_at desc;
