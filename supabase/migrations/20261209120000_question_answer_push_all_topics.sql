-- Push the other partner whenever someone answers any question (Daily Spark or topic), not just daily ones.
-- Fires once per partner answer: only when partner_a/b_answered_at goes from null to set, so re-saves
-- and unrelated updates never re-notify. apns-sync builds the copy (first answer vs. reveal).
-- Idempotent: safe to re-run.

create or replace function public.notify_couple_answer_push()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
    v_a_new boolean;
    v_b_new boolean;
begin
    v_a_new := NEW.partner_a_answered_at is not null
        and (TG_OP = 'INSERT' or OLD.partner_a_answered_at is null);
    v_b_new := NEW.partner_b_answered_at is not null
        and (TG_OP = 'INSERT' or OLD.partner_b_answered_at is null);

    -- Exactly one partner must have just answered; anything else has no single actor to announce.
    if v_a_new = v_b_new then
        return NEW;
    end if;

    perform public.invoke_apns_sync(jsonb_build_object(
        'table', 'couple_answers',
        'type', TG_OP,
        'record', to_jsonb(NEW),
        'old_record', case when TG_OP = 'UPDATE' then to_jsonb(OLD) else '{}'::jsonb end
    ));

    return NEW;
end;
$$;

drop trigger if exists couple_answers_push_trigger on public.couple_answers;
create trigger couple_answers_push_trigger
    after insert or update of partner_a_answered_at, partner_b_answered_at on public.couple_answers
    for each row
    execute function public.notify_couple_answer_push();
