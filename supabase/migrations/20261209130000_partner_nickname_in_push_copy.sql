-- Push copy names the partner the way the recipient does: the recipient's own `profiles.partner_nickname`
-- (set in Settings), read at send time, falling back to the partner's display name.
-- Replaces the streak reminder, which used the partner's own display_name.
-- Idempotent: safe to re-run. The existing 'streak-savior-hourly' cron job keeps calling this function.

create or replace function public.partner_name_for_recipient(
    p_recipient_id uuid,
    p_partner_id uuid
)
returns text
language sql
stable
security definer
set search_path = public
as $$
    select coalesce(
        (select nullif(trim(partner_nickname), '') from public.profiles where id = p_recipient_id),
        (select nullif(trim(display_name), '') from public.profiles where id = p_partner_id),
        'Your partner'
    );
$$;

revoke all on function public.partner_name_for_recipient(uuid, uuid) from public, anon, authenticated;

create or replace function public.send_streak_savior_reminders()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
    r record;
    v_question_id uuid;
    v_answer public.couple_answers%rowtype;
    v_local_date date;
    v_body text;
    v_partner_name text;
    v_both_null boolean;
    v_tz text;
begin
    for r in
        select
            p.id as user_id,
            p.device_token,
            p.timezone,
            c.id as couple_id
        from public.profiles p
        join public.couples c
            on c.user1_id = p.id or c.user2_id = p.id
        where p.device_token is not null
    loop
        v_tz := coalesce(nullif(trim(r.timezone), ''), 'UTC');

        if extract(hour from (now() at time zone v_tz)) != 20 then
            continue;
        end if;

        v_local_date := (now() at time zone v_tz)::date;

        if exists (
            select 1
            from public.streak_reminder_log
            where couple_id = r.couple_id
              and user_id = r.user_id
              and reminder_date = v_local_date
        ) then
            continue;
        end if;

        v_question_id := public.resolve_todays_daily_question_id(
            r.couple_id,
            (now() at time zone 'UTC')::date
        );

        if v_question_id is null then
            continue;
        end if;

        select * into v_answer
        from public.couple_answers
        where couple_id = r.couple_id
          and question_id = v_question_id;

        v_both_null := v_answer.id is null
            or (v_answer.partner_a_response is null and v_answer.partner_b_response is null);

        if v_both_null then
            v_body := '🔥 Don''t let your streak break! Today''s question is waiting for you both.';
        elsif v_answer.id is not null
            and r.user_id = v_answer.partner_a_id
            and v_answer.partner_a_response is null
        then
            v_partner_name := public.partner_name_for_recipient(r.user_id, v_answer.partner_b_id);
            v_body := format(
                '💬 %s hasn''t heard your answer to today''s question yet. Tap to reply!',
                v_partner_name
            );
        elsif v_answer.id is not null
            and r.user_id = v_answer.partner_b_id
            and v_answer.partner_b_response is null
        then
            v_partner_name := public.partner_name_for_recipient(r.user_id, v_answer.partner_a_id);
            v_body := format(
                '💬 %s hasn''t heard your answer to today''s question yet. Tap to reply!',
                v_partner_name
            );
        else
            continue;
        end if;

        perform public.invoke_apns_sync(jsonb_build_object(
            'mode', 'direct',
            'recipient_id', r.user_id,
            'title', 'Daily Question',
            'body', v_body,
            'type', 'streak_reminder',
            'route', 'home',
            'question_id', v_question_id
        ));

        insert into public.streak_reminder_log (couple_id, user_id, reminder_date)
        values (r.couple_id, r.user_id, v_local_date)
        on conflict do nothing;
    end loop;
end;
$$;
