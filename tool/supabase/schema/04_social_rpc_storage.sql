-- Akış: takip edilenler / keşfet / bir kullanıcının paylaşımları (RLS geçerli)
create or replace function public.feed(mode text, before_ts timestamptz default null, lim int default 20, only_user uuid default null)
returns table (
  id uuid, user_id uuid, username text, full_name text, avatar_url text,
  subject_id text, topic_title text, body text, images text[],
  like_count int, comment_count int, created_at timestamptz, liked boolean
)
language sql stable security invoker set search_path = '' as $$
  select p.id, p.user_id, pr.username, pr.full_name, pr.avatar_url,
         p.subject_id, p.topic_title, p.body, p.images,
         p.like_count, p.comment_count, p.created_at,
         exists (select 1 from public.likes l where l.post_id = p.id and l.user_id = auth.uid())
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

-- Haftalık çalışma sıralaması: ben + takip ettiklerim
create or replace function public.weekly_leaderboard()
returns table (user_id uuid, username text, full_name text, avatar_url text, seconds bigint)
language sql stable security definer set search_path = '' as $$
  with ids as (
    select auth.uid() as id
    union
    select f.following_id from public.follows f where f.follower_id = auth.uid() and f.status = 'accepted'
  )
  select p.id, p.username, p.full_name, p.avatar_url, coalesce(sum(s.seconds), 0)::bigint
  from ids
  join public.profiles p on p.id = ids.id
  left join public.study_days s on s.user_id = p.id and s.day >= current_date - 6
  where p.id = auth.uid() or p.show_stats
  group by p.id, p.username, p.full_name, p.avatar_url
  order by 5 desc
  limit 50;
$$;

-- Hesabı ve tüm verileri sil
create or replace function public.delete_my_account() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'giriş yapılmamış'; end if;
  delete from auth.users where id = auth.uid();
end $$;

revoke execute on function public.feed(text, timestamptz, int, uuid), public.weekly_leaderboard(),
  public.delete_my_account() from public, anon;
grant execute on function public.feed(text, timestamptz, int, uuid), public.weekly_leaderboard(),
  public.delete_my_account() to authenticated;

-- ============ STORAGE ============
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('posts', 'posts', false, 6291456, array['image/jpeg', 'image/png', 'image/webp', 'image/heic']),
  ('avatars', 'avatars', true, 2097152, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

create policy "paylaşım fotoğrafı yükle (kendi klasörü)" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'posts' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "izinliyse paylaşım fotoğrafını gör" on storage.objects
  for select to authenticated
  using (bucket_id = 'posts' and public.can_view(((storage.foldername(name))[1])::uuid));
create policy "kendi paylaşım fotoğrafını sil" on storage.objects
  for delete to authenticated
  using (bucket_id = 'posts' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "profil fotoğraflarını gör" on storage.objects
  for select to authenticated using (bucket_id = 'avatars');
create policy "profil fotoğrafı yükle" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "profil fotoğrafını değiştir" on storage.objects
  for update to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "profil fotoğrafını sil" on storage.objects
  for delete to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
