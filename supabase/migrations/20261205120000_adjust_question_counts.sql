-- Adjust question counts: remove 5 Daily Sparks (370 → 365), add 5 each to Deep Dive,
-- Would You Rather, and Looking Back (5 → 10 each).
--
-- FK Safety: couple_answers.question_id has ON DELETE CASCADE, so deleting a question
-- automatically removes any associated answers. This is by design — the schema was set up
-- to cascade deletions when content is removed.

-- ============================================================================
-- 1. REMOVE 5 DAILY SPARK QUESTIONS (370 → 365)
-- ============================================================================
-- These 5 questions are being removed:
--   1. "What is a compromise we made that you feel good about?" (user request)
--   2. "What is a decision we should revisit as a couple?" (vague, potentially negative)
--   3. "What is a waiting moment that turned into quality time?" (duplicates another)
--   4. "What is a power outage or unexpected event that brought us together?" (duplicates another)
--   5. "What is a sleep position that helps you rest best?" (too mundane)
--
-- Note: If any of these questions have couple_answers, those rows will be cascade-deleted.

delete from public.questions
where question_text in (
    'What is a compromise we made that you feel good about?',
    'What is a decision we should revisit as a couple?',
    'What is a waiting moment that turned into quality time?',
    'What is a power outage or unexpected event that brought us together?',
    'What is a sleep position that helps you rest best?'
)
and category_id = (select id from public.question_categories where title = 'The Daily Spark')
and is_daily = true;


-- ============================================================================
-- 2. ADD 5 NEW DEEP DIVE QUESTIONS (5 → 10)
-- ============================================================================
-- Deep Dive tone: reflective, emotionally deeper, explores relationship dynamics and dreams.

insert into public.questions (category_id, question_text, is_daily)
select c.id, v.question_text, false
from public.question_categories c
cross join (values
    ('What is a part of my personality that took time for you to understand, but now you appreciate?'),
    ('What is a moment when you felt we truly became a team?'),
    ('What is something you have learned about yourself through loving me?'),
    ('What is a conversation we have never had that you think would bring us closer?'),
    ('What is a way our relationship has changed you for the better?')
) as v(question_text)
where c.title = 'Deep Dive'
  and not exists (
      select 1 from public.questions q
      where q.category_id = c.id
        and q.question_text = v.question_text
  );


-- ============================================================================
-- 3. ADD 5 NEW WOULD YOU RATHER QUESTIONS (5 → 10)
-- ============================================================================
-- Would You Rather tone: playful, fun choices, sometimes silly, sparks debate.

insert into public.questions (category_id, question_text, is_daily)
select c.id, v.question_text, false
from public.question_categories c
cross join (values
    ('Would you rather we could only communicate through love letters, or only through voice messages?'),
    ('Would you rather we lived in a tiny home that travels anywhere, or a mansion we could never leave?'),
    ('Would you rather have the power to read my mind, or have me always know exactly how you feel?'),
    ('Would you rather we age backwards together, or stay the exact age we are now forever?'),
    ('Would you rather we could only vacation in mountains, or only at beaches for the rest of our lives?')
) as v(question_text)
where c.title = 'Would You Rather'
  and not exists (
      select 1 from public.questions q
      where q.category_id = c.id
        and q.question_text = v.question_text
  );


-- ============================================================================
-- 4. ADD 5 NEW LOOKING BACK QUESTIONS (5 → 10)
-- ============================================================================
-- Looking Back tone: nostalgic, memory-focused, celebrates relationship history.

insert into public.questions (category_id, question_text, is_daily)
select c.id, v.question_text, false
from public.question_categories c
cross join (values
    ('What is a small detail from one of our early dates that you still remember?'),
    ('What is a time I surprised you in a way that made you fall for me more?'),
    ('What is a phase of our relationship that you look back on with extra fondness?'),
    ('What is a gift or gesture from me that meant more than I probably realized?'),
    ('What is a moment when you knew our relationship was going to last?')
) as v(question_text)
where c.title = 'Looking Back'
  and not exists (
      select 1 from public.questions q
      where q.category_id = c.id
        and q.question_text = v.question_text
  );


-- ============================================================================
-- 5. VERIFICATION (expected counts after migration)
-- ============================================================================
-- Run this query to verify counts are correct:
--
--   select
--       qc.title,
--       count(*) as question_count,
--       case
--           when qc.title = 'The Daily Spark' then 365
--           when qc.title in ('Deep Dive', 'Would You Rather', 'Looking Back') then 10
--           else count(*)
--       end as expected_count
--   from public.questions q
--   join public.question_categories qc on qc.id = q.category_id
--   group by qc.title, qc.sort_order
--   order by qc.sort_order;
--
-- Expected results:
--   | title            | question_count | expected_count |
--   |------------------|----------------|----------------|
--   | The Daily Spark  | 365            | 365            |
--   | Deep Dive        | 10             | 10             |
--   | Would You Rather | 10             | 10             |
--   | Looking Back     | 10             | 10             |
