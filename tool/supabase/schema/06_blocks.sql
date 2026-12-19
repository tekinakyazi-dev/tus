create table public.blocks (
  blocker_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  blocked_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  constraint no_self_block check (blocker_id <> blocked_id)
);
create index blocks_blocked_idx on public.blocks (blocked_id);
alter table public.blocks enable row level security;
revoke all on public.blocks from anon, authenticated;
grant select, delete on public.blocks to authenticated;
grant insert (blocked_id) on public.blocks to authenticated;
create policy "kendi engellediklerim" on public.blocks for select to authenticated using (blocker_id = (select auth.uid()));
create policy "engelle" on public.blocks for insert to authenticated with check (blocker_id = (select auth.uid()));
create policy "engeli kaldır" on public.blocks for delete to authenticated using (blocker_id = (select auth.uid()));

-- İki kişiden biri diğerini engellemiş mi?
create or replace function public.is_blocked(other uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.blocks b
                 where (b.blocker_id = auth.uid() and b.blocked_id = other)
                    or (b.blocker_id = other and b.blocked_id = auth.uid()));
$$;
revoke execute on function public.is_blocked(uuid) from public, anon;
grant execute on function public.is_blocked(uuid) to authenticated;

-- Engelleme: karşılıklı takipleri ve karşı tarafın bildirimlerini sil
create or replace function public.blocks_after_insert() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.follows
   where (follower_id = new.blocker_id and following_id = new.blocked_id)
      or (follower_id = new.blocked_id and following_id = new.blocker_id);
  delete from public.notifications
   where (user_id = new.blocker_id and actor_id = new.blocked_id)
      or (user_id = new.blocked_id and actor_id = new.blocker_id);
  return null;
end $$;
create trigger blocks_after_insert after insert on public.blocks
for each row execute function public.blocks_after_insert();
revoke execute on function public.blocks_after_insert() from public, anon, authenticated;

-- Görebilme: engel varsa hiçbir şey görünmez
create or replace function public.can_view(owner uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select owner = auth.uid()
      or (
        not exists (select 1 from public.blocks b
                    where (b.blocker_id = auth.uid() and b.blocked_id = owner)
                       or (b.blocker_id = owner and b.blocked_id = auth.uid()))
        and (
          exists (select 1 from public.profiles p where p.id = owner and not p.is_private)
          or exists (select 1 from public.follows f
                     where f.follower_id = auth.uid() and f.following_id = owner and f.status = 'accepted')
        )
      );
$$;

-- Engel varken takip isteği gönderilemez
drop policy "takip isteği gönder" on public.follows;
create policy "takip isteği gönder" on public.follows
  for insert to authenticated with check (follower_id = (select auth.uid()) and not public.is_blocked(following_id));

-- Engellenen kişinin yorumları görünmez, engel varken yorum yapılamaz
drop policy "görülebilen paylaşımın yorumları" on public.comments;
create policy "görülebilen paylaşımın yorumları" on public.comments
  for select to authenticated using (
    not public.is_blocked(user_id)
    and exists (select 1 from public.posts p where p.id = post_id and public.can_view(p.user_id))
  );

-- Gizlenen paylaşımın fotoğrafları da sahibi dışında açılmasın
drop policy "izinliyse paylaşım fotoğrafını gör" on storage.objects;
create policy "izinliyse paylaşım fotoğrafını gör" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'posts'
    and public.can_view(((storage.foldername(name))[1])::uuid)
    and (
      (storage.foldername(name))[1] = (select auth.uid())::text
      or not exists (select 1 from public.posts p where p.hidden and name = any (p.images))
    )
  );

-- handle_new_user: terms_version dönüşüm hatası kayıt işlemini bozmasın
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare base text; u text; suffix text := substr(replace(new.id::text, '-', ''), 1, 4); tv int := 0;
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
  insert into public.profiles (id, username, full_name, terms_version, terms_accepted_at)
  values (new.id, u, left(coalesce(new.raw_user_meta_data->>'full_name', ''), 60),
          tv, case when tv > 0 then now() end);
  return new;
end $$;
revoke execute on function public.handle_new_user() from public, anon, authenticated;
