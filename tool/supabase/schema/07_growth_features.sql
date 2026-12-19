-- ============ PROFİL ALANLARI ============
alter table public.profiles
  add column faculty text check (faculty is null or length(faculty) between 2 and 80),
  add column invited_by uuid references public.profiles(id) on delete set null,
  add column invite_count int not null default 0,
  add column server_badges text[] not null default '{}',
  add column badges text[] not null default '{}' check (cardinality(badges) <= 40),
  add column streak int not null default 0 check (streak between 0 and 5000),
  add column studying_subject text check (studying_subject is null or length(studying_subject) <= 40),
  add column studying_since timestamptz,
  add column studying_seen timestamptz;
create index profiles_faculty_idx on public.profiles (faculty);
create index profiles_invited_by_idx on public.profiles (invited_by);
grant update (faculty, badges, streak, studying_subject, studying_since, studying_seen) on public.profiles to authenticated;

-- ============ KAYIT: DAVET + KURUCU ROZETİ ============
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare base text; u text; suffix text := substr(replace(new.id::text, '-', ''), 1, 4); tv int := 0;
  inviter uuid; code text; total int; badges text[] := '{}';
begin
  begin
    tv := coalesce((new.raw_user_meta_data->>'terms_version')::int, 0);
  exception when others then tv := 0;
  end;
  base := lower(coalesce(new.raw_user_meta_data->>'username', ''));
  if base !~ '^[a-z0-9_.]{3,20}$' then
    base := 'tus' || substr(replace(new.id::text, '-', ''), 1, 8);
  end if;
  u := base;
  if exists (select 1 from public.profiles where username = u) then
    u := left(base, 15) || '_' || suffix;
  end if;
  code := lower(trim(coalesce(new.raw_user_meta_data->>'invite', '')));
  if code <> '' then
    select id into inviter from public.profiles where username = code;
  end if;
  select count(*) into total from public.profiles;
  if total < 1000 then badges := array['kurucu']; end if;
  insert into public.profiles (id, username, full_name, terms_version, terms_accepted_at, invited_by, server_badges)
  values (new.id, u, left(coalesce(new.raw_user_meta_data->>'full_name', ''), 60),
          tv, case when tv > 0 then now() end, inviter, badges);
  if inviter is not null then
    -- Davet eden ve edilen birbirini takip eder (onaylı)
    insert into public.follows (follower_id, following_id) values (new.id, inviter), (inviter, new.id)
      on conflict do nothing;
    update public.follows set status = 'accepted'
      where (follower_id = new.id and following_id = inviter) or (follower_id = inviter and following_id = new.id);
    update public.profiles p set
      invite_count = p.invite_count + 1,
      server_badges = (select array(select distinct unnest(p.server_badges || case
          when p.invite_count + 1 >= 10 then array['davetci','davetci5','davetci10']
          when p.invite_count + 1 >= 5 then array['davetci','davetci5']
          else array['davetci'] end)))
      where p.id = inviter;
  end if;
  return new;
end $$;
revoke execute on function public.handle_new_user() from public, anon, authenticated;

-- ============ KAYDETME (Defterime ekle) SAYACI ============
alter table public.posts add column save_count int not null default 0;
create table public.saves (
  post_id uuid not null references public.posts(id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);
create index saves_user_idx on public.saves (user_id);
alter table public.saves enable row level security;
revoke all on public.saves from anon, authenticated;
grant insert (post_id) on public.saves to authenticated;
create policy "görülebilen paylaşımı kaydet" on public.saves for insert to authenticated with check (
  user_id = (select auth.uid()) and exists (select 1 from public.posts p where p.id = post_id and public.can_view(p.user_id))
);
create or replace function public.saves_after_insert() returns trigger
language plpgsql security definer set search_path = '' as $$
declare owner uuid;
begin
  update public.posts set save_count = (select count(*) from public.saves where post_id = new.post_id)
    where id = new.post_id returning user_id into owner;
  if owner is not null and owner <> new.user_id then
    insert into public.notifications (user_id, actor_id, type, post_id) values (owner, new.user_id, 'save', new.post_id);
  end if;
  return null;
end $$;
create trigger saves_after_insert after insert on public.saves for each row execute function public.saves_after_insert();
revoke execute on function public.saves_after_insert() from public, anon, authenticated;
alter table public.notifications drop constraint notifications_type_check;
alter table public.notifications add constraint notifications_type_check
  check (type in ('follow_request', 'follow', 'follow_accepted', 'like', 'comment', 'save'));

-- ============ AKIŞ: haftanın en çok kaydedilenleri ============
drop function public.feed(text, timestamptz, int, uuid);
create function public.feed(mode text, before_ts timestamptz default null, lim int default 20, only_user uuid default null)
returns table (
  id uuid, user_id uuid, username text, full_name text, avatar_url text,
  subject_id text, topic_title text, body text, images text[],
  like_count int, comment_count int, created_at timestamptz, liked boolean, hidden boolean, save_count int
)
language sql stable security invoker set search_path = '' as $$
  select p.id, p.user_id, pr.username, pr.full_name, pr.avatar_url,
         p.subject_id, p.topic_title, p.body, p.images,
         p.like_count, p.comment_count, p.created_at,
         exists (select 1 from public.likes l where l.post_id = p.id and l.user_id = auth.uid()),
         p.hidden, p.save_count
  from public.posts p
  join public.profiles pr on pr.id = p.user_id
  where case mode
      when 'following' then (before_ts is null or p.created_at < before_ts) and (p.user_id = auth.uid()
        or p.user_id in (select f.following_id from public.follows f
                         where f.follower_id = auth.uid() and f.status = 'accepted'))
      when 'explore' then (before_ts is null or p.created_at < before_ts) and not pr.is_private
      when 'top' then before_ts is null and not pr.is_private and not p.hidden
        and p.created_at > now() - interval '7 days' and (p.save_count + p.like_count) > 0
      when 'user' then (before_ts is null or p.created_at < before_ts) and p.user_id = only_user
      else false
    end
  order by case when mode = 'top' then p.save_count * 3 + p.like_count end desc nulls last, p.created_at desc
  limit least(greatest(lim, 1), 50);
$$;
revoke execute on function public.feed(text, timestamptz, int, uuid) from public, anon;
grant execute on function public.feed(text, timestamptz, int, uuid) to authenticated;

-- ============ FAKÜLTE LİGİ ============
-- Fakültemdeki kişiler (çalışma süresini gösterenler), son 7 gün
create or replace function public.faculty_leaderboard()
returns table (user_id uuid, username text, full_name text, avatar_url text, seconds bigint)
language sql stable security definer set search_path = '' as $$
  with me as (select faculty from public.profiles where id = auth.uid())
  select p.id, p.username, p.full_name, p.avatar_url, coalesce(sum(s.seconds), 0)::bigint
  from public.profiles p
  join me on me.faculty is not null and p.faculty = me.faculty
  left join public.study_days s on s.user_id = p.id and s.day >= current_date - 6
  where (p.id = auth.uid() or p.show_stats) and not public.is_blocked(p.id)
  group by p.id, p.username, p.full_name, p.avatar_url
  order by 5 desc
  limit 100;
$$;

-- Fakülteler arası: aktif üye başına ortalama süre (en az 3 aktif üye)
create or replace function public.faculty_ranking()
returns table (faculty text, members bigint, avg_seconds bigint, total_seconds bigint)
language sql stable security definer set search_path = '' as $$
  with w as (
    select p.faculty, p.id, sum(s.seconds) as sec
    from public.profiles p
    join public.study_days s on s.user_id = p.id and s.day >= current_date - 6
    where p.faculty is not null and p.show_stats
    group by p.faculty, p.id
  )
  select faculty, count(*), (sum(sec) / count(*))::bigint, sum(sec)::bigint
  from w group by faculty having count(*) >= 3
  order by 3 desc limit 50;
$$;

-- Kayıtlı fakülte adları (otomatik tamamlama için)
create or replace function public.faculties()
returns table (faculty text, members bigint)
language sql stable security definer set search_path = '' as $$
  select faculty, count(*) from public.profiles where faculty is not null group by faculty order by 2 desc limit 200;
$$;

-- ============ BİRLİKTE ÇALIŞMA: şu an odakta olanlar ============
create or replace function public.studying_now()
returns table (user_id uuid, username text, full_name text, avatar_url text, subject text, since timestamptz)
language sql stable security definer set search_path = '' as $$
  select p.id, p.username, p.full_name, p.avatar_url, p.studying_subject, p.studying_since
  from public.profiles p
  where p.studying_seen > now() - interval '3 minutes'
    and p.studying_since is not null
    and p.show_stats
    and (p.id = auth.uid() or p.id in (select f.following_id from public.follows f
                                        where f.follower_id = auth.uid() and f.status = 'accepted'))
  order by p.studying_since
  limit 50;
$$;

revoke execute on function public.faculty_leaderboard(), public.faculty_ranking(), public.faculties(), public.studying_now()
  from public, anon;
grant execute on function public.faculty_leaderboard(), public.faculty_ranking(), public.faculties(), public.studying_now()
  to authenticated;
