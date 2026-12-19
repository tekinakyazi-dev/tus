-- ============ PROFILES ============
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text not null unique,
  full_name text not null default '',
  bio text not null default '',
  school text not null default '',
  avatar_url text,
  is_private boolean not null default true,
  show_stats boolean not null default true,
  followers_count int not null default 0,
  following_count int not null default 0,
  posts_count int not null default 0,
  created_at timestamptz not null default now(),
  constraint username_format check (username ~ '^[a-z0-9_.]{3,20}$'),
  constraint full_name_len check (length(full_name) <= 60),
  constraint bio_len check (length(bio) <= 200),
  constraint school_len check (length(school) <= 80)
);
create index profiles_username_pattern on public.profiles (username text_pattern_ops);

create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare base text; u text; suffix text := substr(replace(new.id::text, '-', ''), 1, 4);
begin
  base := lower(coalesce(new.raw_user_meta_data->>'username', ''));
  if base !~ '^[a-z0-9_.]{3,20}$' then
    base := 'tus' || substr(replace(new.id::text, '-', ''), 1, 8);
  end if;
  u := base;
  if exists (select 1 from public.profiles where username = u) then
    u := left(base, 15) || '_' || suffix;
  end if;
  insert into public.profiles (id, username, full_name)
  values (new.id, u, left(coalesce(new.raw_user_meta_data->>'full_name', ''), 60));
  return new;
end $$;

create trigger on_auth_user_created after insert on auth.users
for each row execute function public.handle_new_user();

create or replace function public.username_available(name text) returns boolean
language sql stable security definer set search_path = '' as $$
  select lower(name) ~ '^[a-z0-9_.]{3,20}$'
     and not exists (select 1 from public.profiles where username = lower(name));
$$;

-- ============ FOLLOWS ============
create table public.follows (
  follower_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  following_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  primary key (follower_id, following_id),
  constraint no_self_follow check (follower_id <> following_id)
);
create index follows_following_idx on public.follows (following_id, status);

-- Görebilme kuralı: kendisi, herkese açık hesap ya da kabul edilmiş takip
create or replace function public.can_view(owner uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select owner = auth.uid()
      or exists (select 1 from public.profiles p where p.id = owner and not p.is_private)
      or exists (select 1 from public.follows f
                 where f.follower_id = auth.uid() and f.following_id = owner and f.status = 'accepted');
$$;

create or replace function public.follows_before_insert() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  new.created_at := now();
  select case when p.is_private then 'pending' else 'accepted' end into new.status
  from public.profiles p where p.id = new.following_id;
  return new;
end $$;
create trigger follows_before_insert before insert on public.follows
for each row execute function public.follows_before_insert();

create or replace function public.follows_before_update() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.follower_id <> old.follower_id or new.following_id <> old.following_id then
    raise exception 'takip kaydı değiştirilemez';
  end if;
  if old.status = 'accepted' and new.status <> 'accepted' then
    raise exception 'kabul edilmiş takip geri alınamaz, silinmeli';
  end if;
  return new;
end $$;
create trigger follows_before_update before update on public.follows
for each row execute function public.follows_before_update();

-- ============ POSTS ============
create table public.posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  subject_id text,
  topic_title text not null default '',
  body text not null default '',
  images text[] not null default '{}',
  like_count int not null default 0,
  comment_count int not null default 0,
  created_at timestamptz not null default now(),
  constraint post_not_empty check (length(body) > 0 or cardinality(images) > 0),
  constraint body_len check (length(body) <= 4000),
  constraint topic_len check (length(topic_title) <= 120),
  constraint images_max check (cardinality(images) <= 10)
);
create index posts_user_idx on public.posts (user_id, created_at desc);
create index posts_created_idx on public.posts (created_at desc);

-- ============ LIKES ============
create table public.likes (
  post_id uuid not null references public.posts(id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);
create index likes_user_idx on public.likes (user_id);

-- ============ COMMENTS ============
create table public.comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts(id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  body text not null,
  created_at timestamptz not null default now(),
  constraint comment_len check (length(body) between 1 and 1000)
);
create index comments_post_idx on public.comments (post_id, created_at);

-- ============ NOTIFICATIONS ============
create table public.notifications (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  actor_id uuid not null references public.profiles(id) on delete cascade,
  type text not null check (type in ('follow_request', 'follow', 'follow_accepted', 'like', 'comment')),
  post_id uuid references public.posts(id) on delete cascade,
  preview text,
  read boolean not null default false,
  created_at timestamptz not null default now()
);
create index notifications_user_idx on public.notifications (user_id, created_at desc);
create index notifications_actor_idx on public.notifications (actor_id);
create index notifications_post_idx on public.notifications (post_id);

-- ============ STUDY STATS ============
create table public.study_days (
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  day date not null,
  seconds int not null check (seconds between 0 and 86400),
  primary key (user_id, day)
);
