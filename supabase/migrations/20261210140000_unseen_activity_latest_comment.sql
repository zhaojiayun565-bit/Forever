-- Adds latest_comment_at to unseen_memory_activity(): the newest partner comment the user hasn't
-- seen on each memory. The app compares it against what the Map tab dot was last dismissed for,
-- so a further comment on an already-flagged memory brings the dot back.
-- The return type changes, so the function is dropped and recreated (same semantics otherwise).

drop function if exists public.unseen_memory_activity();

create function public.unseen_memory_activity()
returns table (memory_id uuid, is_new boolean, has_new_comment boolean, latest_comment_at timestamptz)
language sql
stable
security invoker
set search_path = public
as $$
    select activity.memory_id, activity.is_new, activity.latest_comment_at is not null, activity.latest_comment_at
    from (
        select
            m.id as memory_id,
            (v.memory_id is null and m.creator_id <> auth.uid()) as is_new,
            (
                select max(mc.created_at)
                from public.memory_comments mc
                where mc.memory_id = m.id
                  and mc.author_id <> auth.uid()
                  and (v.last_seen_at is null or mc.created_at > v.last_seen_at)
            ) as latest_comment_at
        from public.memories m
        join public.couples c on c.id = m.couple_id
        left join public.memory_views v on v.memory_id = m.id and v.user_id = auth.uid()
        where auth.uid() in (c.user1_id, c.user2_id)
    ) activity
    where activity.is_new or activity.latest_comment_at is not null;
$$;

revoke all on function public.unseen_memory_activity() from public, anon;
grant execute on function public.unseen_memory_activity() to authenticated;
