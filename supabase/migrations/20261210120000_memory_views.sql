-- Per-user "last seen" time for shared map memories, so each partner sees an unseen cue on the
-- other's new memories and comments until they open the memory. Works across devices and reinstalls.
--
-- A memory is new to a user when the partner created it and the user has no view row yet.
-- (memories.created_at is the user-chosen memory date, so it can't tell when a memory was added.)
-- A memory has a new comment when the partner commented after the user's last_seen_at (server time).

create table if not exists public.memory_views (
    memory_id uuid not null references public.memories (id) on delete cascade,
    user_id uuid not null references auth.users (id) on delete cascade,
    last_seen_at timestamptz not null default now(),
    primary key (memory_id, user_id)
);

create index if not exists memory_views_user_id_idx on public.memory_views (user_id);

alter table public.memory_views enable row level security;

drop policy if exists "Users can read their memory views" on public.memory_views;
create policy "Users can read their memory views"
    on public.memory_views
    for select
    to authenticated
    using (user_id = auth.uid());

drop policy if exists "Couple members can record their memory views" on public.memory_views;
create policy "Couple members can record their memory views"
    on public.memory_views
    for insert
    to authenticated
    with check (user_id = auth.uid() and public.is_member_of_memory_couple(memory_id));

drop policy if exists "Couple members can update their memory views" on public.memory_views;
create policy "Couple members can update their memory views"
    on public.memory_views
    for update
    to authenticated
    using (user_id = auth.uid())
    with check (user_id = auth.uid() and public.is_member_of_memory_couple(memory_id));

-- Existing memories and comments start out seen, so nobody gets a wall of cues after this ships.
insert into public.memory_views (memory_id, user_id, last_seen_at)
select m.id, member.user_id, now()
from public.memories m
join public.couples c on c.id = m.couple_id
cross join lateral (values (c.user1_id), (c.user2_id)) as member (user_id)
on conflict (memory_id, user_id) do nothing;

-- Marks a shared memory (and its comments) seen by the caller now; returns null for solo memories.
create or replace function public.mark_memory_seen(p_memory_id uuid)
returns timestamptz
language plpgsql
security invoker
set search_path = public
as $$
declare
    v_now timestamptz := now();
begin
    if auth.uid() is null then
        raise exception 'Not authenticated' using errcode = '42501';
    end if;
    if not public.is_member_of_memory_couple(p_memory_id) then
        return null;
    end if;

    insert into public.memory_views (memory_id, user_id, last_seen_at)
    values (p_memory_id, auth.uid(), v_now)
    on conflict (memory_id, user_id) do update set last_seen_at = excluded.last_seen_at;

    return v_now;
end;
$$;

revoke all on function public.mark_memory_seen(uuid) from public, anon;
grant execute on function public.mark_memory_seen(uuid) to authenticated;

-- The caller's shared memories with something unseen: a partner-created memory never opened,
-- and/or a partner comment newer than the caller's last view.
create or replace function public.unseen_memory_activity()
returns table (memory_id uuid, is_new boolean, has_new_comment boolean)
language sql
stable
security invoker
set search_path = public
as $$
    select activity.memory_id, activity.is_new, activity.has_new_comment
    from (
        select
            m.id as memory_id,
            (v.memory_id is null and m.creator_id <> auth.uid()) as is_new,
            exists (
                select 1
                from public.memory_comments mc
                where mc.memory_id = m.id
                  and mc.author_id <> auth.uid()
                  and (v.last_seen_at is null or mc.created_at > v.last_seen_at)
            ) as has_new_comment
        from public.memories m
        join public.couples c on c.id = m.couple_id
        left join public.memory_views v on v.memory_id = m.id and v.user_id = auth.uid()
        where auth.uid() in (c.user1_id, c.user2_id)
    ) activity
    where activity.is_new or activity.has_new_comment;
$$;

revoke all on function public.unseen_memory_activity() from public, anon;
grant execute on function public.unseen_memory_activity() to authenticated;

-- Solo memories attached on pairing are history, not news: mark them seen for both partners.
create or replace function public.mark_attached_memory_seen()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
    insert into public.memory_views (memory_id, user_id, last_seen_at)
    select NEW.id, member.user_id, now()
    from public.couples c
    cross join lateral (values (c.user1_id), (c.user2_id)) as member (user_id)
    where c.id = NEW.couple_id
    on conflict (memory_id, user_id) do nothing;
    return NEW;
end;
$$;

revoke all on function public.mark_attached_memory_seen() from public, anon, authenticated;

drop trigger if exists memories_mark_attached_seen on public.memories;
create trigger memories_mark_attached_seen
    after update of couple_id on public.memories
    for each row
    when (OLD.couple_id is null and NEW.couple_id is not null)
    execute function public.mark_attached_memory_seen();
