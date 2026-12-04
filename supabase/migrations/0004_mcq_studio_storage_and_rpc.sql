-- Milestone 3 (MCQ Studio): public mcq-diagrams storage bucket with
-- admin-scoped RLS, and the transactional save_mcq_studio_item RPC that
-- creates/updates MCQs with atomic version bumps and stimulus handling.
-- Idempotent: bucket settings are upserted, policies are drop/create, and
-- the function is create or replace.

-- 1. Diagram storage bucket (public reads, admin-only writes, 2 MB cap).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'mcq-diagrams', 'mcq-diagrams', true, 2097152,
  array['image/png', 'image/jpeg', 'image/webp']::text[]
)
on conflict (id) do update
  set public = true,
      file_size_limit = 2097152,
      allowed_mime_types = array['image/png', 'image/jpeg', 'image/webp']::text[];

-- 2. storage.objects policies scoped to the mcq-diagrams bucket.
drop policy if exists mcq_diagrams_select_policy on storage.objects;
create policy mcq_diagrams_select_policy
  on storage.objects
  for select
  to public
  using (bucket_id = 'mcq-diagrams');

drop policy if exists mcq_diagrams_insert_policy on storage.objects;
create policy mcq_diagrams_insert_policy
  on storage.objects
  for insert
  to authenticated
  with check (
    bucket_id = 'mcq-diagrams'
    and public.has_admin_role(array['super_admin', 'editor', 'reviewer'])
  );

drop policy if exists mcq_diagrams_update_policy on storage.objects;
create policy mcq_diagrams_update_policy
  on storage.objects
  for update
  to authenticated
  using (
    bucket_id = 'mcq-diagrams'
    and public.has_admin_role(array['super_admin', 'editor', 'reviewer'])
  )
  with check (
    bucket_id = 'mcq-diagrams'
    and public.has_admin_role(array['super_admin', 'editor', 'reviewer'])
  );

drop policy if exists mcq_diagrams_delete_policy on storage.objects;
create policy mcq_diagrams_delete_policy
  on storage.objects
  for delete
  to authenticated
  using (
    bucket_id = 'mcq-diagrams'
    and public.has_admin_role(array['super_admin', 'editor'])
  );

-- 3. Transactional save RPC (PostgREST: POST /rest/v1/rpc/save_mcq_studio_item).
-- SECURITY DEFINER runs in one atomic transaction: stimulus upsert + question
-- insert/update + version bump. Mirrors the 0003 role/review gates.
create or replace function public.save_mcq_studio_item(p_payload jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public, pg_temp
as $$
declare
  v_id uuid := nullif(p_payload->>'id', '')::uuid;
  v_question_type text := coalesce(p_payload->>'question_type', 'simple');
  v_status text := coalesce(p_payload->>'status', 'draft');
  v_is_verified boolean := coalesce((p_payload->>'is_verified')::boolean, false);
  v_subject_id bigint;
  v_chapter_id bigint;
  v_topic_id bigint;
  v_statements jsonb;
  v_options jsonb;
  v_stimulus jsonb := nullif(p_payload->'stimulus', 'null'::jsonb);
  v_stimulus_id uuid;
  v_stimulus_sid uuid;
  v_existing_status text;
  v_existing_verified boolean;
  v_question public.mcq_questions%rowtype;
  v_stimulus_row public.question_stimuli%rowtype;
begin
  -- Authorization (matches 0003 admin RLS).
  if not public.has_admin_role(array['super_admin', 'editor', 'reviewer']) then
    raise exception 'Forbidden: admin role required to save MCQ studio items'
      using errcode = '42501';
  end if;

  v_subject_id := (p_payload->>'subject_id')::bigint;
  v_chapter_id := (p_payload->>'chapter_id')::bigint;
  v_topic_id := nullif(p_payload->>'topic_id', '')::bigint;
  v_statements := case
    when jsonb_typeof(p_payload->'statements') = 'array' then p_payload->'statements'
    else null
  end;
  v_options := p_payload->'options';

  if v_id is not null then
    select status, is_verified into v_existing_status, v_existing_verified
      from public.mcq_questions
      where id = v_id;
    if not found then
      raise exception 'Question not found: %', v_id using errcode = '22023';
    end if;
  end if;

  -- Editor review gate (0003): editors never publish/verify and never touch
  -- already published/verified rows.
  if public.has_admin_role(array['editor'])
     and not public.has_admin_role(array['super_admin', 'reviewer']) then
    if v_status = 'published' or v_is_verified then
      raise exception 'Forbidden: editors cannot publish or verify MCQs'
        using errcode = '42501';
    end if;
    if v_id is not null
       and (v_existing_status = 'published' or v_existing_verified) then
      raise exception 'Forbidden: published/verified MCQs are frozen for editors'
        using errcode = '42501';
    end if;
  end if;

  -- Reviewers align with the 0003 INSERT policy: super_admin + editor only.
  if v_id is null
     and public.has_admin_role(array['reviewer'])
     and not public.has_admin_role(array['super_admin', 'editor']) then
    raise exception 'Forbidden: reviewers cannot create new MCQs'
      using errcode = '42501';
  end if;

  if v_question_type not in ('simple', 'multiple_completion', 'stimulus') then
    raise exception 'Invalid question_type: %', v_question_type
      using errcode = '22023';
  end if;

  if nullif(p_payload->>'title', '') is null then
    raise exception 'title is required' using errcode = '22023';
  end if;

  -- Context consistency: chapter must belong to the subject, topic to the chapter.
  if not exists (
    select 1 from public.chapters c
      where c.id = v_chapter_id and c.subject_id = v_subject_id
  ) then
    raise exception 'chapter_id % does not belong to subject_id %', v_chapter_id, v_subject_id
      using errcode = '22023';
  end if;

  if v_topic_id is not null and not exists (
    select 1 from public.topics t
      where t.id = v_topic_id and t.chapter_id = v_chapter_id
  ) then
    raise exception 'topic_id % does not belong to chapter_id %', v_topic_id, v_chapter_id
      using errcode = '22023';
  end if;

  -- Options: >= 2 {key, text} entries, unique non-null keys, correct_option
  -- must match a non-empty option.
  if jsonb_typeof(v_options) <> 'array' or jsonb_array_length(v_options) < 2 then
    raise exception 'options must be a JSON array with at least 2 entries'
      using errcode = '22023';
  end if;

  if exists (select 1 from jsonb_array_elements(v_options) as o where o->>'key' is null)
     or (
       select count(distinct o->>'key') from jsonb_array_elements(v_options) as o
     ) <> jsonb_array_length(v_options) then
    raise exception 'option keys must be non-null and unique'
      using errcode = '22023';
  end if;

  if not exists (
    select 1 from jsonb_array_elements(v_options) as o
      where o->>'key' = p_payload->>'correct_option'
        and coalesce(o->>'text', '') <> ''
  ) then
    raise exception 'correct_option must match a non-empty option'
      using errcode = '22023';
  end if;

  -- Stimulus handling (atomic in the same transaction).
  if v_question_type = 'stimulus' then
    if v_stimulus is null or jsonb_typeof(v_stimulus) <> 'object' then
      raise exception 'stimulus payload required for stimulus questions'
        using errcode = '22023';
    end if;
    v_stimulus_sid := nullif(v_stimulus->>'id', '')::uuid;
    if v_stimulus_sid is not null and (v_stimulus ? 'content_bn') then
      update public.question_stimuli
        set chapter_id = v_chapter_id,
            topic_id = v_topic_id,
            content_bn = coalesce(v_stimulus->>'content_bn', ''),
            media_url = nullif(v_stimulus->>'media_url', '')
        where id = v_stimulus_sid
        returning * into v_stimulus_row;
      if not found then
        raise exception 'Stimulus not found: %', v_stimulus_sid
          using errcode = '22023';
      end if;
      v_stimulus_id := v_stimulus_row.id;
    elsif v_stimulus_sid is not null then
      select * into v_stimulus_row
        from public.question_stimuli
        where id = v_stimulus_sid;
      if not found then
        raise exception 'Stimulus not found: %', v_stimulus_sid
          using errcode = '22023';
      end if;
      v_stimulus_id := v_stimulus_sid;
    else
      insert into public.question_stimuli (chapter_id, topic_id, content_bn, media_url)
        values (
          v_chapter_id,
          v_topic_id,
          coalesce(v_stimulus->>'content_bn', ''),
          nullif(v_stimulus->>'media_url', '')
        )
        returning * into v_stimulus_row;
      v_stimulus_id := v_stimulus_row.id;
    end if;
  else
    v_stimulus_id := null;
  end if;

  -- Create vs update (update bumps version atomically).
  if v_id is null then
    insert into public.mcq_questions (
      external_code, subject_id, chapter_id, topic_id, stimulus_id, question_type,
      title, statements, options, correct_option, explanation, difficulty,
      source_type, board_id, exam_year, rights_status, status, is_verified, version
    ) values (
      nullif(p_payload->>'external_code', ''),
      v_subject_id, v_chapter_id, v_topic_id, v_stimulus_id, v_question_type,
      p_payload->>'title', v_statements, v_options, p_payload->>'correct_option',
      nullif(p_payload->>'explanation', ''),
      coalesce(p_payload->>'difficulty', 'l2'),
      coalesce(p_payload->>'source_type', 'curated'),
      nullif(p_payload->>'board_id', '')::uuid,
      nullif(p_payload->>'exam_year', '')::integer,
      coalesce(p_payload->>'rights_status', 'internal'),
      v_status, v_is_verified, 1
    )
    returning * into v_question;
  else
    update public.mcq_questions
      set external_code = nullif(p_payload->>'external_code', ''),
          subject_id = v_subject_id,
          chapter_id = v_chapter_id,
          topic_id = v_topic_id,
          stimulus_id = v_stimulus_id,
          question_type = v_question_type,
          title = p_payload->>'title',
          statements = v_statements,
          options = v_options,
          correct_option = p_payload->>'correct_option',
          explanation = nullif(p_payload->>'explanation', ''),
          difficulty = coalesce(p_payload->>'difficulty', 'l2'),
          source_type = coalesce(p_payload->>'source_type', 'curated'),
          board_id = nullif(p_payload->>'board_id', '')::uuid,
          exam_year = nullif(p_payload->>'exam_year', '')::integer,
          rights_status = coalesce(p_payload->>'rights_status', 'internal'),
          status = v_status,
          is_verified = v_is_verified,
          version = public.mcq_questions.version + 1
      where id = v_id
      returning * into v_question;
  end if;

  return jsonb_build_object(
    'question', to_jsonb(v_question),
    'stimulus', case when v_stimulus_id is null then null else to_jsonb(v_stimulus_row) end
  );
end;
$$;

revoke all on function public.save_mcq_studio_item(jsonb) from public;
grant execute on function public.save_mcq_studio_item(jsonb) to authenticated;
