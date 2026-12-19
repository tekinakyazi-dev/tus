-- Takipçi / takip sayıları + bildirimler
create or replace function public.refresh_follow_counts(a uuid, b uuid) returns void
language sql security definer set search_path = '' as $$
  update public.profiles p set
    followers_count = (select count(*) from public.follows f where f.following_id = p.id and f.status = 'accepted'),
    following_count = (select count(*) from public.follows f where f.follower_id = p.id and f.status = 'accepted')
  where p.id in (a, b);
$$;

create or replace function public.follows_after_change() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    insert into public.notifications (user_id, actor_id, type)
    values (new.following_id, new.follower_id, case when new.status = 'pending' then 'follow_request' else 'follow' end);
    perform public.refresh_follow_counts(new.follower_id, new.following_id);
  elsif tg_op = 'UPDATE' then
    if old.status = 'pending' and new.status = 'accepted' then
      update public.notifications set type = 'follow'
        where user_id = new.following_id and actor_id = new.follower_id and type = 'follow_request';
      insert into public.notifications (user_id, actor_id, type)
      values (new.follower_id, new.following_id, 'follow_accepted');
    end if;
    perform public.refresh_follow_counts(new.follower_id, new.following_id);
  elsif tg_op = 'DELETE' then
    delete from public.notifications
      where user_id = old.following_id and actor_id = old.follower_id and type in ('follow_request', 'follow');
    perform public.refresh_follow_counts(old.follower_id, old.following_id);
  end if;
  return null;
end $$;
create trigger follows_after_change after insert or update or delete on public.follows
for each row execute function public.follows_after_change();

-- Paylaşım sayısı
create or replace function public.posts_after_change() returns trigger
language plpgsql security definer set search_path = '' as $$
declare uid uuid := coalesce(new.user_id, old.user_id);
begin
  update public.profiles set posts_count = (select count(*) from public.posts where user_id = uid) where id = uid;
  return null;
end $$;
create trigger posts_after_change after insert or delete on public.posts
for each row execute function public.posts_after_change();

-- Beğeni sayısı + bildirim
create or replace function public.likes_after_change() returns trigger
language plpgsql security definer set search_path = '' as $$
declare pid uuid := coalesce(new.post_id, old.post_id); owner uuid;
begin
  update public.posts set like_count = (select count(*) from public.likes where post_id = pid)
    where id = pid returning user_id into owner;
  if tg_op = 'INSERT' and owner is not null and owner <> new.user_id then
    insert into public.notifications (user_id, actor_id, type, post_id) values (owner, new.user_id, 'like', pid);
  elsif tg_op = 'DELETE' then
    delete from public.notifications where actor_id = old.user_id and post_id = pid and type = 'like';
  end if;
  return null;
end $$;
create trigger likes_after_change after insert or delete on public.likes
for each row execute function public.likes_after_change();

-- Yorum sayısı + bildirim
create or replace function public.comments_after_change() returns trigger
language plpgsql security definer set search_path = '' as $$
declare pid uuid := coalesce(new.post_id, old.post_id); owner uuid;
begin
  update public.posts set comment_count = (select count(*) from public.comments where post_id = pid)
    where id = pid returning user_id into owner;
  if tg_op = 'INSERT' and owner is not null and owner <> new.user_id then
    insert into public.notifications (user_id, actor_id, type, post_id, preview)
    values (owner, new.user_id, 'comment', pid, left(new.body, 120));
  end if;
  return null;
end $$;
create trigger comments_after_change after insert or delete on public.comments
for each row execute function public.comments_after_change();

-- Paylaşımı zaman damgasıyla oluştur, sayaçları sıfırla
create or replace function public.posts_before_insert() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.created_at := now(); new.like_count := 0; new.comment_count := 0;
  return new;
end $$;
create trigger posts_before_insert before insert on public.posts
for each row execute function public.posts_before_insert();
