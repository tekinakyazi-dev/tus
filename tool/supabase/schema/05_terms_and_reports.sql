-- Kullanım koşulları onayı
alter table public.profiles
  add column terms_version int not null default 0,
  add column terms_accepted_at timestamptz;

create or replace function public.accept_terms(version int) returns void
language sql security definer set search_path = '' as $$
  update public.profiles set terms_version = greatest(terms_version, version), terms_accepted_at = now()
  where id = auth.uid() and version between 1 and 100;
$$;
revoke execute on function public.accept_terms(int) from public, anon;
grant execute on function public.accept_terms(int) to authenticated;

-- Koşulları onaylamayan paylaşım yapamaz
drop policy "kendi adına paylaş" on public.posts;
create policy "koşulları onaylayan kendi adına paylaşır" on public.posts
  for insert to authenticated with check (
    user_id = (select auth.uid())
    and exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.terms_version >= 1)
  );

-- ============ ŞİKÂYETLER (bildir ve kaldır) ============
alter table public.posts add column hidden boolean not null default false;

create table public.reports (
  id bigint generated always as identity primary key,
  post_id uuid not null references public.posts(id) on delete cascade,
  reporter_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  reason text not null check (reason in ('copyright', 'inappropriate', 'spam', 'other')),
  note text check (length(note) <= 500),
  created_at timestamptz not null default now(),
  unique (post_id, reporter_id)
);
create index reports_post_idx on public.reports (post_id);
create index reports_reporter_idx on public.reports (reporter_id);
alter table public.reports enable row level security;
revoke all on public.reports from anon, authenticated;
grant insert (post_id, reason, note) on public.reports to authenticated;

create policy "görülebilen paylaşımı bildir" on public.reports
  for insert to authenticated with check (
    reporter_id = (select auth.uid())
    and exists (select 1 from public.posts p where p.id = post_id and p.user_id <> (select auth.uid()) and public.can_view(p.user_id))
  );

-- 3 farklı kişi bildirirse paylaşım incelemeye kadar gizlenir
create or replace function public.reports_after_insert() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from public.reports where post_id = new.post_id) >= 3 then
    update public.posts set hidden = true where id = new.post_id;
  end if;
  return null;
end $$;
create trigger reports_after_insert after insert on public.reports
for each row execute function public.reports_after_insert();
revoke execute on function public.reports_after_insert() from public, anon, authenticated;

-- Gizlenen paylaşımı sadece sahibi görür
drop policy "izinliyse paylaşımı gör" on public.posts;
create policy "izinliyse paylaşımı gör" on public.posts
  for select to authenticated using (public.can_view(user_id) and (not hidden or user_id = (select auth.uid())));

-- Akış gizlenmiş durumunu da döndürsün
drop function public.feed(text, timestamptz, int, uuid);
create function public.feed(mode text, before_ts timestamptz default null, lim int default 20, only_user uuid default null)
returns table (
  id uuid, user_id uuid, username text, full_name text, avatar_url text,
  subject_id text, topic_title text, body text, images text[],
  like_count int, comment_count int, created_at timestamptz, liked boolean, hidden boolean
)
language sql stable security invoker set search_path = '' as $$
  select p.id, p.user_id, pr.username, pr.full_name, pr.avatar_url,
         p.subject_id, p.topic_title, p.body, p.images,
         p.like_count, p.comment_count, p.created_at,
         exists (select 1 from public.likes l where l.post_id = p.id and l.user_id = auth.uid()),
         p.hidden
  from public.posts p
  join public.profiles pr on pr.id = p.user_id
  where (before_ts is null or p.created_at < before_ts)
    and case mode
      when 'following' then p.user_id = auth.uid()
        or p.user_id in (select f.following_id from public.follows f
                         where f.follower_id = auth.uid() and f.status = 'accepted')
      when 'explore' then not pr.is_private
      when 'user' then p.user_id = only_user
      else false
    end
  order by p.created_at desc
  limit least(greatest(lim, 1), 50);
$$;
revoke execute on function public.feed(text, timestamptz, int, uuid) from public, anon;
grant execute on function public.feed(text, timestamptz, int, uuid) to authenticated;
