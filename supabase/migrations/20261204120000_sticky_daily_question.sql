-- Make daily questions sticky: show the oldest unanswered question until both partners answer,
-- then advance to the next. Only fall back to date-based rotation when all questions are answered.

create or replace function public.resolve_todays_daily_question_id(
    p_couple_id uuid,
    p_date date default (now() at time zone 'UTC')::date
)
returns uuid
language plpgsql
stable
as $$
declare
    v_ids uuid[];
    v_answered_ids uuid[];
    v_count int;
    v_seed text;
    v_index int;
    v_unanswered_id uuid;
begin
    -- Get all daily question IDs in stable sort order.
    select array_agg(id order by lower(id::text))
    into v_ids
    from public.questions
    where is_daily = true;

    v_count := coalesce(array_length(v_ids, 1), 0);
    if v_count = 0 then
        return null;
    end if;

    -- Get IDs of daily questions where BOTH partners have answered (revealed).
    select array_agg(ca.question_id)
    into v_answered_ids
    from public.couple_answers ca
    join public.questions q on q.id = ca.question_id
    where ca.couple_id = p_couple_id
      and q.is_daily = true
      and ca.partner_a_response is not null
      and ca.partner_b_response is not null;

    v_answered_ids := coalesce(v_answered_ids, '{}');

    -- Pick the first (oldest by stable sort) unanswered question.
    select unnest
    into v_unanswered_id
    from unnest(v_ids)
    where unnest <> all(v_answered_ids)
    limit 1;

    if v_unanswered_id is not null then
        return v_unanswered_id;
    end if;

    -- All questions answered — rotate through the pool deterministically by date.
    v_seed := lower(p_couple_id::text) || to_char(p_date, 'YYYY-MM-DD');
    v_index := (public.stable_hash_djb2(v_seed) % v_count)::int + 1;
    return v_ids[v_index];
end;
$$;
