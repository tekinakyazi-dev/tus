alter table public.profiles enable row level security;
alter table public.follows enable row level security;
alter table public.posts enable row level security;
alter table public.likes enable row level security;
alter table public.comments enable row level security;
alter table public.notifications enable row level security;
alter table public.study_days enable row level security;

-- Sütun bazında yetki: sayaçlar ve kimlikler istemciden değiştirilemez
revoke all on public.profiles, public.follows, public.posts, public.likes, public.comments,
  public.notifications, public.study_days from anon, authenticated;

grant select on public.profiles, public.follows, public.posts, public.likes, public.comments,
  public.notifications, public.study_days to authenticated;
grant update (username, full_name, bio, school, avatar_url, is_private, show_stats) on public.profiles to authenticated;
grant insert (following_id) on public.follows to authenticated;
grant update (status) on public.follows to authenticated;
grant delete on public.follows to authenticated;
grant insert (subject_id, topic_title, body, images) on public.posts to authenticated;
grant update (subject_id, topic_title, body) on public.posts to authenticated;
grant delete on public.posts to authenticated;
grant insert (post_id) on public.likes to authenticated;
grant delete on public.likes to authenticated;
grant insert (post_id, body) on public.comments to authenticated;
grant delete on public.comments to authenticated;
grant update (read) on public.notifications to authenticated;
grant delete on public.notifications to authenticated;
grant insert (day, seconds), update (day, seconds) on public.study_days to authenticated;

-- PROFILES: herkes arayabilir; sadece kendi profilini düzenler
create policy "profiller giriş yapan herkese görünür" on public.profiles
  for select to authenticated using (true);
create policy "kendi profilini düzenle" on public.profiles
  for update to authenticated using (id = (select auth.uid())) with check (id = (select auth.uid()));

-- FOLLOWS
create policy "takip kayıtlarını gör" on public.follows
  for select to authenticated using (
    follower_id = (select auth.uid()) or following_id = (select auth.uid())
    or (status = 'accepted' and public.can_view(following_id))
  );
create policy "takip isteği gönder" on public.follows
  for insert to authenticated with check (follower_id = (select auth.uid()));
create policy "gelen isteği kabul et" on public.follows
  for update to authenticated
  using (following_id = (select auth.uid()))
  with check (following_id = (select auth.uid()) and status = 'accepted');
create policy "takibi bırak / isteği reddet / takipçiyi çıkar" on public.follows
  for delete to authenticated using (follower_id = (select auth.uid()) or following_id = (select auth.uid()));

-- POSTS: yalnızca izinli kişiler görür
create policy "izinliyse paylaşımı gör" on public.posts
  for select to authenticated using (public.can_view(user_id));
create policy "kendi adına paylaş" on public.posts
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "kendi paylaşımını düzenle" on public.posts
  for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "kendi paylaşımını sil" on public.posts
  for delete to authenticated using (user_id = (select auth.uid()));

-- LIKES
create policy "görülebilen paylaşımın beğenileri" on public.likes
  for select to authenticated using (exists (select 1 from public.posts p where p.id = post_id and public.can_view(p.user_id)));
create policy "görülebilen paylaşımı beğen" on public.likes
  for insert to authenticated with check (
    user_id = (select auth.uid()) and exists (select 1 from public.posts p where p.id = post_id and public.can_view(p.user_id))
  );
create policy "beğeniyi geri al" on public.likes
  for delete to authenticated using (user_id = (select auth.uid()));

-- COMMENTS
create policy "görülebilen paylaşımın yorumları" on public.comments
  for select to authenticated using (exists (select 1 from public.posts p where p.id = post_id and public.can_view(p.user_id)));
create policy "görülebilen paylaşıma yorum yap" on public.comments
  for insert to authenticated with check (
    user_id = (select auth.uid()) and exists (select 1 from public.posts p where p.id = post_id and public.can_view(p.user_id))
  );
create policy "kendi yorumunu ya da kendi paylaşımındaki yorumu sil" on public.comments
  for delete to authenticated using (
    user_id = (select auth.uid()) or exists (select 1 from public.posts p where p.id = post_id and p.user_id = (select auth.uid()))
  );

-- NOTIFICATIONS
create policy "kendi bildirimlerim" on public.notifications
  for select to authenticated using (user_id = (select auth.uid()));
create policy "bildirimi okundu yap" on public.notifications
  for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "bildirimi sil" on public.notifications
  for delete to authenticated using (user_id = (select auth.uid()));

-- STUDY DAYS
create policy "çalışma süresini gör" on public.study_days
  for select to authenticated using (
    user_id = (select auth.uid())
    or (public.can_view(user_id) and exists (select 1 from public.profiles p where p.id = user_id and p.show_stats))
  );
create policy "kendi süreni yaz" on public.study_days
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "kendi süreni güncelle" on public.study_days
  for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- Fonksiyon yetkileri
revoke execute on function public.handle_new_user(), public.refresh_follow_counts(uuid, uuid),
  public.follows_after_change(), public.posts_after_change(), public.likes_after_change(),
  public.comments_after_change(), public.follows_before_insert() from public, anon, authenticated;
revoke execute on function public.can_view(uuid) from public, anon;
grant execute on function public.can_view(uuid) to authenticated;
revoke execute on function public.username_available(text) from public;
grant execute on function public.username_available(text) to anon, authenticated;
