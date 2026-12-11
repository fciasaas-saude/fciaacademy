-- ============================================================================
-- FCIA Academy — Consolidated Production Schema (22 tables + RLS + RPCs + Buckets)
-- Target: External Supabase (Conta 4)
-- Sources: docs/MIGRACAO_ESTADO_ATUAL.sql + supabase/migrations/20261002* fixes
-- ============================================================================

BEGIN;

-- 1. Extensions & Enums
CREATE SCHEMA IF NOT EXISTS extensions;
CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS "uuid-ossp" WITH SCHEMA extensions;
DO $$ BEGIN
  CREATE TYPE public.app_role AS ENUM ('admin', 'aluno');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

-- 2. Tables (20 core tables)
CREATE TABLE IF NOT EXISTS public.plans (
  id text NOT NULL,
  name text NOT NULL,
  price numeric(10,2) NOT NULL DEFAULT 0,
  features jsonb NOT NULL DEFAULT '[]'::jsonb,
  sort_order integer NOT NULL DEFAULT 0,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT plans_pkey PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.achievements (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  code text NOT NULL,
  title text NOT NULL,
  description text NOT NULL,
  icon text NOT NULL DEFAULT 'Trophy'::text,
  xp_reward integer NOT NULL DEFAULT 0,
  sort_order integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT achievements_pkey PRIMARY KEY (id),
  CONSTRAINT achievements_code_key UNIQUE (code)
);

CREATE TABLE IF NOT EXISTS public.certificate_settings (
  id integer NOT NULL DEFAULT 1,
  institution_name text NOT NULL DEFAULT 'FCIA Academy'::text,
  legal_name text NOT NULL DEFAULT 'FCIA Academy'::text,
  cnpj text,
  issuer_name text NOT NULL DEFAULT 'Fernando Cabral'::text,
  issuer_role text NOT NULL DEFAULT 'CEO & Founder — FCIA'::text,
  validation_base_url text NOT NULL DEFAULT 'https://fciaacademy.vercel.app/validar-certificado'::text,
  logo_url text,
  signature_image_url text,
  certificate_title text NOT NULL DEFAULT 'Certificado de Conclusão'::text,
  body_template text NOT NULL DEFAULT 'A FCIA Academy certifica que {{student_name}} concluiu com aproveitamento o curso livre de capacitação e atualização profissional {{course_title}}, com carga horária total de {{workload_hours}} horas, concluído em {{completion_date}}.'::text,
  legal_footer text NOT NULL DEFAULT 'Curso livre de capacitação e atualização profissional, sem equivalência a diploma de curso técnico, graduação ou pós-graduação, e sem declaração de reconhecimento pelo MEC.'::text,
  min_score numeric(5,2) NOT NULL DEFAULT 70,
  auto_issue boolean NOT NULL DEFAULT true,
  updated_at timestamptz NOT NULL DEFAULT now(),
  template_key text NOT NULL DEFAULT 'dark_premium_tech'::text,
  CONSTRAINT certificate_settings_pkey PRIMARY KEY (id),
  CONSTRAINT certificate_settings_id_check CHECK ((id = 1)),
  CONSTRAINT certificate_settings_template_key_check CHECK ((template_key = ANY (ARRAY['executive_tech'::text, 'dark_premium_tech'::text, 'editorial_prestige'::text])))
);

CREATE TABLE IF NOT EXISTS public.tracks (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  slug text NOT NULL,
  title text NOT NULL,
  description text NOT NULL,
  tag text NOT NULL,
  level text NOT NULL,
  hours text NOT NULL,
  modules integer NOT NULL DEFAULT 0,
  icon text NOT NULL DEFAULT 'Sparkles'::text,
  outcomes text[] NOT NULL DEFAULT '{}'::text[],
  sort_order integer NOT NULL DEFAULT 0,
  is_published boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  required_plan text NOT NULL DEFAULT 'free'::text,
  CONSTRAINT tracks_pkey PRIMARY KEY (id),
  CONSTRAINT tracks_slug_key UNIQUE (slug),
  CONSTRAINT tracks_required_plan_check CHECK ((required_plan = ANY (ARRAY['free'::text, 'starter'::text, 'pro'::text, 'expert'::text, 'teste'::text])))
);

CREATE TABLE IF NOT EXISTS public.gateway_events (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  provider text NOT NULL,
  event_id text NOT NULL,
  event_type text,
  payment_id text,
  processed_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT gateway_events_pkey PRIMARY KEY (id),
  CONSTRAINT gateway_events_provider_event_id_key UNIQUE (provider, event_id)
);

CREATE TABLE IF NOT EXISTS public.profiles (
  id uuid NOT NULL,
  full_name text,
  avatar_url text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  xp integer NOT NULL DEFAULT 0,
  level text NOT NULL DEFAULT 'Iniciante'::text,
  streak integer NOT NULL DEFAULT 0,
  last_login_at timestamptz,
  status text NOT NULL DEFAULT 'active'::text,
  plan text NOT NULL DEFAULT 'free'::text,
  bio text,
  linkedin_url text,
  cpf_cnpj text,
  CONSTRAINT profiles_pkey PRIMARY KEY (id),
  CONSTRAINT profiles_plan_check CHECK ((plan = ANY (ARRAY['free'::text, 'pro'::text]))),
  CONSTRAINT profiles_status_check CHECK ((status = ANY (ARRAY['active'::text, 'suspended'::text]))),
  CONSTRAINT profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.user_roles (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  role public.app_role NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT user_roles_pkey PRIMARY KEY (id),
  CONSTRAINT user_roles_user_id_role_key UNIQUE (user_id, role),
  CONSTRAINT user_roles_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.courses (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  track_id uuid NOT NULL,
  slug text NOT NULL,
  title text NOT NULL,
  description text NOT NULL,
  duration_minutes integer NOT NULL DEFAULT 0,
  level text NOT NULL DEFAULT 'Iniciante'::text,
  cover_url text,
  sort_order integer NOT NULL DEFAULT 0,
  is_published boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  workload_hours integer NOT NULL DEFAULT 0,
  price numeric(12,2) NOT NULL DEFAULT 0,
  certificate_enabled boolean NOT NULL DEFAULT true,
  allow_pdf_download boolean NOT NULL DEFAULT false,
  is_free boolean NOT NULL DEFAULT false,
  full_pdf_path text,
  product_type text NOT NULL DEFAULT 'course'::text,
  delivery_url text,
  CONSTRAINT courses_pkey PRIMARY KEY (id),
  CONSTRAINT courses_slug_key UNIQUE (slug),
  CONSTRAINT courses_product_type_check CHECK ((product_type = ANY (ARRAY['course'::text, 'ebook'::text]))),
  CONSTRAINT courses_track_id_fkey FOREIGN KEY (track_id) REFERENCES tracks(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.modules (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  course_id uuid NOT NULL,
  slug text NOT NULL,
  title text NOT NULL,
  description text NOT NULL DEFAULT ''::text,
  content_type text NOT NULL DEFAULT 'video'::text,
  content_url text,
  content_text text,
  duration_minutes integer NOT NULL DEFAULT 0,
  sort_order integer NOT NULL DEFAULT 0,
  is_published boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  video_url text,
  pdf_path text,
  pdf_file_name text,
  pdf_file_size bigint,
  pdf_mime_type text,
  pdf_uploaded_at timestamptz,
  pdf_total_pages integer,
  intro_video_path text,
  intro_video_duration_seconds integer,
  intro_video_poster_path text,
  complementary_content text,
  CONSTRAINT modules_pkey PRIMARY KEY (id),
  CONSTRAINT modules_course_id_slug_key UNIQUE (course_id, slug),
  CONSTRAINT modules_content_type_check CHECK ((content_type = ANY (ARRAY['video'::text, 'pdf'::text, 'text'::text]))),
  CONSTRAINT modules_course_id_fkey FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.questions (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  module_id uuid NOT NULL,
  question text NOT NULL,
  type text NOT NULL DEFAULT 'multiple_choice'::text,
  options jsonb NOT NULL DEFAULT '[]'::jsonb,
  correct_answer text NOT NULL,
  explanation text,
  sort_order integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  course_id uuid,
  difficulty text NOT NULL DEFAULT 'medium'::text,
  topic text,
  source_type text NOT NULL DEFAULT 'manual'::text,
  status text NOT NULL DEFAULT 'approved'::text,
  times_used integer NOT NULL DEFAULT 0,
  last_used_at timestamptz,
  CONSTRAINT questions_pkey PRIMARY KEY (id),
  CONSTRAINT questions_difficulty_check CHECK ((difficulty = ANY (ARRAY['easy'::text, 'medium'::text, 'hard'::text]))),
  CONSTRAINT questions_source_type_check CHECK ((source_type = ANY (ARRAY['apostila'::text, 'modulo'::text, 'curso'::text, 'ai'::text, 'manual'::text]))),
  CONSTRAINT questions_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'approved'::text, 'archived'::text]))),
  CONSTRAINT questions_type_check CHECK ((type = ANY (ARRAY['multiple_choice'::text, 'true_false'::text]))),
  CONSTRAINT questions_course_id_fkey FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE CASCADE,
  CONSTRAINT questions_module_id_fkey FOREIGN KEY (module_id) REFERENCES modules(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.course_bonuses (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  course_id uuid NOT NULL,
  slug text NOT NULL,
  title text NOT NULL,
  subtitle text,
  value_label text,
  description text NOT NULL,
  pdf_path text,
  cover_url text,
  sort_order integer NOT NULL DEFAULT 0,
  is_published boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT course_bonuses_pkey PRIMARY KEY (id),
  CONSTRAINT course_bonuses_course_id_slug_key UNIQUE (course_id, slug),
  CONSTRAINT course_bonuses_course_id_fkey FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.enrollments (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  course_id uuid NOT NULL,
  track_id uuid,
  plan_at_enrollment text NOT NULL DEFAULT 'free'::text,
  started_at timestamptz NOT NULL DEFAULT now(),
  last_accessed_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT enrollments_pkey PRIMARY KEY (id),
  CONSTRAINT enrollments_user_id_course_id_key UNIQUE (user_id, course_id),
  CONSTRAINT enrollments_course_id_fkey FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE CASCADE,
  CONSTRAINT enrollments_track_id_fkey FOREIGN KEY (track_id) REFERENCES tracks(id) ON DELETE SET NULL,
  CONSTRAINT enrollments_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.subscriptions (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  plan_id text NOT NULL,
  status text NOT NULL DEFAULT 'active'::text,
  provider text,
  provider_subscription_id text,
  started_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz,
  canceled_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT subscriptions_pkey PRIMARY KEY (id),
  CONSTRAINT subscriptions_status_check CHECK ((status = ANY (ARRAY['active'::text, 'canceled'::text, 'expired'::text, 'trialing'::text, 'past_due'::text]))),
  CONSTRAINT subscriptions_plan_id_fkey FOREIGN KEY (plan_id) REFERENCES plans(id),
  CONSTRAINT subscriptions_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.payments (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  course_id uuid,
  plan_id text NOT NULL,
  provider text NOT NULL DEFAULT 'asaas'::text,
  provider_payment_id text NOT NULL,
  status text NOT NULL DEFAULT 'pending'::text,
  amount numeric(12,2) NOT NULL,
  currency text NOT NULL DEFAULT 'BRL'::text,
  billing_type text NOT NULL DEFAULT 'PIX'::text,
  pix_qr_code text,
  pix_copy_paste text,
  invoice_url text,
  due_date date,
  paid_at timestamptz,
  raw_payload jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT payments_pkey PRIMARY KEY (id),
  CONSTRAINT payments_provider_provider_payment_id_key UNIQUE (provider, provider_payment_id),
  CONSTRAINT payments_amount_check CHECK ((amount >= (0)::numeric)),
  CONSTRAINT payments_billing_type_check CHECK ((billing_type = 'PIX'::text)),
  CONSTRAINT payments_currency_check CHECK ((currency = 'BRL'::text)),
  CONSTRAINT payments_provider_check CHECK ((provider = 'asaas'::text)),
  CONSTRAINT payments_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'received'::text, 'confirmed'::text, 'overdue'::text, 'refunded'::text, 'chargeback'::text, 'cancelled'::text, 'failed'::text]))),
  CONSTRAINT payments_course_id_fkey FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE SET NULL,
  CONSTRAINT payments_plan_id_fkey FOREIGN KEY (plan_id) REFERENCES plans(id),
  CONSTRAINT payments_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.module_progress (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  module_id uuid NOT NULL,
  course_id uuid NOT NULL,
  completed boolean NOT NULL DEFAULT false,
  progress_seconds integer NOT NULL DEFAULT 0,
  completed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT module_progress_pkey PRIMARY KEY (id),
  CONSTRAINT module_progress_user_id_module_id_key UNIQUE (user_id, module_id),
  CONSTRAINT module_progress_course_id_fkey FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE CASCADE,
  CONSTRAINT module_progress_module_id_fkey FOREIGN KEY (module_id) REFERENCES modules(id) ON DELETE CASCADE,
  CONSTRAINT module_progress_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.quiz_attempts (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  module_id uuid NOT NULL,
  course_id uuid,
  score numeric(5,2) NOT NULL DEFAULT 0,
  total_questions integer NOT NULL DEFAULT 0,
  correct_count integer NOT NULL DEFAULT 0,
  answers jsonb NOT NULL DEFAULT '[]'::jsonb,
  passed boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT quiz_attempts_pkey PRIMARY KEY (id),
  CONSTRAINT quiz_attempts_course_id_fkey FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE CASCADE,
  CONSTRAINT quiz_attempts_module_id_fkey FOREIGN KEY (module_id) REFERENCES modules(id) ON DELETE CASCADE,
  CONSTRAINT quiz_attempts_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.certificates (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  course_id uuid NOT NULL,
  validation_code text NOT NULL DEFAULT upper(replace((gen_random_uuid())::text, '-'::text, ''::text)),
  pdf_url text,
  issued_at timestamptz NOT NULL DEFAULT now(),
  revoked_at timestamptz,
  student_name_snapshot text,
  course_title_snapshot text,
  workload_hours_snapshot integer,
  completion_date date,
  verification_url text,
  status text NOT NULL DEFAULT 'issued'::text,
  CONSTRAINT certificates_pkey PRIMARY KEY (id),
  CONSTRAINT certificates_user_id_course_id_key UNIQUE (user_id, course_id),
  CONSTRAINT certificates_validation_code_key UNIQUE (validation_code),
  CONSTRAINT certificates_status_check CHECK ((status = ANY (ARRAY['issued'::text, 'revoked'::text]))),
  CONSTRAINT certificates_course_id_fkey FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE CASCADE,
  CONSTRAINT certificates_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.xp_log (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  amount integer NOT NULL,
  reason text NOT NULL,
  reference_id uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT xp_log_pkey PRIMARY KEY (id),
  CONSTRAINT xp_log_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.user_achievements (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  achievement_id uuid NOT NULL,
  unlocked_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT user_achievements_pkey PRIMARY KEY (id),
  CONSTRAINT user_achievements_user_id_achievement_id_key UNIQUE (user_id, achievement_id),
  CONSTRAINT user_achievements_achievement_id_fkey FOREIGN KEY (achievement_id) REFERENCES achievements(id) ON DELETE CASCADE,
  CONSTRAINT user_achievements_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.bonus_downloads (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  bonus_id uuid NOT NULL,
  downloaded_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT bonus_downloads_pkey PRIMARY KEY (id),
  CONSTRAINT bonus_downloads_bonus_id_fkey FOREIGN KEY (bonus_id) REFERENCES course_bonuses(id) ON DELETE CASCADE,
  CONSTRAINT bonus_downloads_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

-- 2b. Bonus Campaign Infrastructure (from 20261002135200)
CREATE TABLE IF NOT EXISTS public.bonus_campaigns (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  slug text NOT NULL UNIQUE,
  name text NOT NULL,
  bonus_type text NOT NULL,
  bonus_target uuid NOT NULL REFERENCES public.courses(id),
  max_allocations integer NOT NULL DEFAULT 10 CHECK (max_allocations > 0),
  allocated_count integer NOT NULL DEFAULT 0 CHECK (allocated_count >= 0 AND allocated_count <= max_allocations),
  starts_at timestamptz NOT NULL DEFAULT now(),
  ends_at timestamptz,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (ends_at IS NULL OR ends_at > starts_at)
);

CREATE TABLE IF NOT EXISTS public.bonus_allocations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  campaign_id uuid NOT NULL REFERENCES public.bonus_campaigns(id) ON DELETE CASCADE,
  payment_id uuid NOT NULL REFERENCES public.payments(id),
  user_id uuid NOT NULL REFERENCES auth.users(id),
  course_id uuid NOT NULL REFERENCES public.courses(id),
  bonus_type text NOT NULL,
  position integer NOT NULL CHECK (position > 0),
  status text NOT NULL DEFAULT 'granted' CHECK (status IN ('granted', 'revoked')),
  allocated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (campaign_id, payment_id),
  UNIQUE (campaign_id, user_id),
  UNIQUE (campaign_id, position)
);

-- 3. Indexes
CREATE INDEX IF NOT EXISTS idx_bonus_downloads_bonus ON public.bonus_downloads USING btree (bonus_id, downloaded_at DESC);
CREATE INDEX IF NOT EXISTS idx_bonus_downloads_user ON public.bonus_downloads USING btree (user_id, downloaded_at DESC);
CREATE INDEX IF NOT EXISTS idx_certificates_code ON public.certificates USING btree (validation_code);
CREATE INDEX IF NOT EXISTS idx_certificates_user ON public.certificates USING btree (user_id);
CREATE INDEX IF NOT EXISTS idx_course_bonuses_course ON public.course_bonuses USING btree (course_id) WHERE is_published;
CREATE INDEX IF NOT EXISTS idx_courses_published ON public.courses USING btree (is_published);
CREATE INDEX IF NOT EXISTS idx_courses_track_id ON public.courses USING btree (track_id);
CREATE INDEX IF NOT EXISTS idx_enrollments_course ON public.enrollments USING btree (course_id);
CREATE INDEX IF NOT EXISTS idx_enrollments_user ON public.enrollments USING btree (user_id);
CREATE INDEX IF NOT EXISTS idx_progress_user_course ON public.module_progress USING btree (user_id, course_id);
CREATE INDEX IF NOT EXISTS idx_modules_course ON public.modules USING btree (course_id);
CREATE INDEX IF NOT EXISTS idx_payments_course ON public.payments USING btree (course_id);
CREATE INDEX IF NOT EXISTS idx_payments_plan ON public.payments USING btree (plan_id);
CREATE INDEX IF NOT EXISTS idx_payments_provider_payment ON public.payments USING btree (provider, provider_payment_id);
CREATE INDEX IF NOT EXISTS idx_payments_status ON public.payments USING btree (status);
CREATE INDEX IF NOT EXISTS idx_payments_user_created ON public.payments USING btree (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_questions_course_status ON public.questions USING btree (course_id, status);
CREATE INDEX IF NOT EXISTS idx_questions_difficulty ON public.questions USING btree (difficulty);
CREATE INDEX IF NOT EXISTS idx_questions_module ON public.questions USING btree (module_id);
CREATE INDEX IF NOT EXISTS idx_questions_module_status ON public.questions USING btree (module_id, status);
CREATE INDEX IF NOT EXISTS idx_quiz_attempts_user_module ON public.quiz_attempts USING btree (user_id, module_id);
CREATE INDEX IF NOT EXISTS idx_subscriptions_active ON public.subscriptions USING btree (user_id, status);
CREATE INDEX IF NOT EXISTS idx_subscriptions_user ON public.subscriptions USING btree (user_id);
CREATE INDEX IF NOT EXISTS idx_xp_log_user_created ON public.xp_log USING btree (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS bonus_allocations_user_id_idx ON public.bonus_allocations(user_id);
CREATE INDEX IF NOT EXISTS bonus_allocations_payment_id_idx ON public.bonus_allocations(payment_id);

-- 4. Functions (36 core + 2 bonus)
CREATE OR REPLACE FUNCTION public.set_updated_at()
  RETURNS trigger
  LANGUAGE plpgsql
  SET search_path TO 'public'
 AS $function$
 BEGIN
   NEW.updated_at = now();
   RETURN NEW;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.plan_rank(_plan text)
  RETURNS integer
  LANGUAGE sql
  IMMUTABLE
 AS $function$
   SELECT CASE _plan
     WHEN 'free' THEN 0
     WHEN 'starter' THEN 1
     WHEN 'pro' THEN 2
     WHEN 'expert' THEN 3
     WHEN 'teste' THEN 99
     ELSE 0
   END;
 $function$;

CREATE OR REPLACE FUNCTION public.compute_level(_xp integer)
  RETURNS text
  LANGUAGE sql
  IMMUTABLE
 AS $function$
   SELECT CASE
     WHEN _xp >= 2500 THEN 'Mestre FCIA'
     WHEN _xp >= 1000 THEN 'Especialista'
     WHEN _xp >= 500 THEN 'Praticante'
     WHEN _xp >= 200 THEN 'Explorador'
     ELSE 'Iniciante'
   END
 $function$;

CREATE OR REPLACE FUNCTION public.sync_profile_level()
  RETURNS trigger
  LANGUAGE plpgsql
  SET search_path TO 'public'
 AS $function$
 BEGIN
   NEW.level := public.compute_level(NEW.xp);
   RETURN NEW;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.sync_certificate_status()
  RETURNS trigger
  LANGUAGE plpgsql
  SET search_path TO 'public'
 AS $function$
 BEGIN
   IF NEW.revoked_at IS NOT NULL THEN NEW.status := 'revoked';
   ELSE NEW.status := COALESCE(NEW.status,'issued');
   END IF;
   RETURN NEW;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.has_role(_user_id uuid, _role app_role)
  RETURNS boolean
  LANGUAGE sql
  STABLE SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
   SELECT EXISTS (
     SELECT 1 FROM public.user_roles
     WHERE user_id = _user_id AND role = _role
   )
 $function$;

CREATE OR REPLACE FUNCTION public.current_plan(_user uuid)
  RETURNS text
  LANGUAGE sql
  STABLE SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
   SELECT COALESCE((
     SELECT plan_id FROM public.subscriptions
     WHERE user_id = _user
       AND status = 'active'
       AND (expires_at IS NULL OR expires_at > now())
     ORDER BY started_at DESC
     LIMIT 1
   ), 'free');
 $function$;

CREATE OR REPLACE FUNCTION public.can_access_track(_user uuid, _track uuid)
  RETURNS boolean
  LANGUAGE sql
  STABLE SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
   SELECT public.plan_rank(public.current_plan(_user)) >= public.plan_rank(
     COALESCE((SELECT required_plan FROM public.tracks WHERE id = _track), 'free')
   );
 $function$;

CREATE OR REPLACE FUNCTION public.has_course_access(_user uuid, _course uuid)
  RETURNS boolean
  LANGUAGE plpgsql
  STABLE SECURITY DEFINER
  SET search_path TO 'public', 'pg_temp'
 AS $function$
 DECLARE
   v_is_published boolean;
   v_is_free boolean;
   v_price numeric;
 BEGIN
   IF _user IS NULL OR _course IS NULL THEN
     RETURN false;
   END IF;
   -- Admin sempre passa
   IF public.has_role(_user, 'admin'::public.app_role) THEN
     RETURN true;
   END IF;
   SELECT c.is_published, COALESCE(c.is_free, false), COALESCE(c.price, 0)
     INTO v_is_published, v_is_free, v_price
     FROM public.courses c
    WHERE c.id = _course;
   IF NOT FOUND OR v_is_published IS NOT TRUE THEN
     RETURN false;
   END IF;
   -- Curso realmente gratuito
   IF v_is_free = true OR v_price = 0 THEN
     RETURN true;
   END IF;
   -- Curso pago: exige enrollment do próprio usuário
   RETURN EXISTS (
     SELECT 1
       FROM public.enrollments e
      WHERE e.user_id = _user
        AND e.course_id = _course
   );
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.award_xp(_user uuid, _amount integer, _reason text, _ref uuid)
  RETURNS void
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 BEGIN
   IF _amount = 0 THEN RETURN; END IF;
   INSERT INTO public.xp_log (user_id, amount, reason, reference_id)
   VALUES (_user, _amount, _reason, _ref);
   UPDATE public.profiles SET xp = xp + _amount, updated_at = now() WHERE id = _user;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.check_achievements(_user uuid)
  RETURNS void
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 DECLARE
   v_modules_done INTEGER;
   v_streak INTEGER;
   v_xp INTEGER;
   v_perfect_streak INTEGER := 0;
   v_track_complete BOOLEAN := false;
   r RECORD;
 BEGIN
   SELECT COUNT(*) INTO v_modules_done FROM public.module_progress WHERE user_id = _user AND completed = true;
   SELECT COALESCE(streak,0), COALESCE(xp,0) INTO v_streak, v_xp FROM public.profiles WHERE id = _user;
   -- Perfeccionista: streak atual de quizzes 100% (últimas tentativas por módulo)
   FOR r IN
     SELECT DISTINCT ON (module_id) module_id, score, created_at
       FROM public.quiz_attempts
       WHERE user_id = _user
       ORDER BY module_id, created_at DESC
   LOOP
     IF r.score = 100 THEN
       v_perfect_streak := v_perfect_streak + 1;
     END IF;
   END LOOP;
   -- Trilheiro: existe alguma trilha em que TODOS os cursos publicados foram certificados?
   SELECT EXISTS (
     SELECT 1
     FROM public.tracks t
     WHERE (
       SELECT COUNT(*) FROM public.courses c WHERE c.track_id = t.id AND c.is_published
     ) > 0
     AND NOT EXISTS (
       SELECT 1 FROM public.courses c
       WHERE c.track_id = t.id AND c.is_published
         AND NOT EXISTS (
           SELECT 1 FROM public.certificates ce
           WHERE ce.user_id = _user AND ce.course_id = c.id AND ce.revoked_at IS NULL
         )
     )
   ) INTO v_track_complete;
   IF v_modules_done >= 1 THEN
     INSERT INTO public.user_achievements (user_id, achievement_id)
       SELECT _user, id FROM public.achievements WHERE code = 'first_step'
       ON CONFLICT DO NOTHING;
   END IF;
   IF v_streak >= 7 THEN
     INSERT INTO public.user_achievements (user_id, achievement_id)
       SELECT _user, id FROM public.achievements WHERE code = 'full_week'
       ON CONFLICT DO NOTHING;
   END IF;
   IF v_perfect_streak >= 3 THEN
     INSERT INTO public.user_achievements (user_id, achievement_id)
       SELECT _user, id FROM public.achievements WHERE code = 'perfectionist'
       ON CONFLICT DO NOTHING;
   END IF;
   IF v_track_complete THEN
     INSERT INTO public.user_achievements (user_id, achievement_id)
       SELECT _user, id FROM public.achievements WHERE code = 'trailblazer'
       ON CONFLICT DO NOTHING;
   END IF;
   IF v_xp >= 2500 THEN
     INSERT INTO public.user_achievements (user_id, achievement_id)
       SELECT _user, id FROM public.achievements WHERE code = 'master_fcia'
       ON CONFLICT DO NOTHING;
   END IF;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.admin_list_payments()
  RETURNS TABLE(id uuid, user_id uuid, email text, full_name text, course_id uuid, course_title text, plan_id text, provider text, provider_payment_id text, status text, amount numeric, currency text, billing_type text, invoice_url text, due_date date, paid_at timestamp with time zone, created_at timestamp with time zone)
  LANGUAGE plpgsql
  STABLE SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 BEGIN
   IF NOT public.has_role(auth.uid(),'admin') THEN
     RAISE EXCEPTION 'Forbidden';
   END IF;
   RETURN QUERY
     SELECT p.id,
            p.user_id,
            u.email::TEXT,
            pr.full_name,
            p.course_id,
            c.title,
            p.plan_id,
            p.provider,
            p.provider_payment_id,
            p.status,
            p.amount,
            p.currency,
            p.billing_type,
            p.invoice_url,
            p.due_date,
            p.paid_at,
            p.created_at
     FROM public.payments p
     LEFT JOIN auth.users u ON u.id = p.user_id
     LEFT JOIN public.profiles pr ON pr.id = p.user_id
     LEFT JOIN public.courses c ON c.id = p.course_id
     ORDER BY p.created_at DESC;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.admin_list_users()
  RETURNS TABLE(id uuid, email text, full_name text, avatar_url text, status text, plan text, xp integer, level text, streak integer, role text, created_at timestamp with time zone, certificates_count bigint)
  LANGUAGE plpgsql
  STABLE SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 BEGIN
   IF NOT public.has_role(auth.uid(),'admin') THEN
     RAISE EXCEPTION 'Forbidden';
   END IF;
   RETURN QUERY
     SELECT p.id, u.email::TEXT, p.full_name, p.avatar_url, p.status, p.plan,
            p.xp, p.level, p.streak,
            COALESCE((SELECT r.role::TEXT FROM public.user_roles r WHERE r.user_id = p.id LIMIT 1), 'aluno'),
            p.created_at,
            (SELECT COUNT(*) FROM public.certificates c WHERE c.user_id = p.id)
     FROM public.profiles p
     LEFT JOIN auth.users u ON u.id = p.id
     ORDER BY p.created_at DESC;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.admin_metrics()
  RETURNS TABLE(total_students bigint, active_courses bigint, certificates_issued bigint, courses_completed bigint, approval_rate numeric)
  LANGUAGE plpgsql
  STABLE SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 DECLARE
   v_attempts BIGINT;
   v_passed BIGINT;
 BEGIN
   IF NOT public.has_role(auth.uid(),'admin') THEN
     RAISE EXCEPTION 'Forbidden';
   END IF;
   SELECT COUNT(*) INTO v_attempts FROM public.quiz_attempts;
   SELECT COUNT(*) INTO v_passed FROM public.quiz_attempts WHERE passed = true;
   RETURN QUERY SELECT
     (SELECT COUNT(*) FROM public.profiles)::BIGINT,
     (SELECT COUNT(*) FROM public.courses WHERE is_published)::BIGINT,
     (SELECT COUNT(*) FROM public.certificates WHERE revoked_at IS NULL)::BIGINT,
     (SELECT COUNT(DISTINCT (user_id, course_id)) FROM public.certificates WHERE revoked_at IS NULL)::BIGINT,
     CASE WHEN v_attempts = 0 THEN 0
          ELSE ROUND((v_passed::NUMERIC / v_attempts::NUMERIC) * 100, 1)
     END;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.assemble_exam(_course_id uuid, _size integer DEFAULT 10)
  RETURNS SETOF questions
  LANGUAGE plpgsql
  STABLE SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 DECLARE
   v_user UUID := auth.uid();
   v_last_ids UUID[];
   v_elig RECORD;
 BEGIN
   IF v_user IS NULL THEN
     RAISE EXCEPTION 'not_authenticated';
   END IF;
   IF NOT public.has_course_access(v_user, _course_id) THEN
     RAISE EXCEPTION 'forbidden';
   END IF;
   SELECT * INTO v_elig FROM public.get_quiz_eligibility(_course_id);
   IF NOT v_elig.quiz_unlocked THEN
     RAISE EXCEPTION 'quiz_locked: conclua todos os módulos do curso para liberar o quiz.';
   END IF;
   SELECT COALESCE(
     (SELECT ARRAY(SELECT (a->>'question_id')::UUID
                     FROM jsonb_array_elements(answers) a)
        FROM public.quiz_attempts
       WHERE user_id = v_user AND course_id = _course_id
       ORDER BY created_at DESC LIMIT 1),
     ARRAY[]::UUID[]
   ) INTO v_last_ids;
   RETURN QUERY
   WITH pool AS (
     SELECT * FROM public.questions
      WHERE course_id = _course_id AND status = 'approved'
   ),
   fresh AS (
     SELECT * FROM pool WHERE NOT (id = ANY(v_last_ids))
      ORDER BY random() LIMIT _size
   ),
   filler AS (
     SELECT * FROM pool
      WHERE id = ANY(v_last_ids)
        AND id NOT IN (SELECT id FROM fresh)
      ORDER BY random()
      LIMIT GREATEST(_size - (SELECT COUNT(*) FROM fresh), 0)
   )
   SELECT * FROM fresh
   UNION ALL
   SELECT * FROM filler;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.assign_default_role()
  RETURNS trigger
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 BEGIN
   INSERT INTO public.user_roles (user_id, role)
   VALUES (NEW.id, 'aluno')
   ON CONFLICT DO NOTHING;
   RETURN NEW;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.assign_free_plan()
  RETURNS trigger
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 BEGIN
   INSERT INTO public.subscriptions (user_id, plan_id, status)
   VALUES (NEW.id, 'free', 'active')
   ON CONFLICT DO NOTHING;
   RETURN NEW;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.auto_promote_admin()
  RETURNS trigger
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 BEGIN
   IF lower(NEW.email) IN ('blindadoemotivado@gmail.com', 'fciaoficial@gmail.com') THEN
     INSERT INTO public.user_roles (user_id, role) VALUES (NEW.id, 'admin')
     ON CONFLICT DO NOTHING;
   END IF;
   RETURN NEW;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.enforce_course_publish_rules()
  RETURNS trigger
  LANGUAGE plpgsql
  SET search_path TO 'public'
 AS $function$
 DECLARE
   v_published_modules INTEGER;
 BEGIN
   IF NEW.is_published = true THEN
     IF NEW.title IS NULL OR length(btrim(NEW.title)) = 0
        OR NEW.description IS NULL OR length(btrim(NEW.description)) < 40
        OR NEW.slug IS NULL OR length(btrim(NEW.slug)) = 0 THEN
       RAISE EXCEPTION 'Curso não pode ser publicado sem título, slug e promessa principal (descrição com pelo menos 40 caracteres).';
     END IF;
     IF NEW.slug !~ '^[a-z0-9]+(-[a-z0-9]+)*$' THEN
       RAISE EXCEPTION 'Slug inválido. Use apenas minúsculas, números e hífens (ex.: venda-com-ia).';
     END IF;
     IF NEW.is_free = false AND (NEW.price IS NULL OR NEW.price <= 0) THEN
       RAISE EXCEPTION 'Curso/ebook não pode ser publicado sem preço definido. Marque como gratuito ou informe um preço maior que zero.';
     END IF;
     IF NEW.cover_url IS NULL OR NEW.cover_url !~* '^(https?://|/).+' THEN
       RAISE EXCEPTION 'Curso/ebook não pode ser publicado sem capa. Envie uma imagem ou informe uma URL válida.';
     END IF;
     IF NEW.product_type = 'ebook' THEN
       IF NEW.delivery_url IS NULL OR length(btrim(NEW.delivery_url)) = 0 THEN
         RAISE EXCEPTION 'Ebook não pode ser publicado sem link de entrega (delivery_url).';
       END IF;
     ELSE
       IF NEW.workload_hours IS NULL OR NEW.workload_hours <= 0 THEN
         RAISE EXCEPTION 'Curso não pode ser publicado sem carga horária definida (workload_hours > 0).';
       END IF;
       SELECT COUNT(*) INTO v_published_modules
         FROM public.modules
        WHERE course_id = NEW.id AND is_published = true;
       IF v_published_modules < 3 THEN
         RAISE EXCEPTION 'Curso precisa de pelo menos 3 módulos publicados para ir ao ar. Publicados agora: %.', v_published_modules;
       END IF;
     END IF;
   END IF;
   RETURN NEW;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.enforce_quiz_unlocked()
  RETURNS trigger
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 DECLARE
   v_course uuid;
   v_elig RECORD;
 BEGIN
   v_course := NEW.course_id;
   IF v_course IS NULL THEN
     SELECT course_id INTO v_course FROM public.modules WHERE id = NEW.module_id;
     NEW.course_id := v_course;
   END IF;
   IF v_course IS NULL THEN
     RAISE EXCEPTION 'course_required_for_attempt';
   END IF;
   -- Executa como o próprio usuário do attempt para respeitar sua elegibilidade
   IF NEW.user_id IS DISTINCT FROM auth.uid() THEN
     RAISE EXCEPTION 'user_mismatch';
   END IF;
   SELECT * INTO v_elig FROM public.get_quiz_eligibility(v_course);
   IF NOT v_elig.quiz_unlocked THEN
     RAISE EXCEPTION 'quiz_locked: conclua todos os módulos do curso para liberar o quiz.';
   END IF;
   RETURN NEW;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.enroll_in_course(_course_id uuid)
  RETURNS enrollments
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 DECLARE
   v_user UUID := auth.uid();
   v_course RECORD;
   v_plan TEXT;
   v_required TEXT;
   v_enrollment public.enrollments;
 BEGIN
   IF v_user IS NULL THEN
     RAISE EXCEPTION 'Not authenticated';
   END IF;
   SELECT c.id, c.track_id, c.price, t.required_plan
     INTO v_course
     FROM public.courses c
     LEFT JOIN public.tracks t ON t.id = c.track_id
     WHERE c.id = _course_id AND c.is_published = true;
   IF v_course.id IS NULL THEN
     RAISE EXCEPTION 'Course not found';
   END IF;
   -- Cursos pagos (compra avulsa) só podem ser matriculados pelo webhook de pagamento
   IF COALESCE(v_course.price, 0) > 0 THEN
     RAISE EXCEPTION 'purchase_required';
   END IF;
   v_plan := public.current_plan(v_user);
   v_required := COALESCE(v_course.required_plan, 'free');
   IF public.plan_rank(v_plan) < public.plan_rank(v_required) THEN
     RAISE EXCEPTION 'plan_required:%', v_required;
   END IF;
   INSERT INTO public.enrollments (user_id, course_id, track_id, plan_at_enrollment)
   VALUES (v_user, _course_id, v_course.track_id, v_plan)
   ON CONFLICT (user_id, course_id)
     DO UPDATE SET last_accessed_at = now(), updated_at = now()
   RETURNING * INTO v_enrollment;
   RETURN v_enrollment;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.get_bonus_download_path(_bonus_id uuid)
  RETURNS text
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 DECLARE
   v_user UUID := auth.uid();
   v_course UUID;
   v_path TEXT;
   v_published BOOLEAN;
 BEGIN
   IF v_user IS NULL THEN
     RAISE EXCEPTION 'not_authenticated';
   END IF;
   SELECT course_id, pdf_path, is_published
     INTO v_course, v_path, v_published
     FROM public.course_bonuses
    WHERE id = _bonus_id;
   IF v_course IS NULL OR v_published IS NOT TRUE THEN
     RAISE EXCEPTION 'bonus_unavailable';
   END IF;
   IF NOT (public.has_course_access(v_user, v_course) OR public.has_role(v_user, 'admin')) THEN
     RAISE EXCEPTION 'no_access';
   END IF;
   -- Registra o download (idempotente por chamada — cada request loga uma linha)
   INSERT INTO public.bonus_downloads (user_id, bonus_id) VALUES (v_user, _bonus_id);
   RETURN v_path;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.get_module_intro_video_path(_module_id uuid)
  RETURNS TABLE(video_path text, poster_path text)
  LANGUAGE plpgsql
  STABLE SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 DECLARE
   v_user uuid := auth.uid();
   v_course uuid;
   v_published boolean;
   v_video text;
   v_poster text;
 BEGIN
   IF v_user IS NULL THEN
     RAISE EXCEPTION 'not_authenticated';
   END IF;
   SELECT course_id, is_published, intro_video_path, intro_video_poster_path
     INTO v_course, v_published, v_video, v_poster
     FROM public.modules
    WHERE id = _module_id;
   IF v_course IS NULL OR v_published IS NOT TRUE THEN
     RAISE EXCEPTION 'module_unavailable';
   END IF;
   IF NOT (public.has_course_access(v_user, v_course) OR public.has_role(v_user, 'admin')) THEN
     RAISE EXCEPTION 'forbidden';
   END IF;
   RETURN QUERY SELECT v_video, v_poster;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.get_module_pdf_path(_module_id uuid)
  RETURNS text
  LANGUAGE plpgsql
  STABLE SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 DECLARE
   v_user UUID := auth.uid();
   v_course UUID;
   v_path TEXT;
 BEGIN
   IF v_user IS NULL THEN
     RAISE EXCEPTION 'not_authenticated';
   END IF;
   SELECT course_id, pdf_path INTO v_course, v_path
     FROM public.modules WHERE id = _module_id;
   IF v_course IS NULL THEN
     RAISE EXCEPTION 'module_not_found';
   END IF;
   IF NOT public.has_course_access(v_user, v_course) THEN
     RAISE EXCEPTION 'forbidden';
   END IF;
   RETURN v_path;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.get_quiz_eligibility(_course_id uuid)
  RETURNS TABLE(enrolled boolean, total_required_modules integer, completed_required_modules integer, completion_percent integer, quiz_unlocked boolean, block_reason text)
  LANGUAGE plpgsql
  STABLE SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 DECLARE
   v_user uuid := auth.uid();
   v_enrolled boolean := false;
   v_total int := 0;
   v_done int := 0;
   v_access boolean := false;
 BEGIN
   IF v_user IS NULL THEN
     RETURN QUERY SELECT false, 0, 0, 0, false, 'not_authenticated'::text;
     RETURN;
   END IF;
   v_access := public.has_course_access(v_user, _course_id);
   v_enrolled := EXISTS (
     SELECT 1 FROM public.enrollments WHERE user_id = v_user AND course_id = _course_id
   ) OR v_access;
   IF NOT v_access THEN
     RETURN QUERY SELECT v_enrolled, 0, 0, 0, false, 'no_access'::text;
     RETURN;
   END IF;
   SELECT COUNT(*) INTO v_total
     FROM public.modules
    WHERE course_id = _course_id AND is_published = true;
   IF v_total = 0 THEN
     RETURN QUERY SELECT v_enrolled, 0, 0, 0, false, 'no_modules_configured'::text;
     RETURN;
   END IF;
   SELECT COUNT(*) INTO v_done
     FROM public.module_progress mp
     JOIN public.modules m ON m.id = mp.module_id
    WHERE mp.user_id = v_user
      AND mp.course_id = _course_id
      AND mp.completed = true
      AND m.is_published = true;
   RETURN QUERY SELECT
     v_enrolled,
     v_total,
     v_done,
     CASE WHEN v_total = 0 THEN 0 ELSE ROUND((v_done::numeric / v_total::numeric) * 100)::int END,
     (v_done >= v_total),
     CASE WHEN v_done >= v_total THEN NULL ELSE 'modules_pending' END;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.grant_paid_access(_user_id uuid, _plan_id text, _course_id uuid DEFAULT NULL::uuid)
  RETURNS void
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 DECLARE
   v_plan TEXT := COALESCE(NULLIF(_plan_id, ''), 'free');
   v_track UUID;
   v_subscription_id UUID;
   v_expires TIMESTAMPTZ;
   v_is_course_purchase BOOLEAN := (v_plan = 'course_purchase');
 BEGIN
   IF _user_id IS NULL THEN
     RAISE EXCEPTION 'user_required';
   END IF;
   -- Compra avulsa: apenas cria enrollment no curso, sem alterar plano/subscription
   IF v_is_course_purchase THEN
     IF _course_id IS NULL THEN
       RAISE EXCEPTION 'course_required_for_course_purchase';
     END IF;
     SELECT track_id INTO v_track FROM public.courses WHERE id = _course_id;
     INSERT INTO public.enrollments (user_id, course_id, track_id, plan_at_enrollment)
     VALUES (_user_id, _course_id, v_track, 'course_purchase')
     ON CONFLICT (user_id, course_id)
       DO UPDATE SET plan_at_enrollment = 'course_purchase',
                     last_accessed_at = now(),
                     updated_at = now();
     RETURN;
   END IF;
   -- Fluxo de assinatura (plano recorrente)
   SELECT id, expires_at INTO v_subscription_id, v_expires
   FROM public.subscriptions
   WHERE user_id = _user_id
     AND status = 'active'
     AND provider = 'asaas'
     AND (expires_at IS NULL OR expires_at > now())
   ORDER BY started_at DESC
   LIMIT 1;
   IF v_subscription_id IS NULL THEN
     INSERT INTO public.subscriptions (user_id, plan_id, status, provider, started_at, expires_at)
     VALUES (_user_id, v_plan, 'active', 'asaas', now(), now() + interval '30 days');
   ELSE
     UPDATE public.subscriptions
        SET plan_id = v_plan,
            status = 'active',
            expires_at = CASE
              WHEN v_expires IS NULL OR v_expires < now() + interval '25 days'
                THEN now() + interval '30 days'
              ELSE v_expires
            END,
            updated_at = now()
      WHERE id = v_subscription_id;
   END IF;
   UPDATE public.profiles
      SET plan = v_plan,
          updated_at = now()
    WHERE id = _user_id;
   IF _course_id IS NOT NULL THEN
     SELECT track_id INTO v_track FROM public.courses WHERE id = _course_id;
     INSERT INTO public.enrollments (user_id, course_id, track_id, plan_at_enrollment)
     VALUES (_user_id, _course_id, v_track, v_plan)
     ON CONFLICT (user_id, course_id)
       DO UPDATE SET plan_at_enrollment = v_plan,
                     last_accessed_at = now(),
                     updated_at = now();
   END IF;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.handle_new_user()
  RETURNS trigger
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 BEGIN
   INSERT INTO public.profiles (id, full_name, avatar_url)
   VALUES (
     NEW.id,
     COALESCE(NEW.raw_user_meta_data ->> 'full_name', NEW.raw_user_meta_data ->> 'name'),
     NEW.raw_user_meta_data ->> 'avatar_url'
   );
   RETURN NEW;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.issue_certificate_on_pass()
  RETURNS trigger
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 DECLARE
   v_settings RECORD; v_course RECORD; v_student TEXT; v_url_base TEXT;
 BEGIN
   IF NEW.course_id IS NULL THEN RETURN NEW; END IF;
   SELECT * INTO v_settings FROM public.certificate_settings WHERE id = 1;
   IF v_settings.auto_issue = false THEN RETURN NEW; END IF;
   IF NEW.score < COALESCE(v_settings.min_score, 70) THEN RETURN NEW; END IF;
   SELECT id, title, workload_hours, certificate_enabled INTO v_course
     FROM public.courses WHERE id = NEW.course_id;
   IF NOT FOUND OR v_course.certificate_enabled = false THEN RETURN NEW; END IF;
   SELECT COALESCE(full_name,'Aluno FCIA') INTO v_student FROM public.profiles WHERE id = NEW.user_id;
   v_url_base := COALESCE(v_settings.validation_base_url,'https://fciaacademy.lovable.app/validar-certificado');
   INSERT INTO public.certificates (
     user_id, course_id, student_name_snapshot, course_title_snapshot,
     workload_hours_snapshot, completion_date, status
   ) VALUES (
     NEW.user_id, NEW.course_id, COALESCE(v_student,'Aluno FCIA'),
     v_course.title, v_course.workload_hours, CURRENT_DATE, 'issued'
   ) ON CONFLICT (user_id, course_id) DO NOTHING;
   UPDATE public.certificates
      SET verification_url = v_url_base || '/' || validation_code
    WHERE user_id = NEW.user_id AND course_id = NEW.course_id AND verification_url IS NULL;
   RETURN NEW;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.mark_module_complete(_module_id uuid)
  RETURNS TABLE(total_modules integer, completed_modules integer, completion_percent integer, quiz_unlocked boolean)
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 DECLARE
   v_user uuid := auth.uid();
   v_course uuid;
   v_published boolean;
 BEGIN
   IF v_user IS NULL THEN
     RAISE EXCEPTION 'not_authenticated';
   END IF;
   SELECT course_id, is_published INTO v_course, v_published
     FROM public.modules WHERE id = _module_id;
   IF v_course IS NULL OR v_published IS NOT TRUE THEN
     RAISE EXCEPTION 'module_unavailable';
   END IF;
   IF NOT public.has_course_access(v_user, v_course) THEN
     RAISE EXCEPTION 'no_access';
   END IF;
   INSERT INTO public.module_progress (user_id, module_id, course_id, completed, completed_at)
   VALUES (v_user, _module_id, v_course, true, now())
   ON CONFLICT (user_id, module_id)
     DO UPDATE SET completed = true,
                   completed_at = COALESCE(public.module_progress.completed_at, now()),
                   updated_at = now();
   RETURN QUERY
     SELECT e.total_required_modules,
            e.completed_required_modules,
            e.completion_percent,
            e.quiz_unlocked
       FROM public.get_quiz_eligibility(v_course) e;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.mark_questions_used(_ids uuid[])
  RETURNS void
  LANGUAGE sql
  SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
   UPDATE public.questions
      SET times_used = times_used + 1, last_used_at = now()
    WHERE id = ANY(_ids);
 $function$;

CREATE OR REPLACE FUNCTION public.question_bank_coverage()
  RETURNS TABLE(course_id uuid, course_title text, module_id uuid, module_title text, approved_count bigint, draft_count bigint)
  LANGUAGE plpgsql
  STABLE SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 BEGIN
   IF NOT public.has_role(auth.uid(),'admin') THEN
     RAISE EXCEPTION 'Forbidden';
   END IF;
   RETURN QUERY
     SELECT c.id, c.title, m.id, m.title,
            COALESCE(SUM(CASE WHEN q.status='approved' THEN 1 ELSE 0 END),0),
            COALESCE(SUM(CASE WHEN q.status='draft'    THEN 1 ELSE 0 END),0)
       FROM public.courses c
       LEFT JOIN public.modules m ON m.course_id = c.id
       LEFT JOIN public.questions q ON q.module_id = m.id
      GROUP BY c.id, c.title, m.id, m.title
      ORDER BY c.title, m.title;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.register_daily_login()
  RETURNS TABLE(awarded integer, new_streak integer, new_xp integer)
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 DECLARE
   v_user UUID := auth.uid();
   v_last DATE;
   v_today DATE := (now() AT TIME ZONE 'UTC')::DATE;
   v_streak INTEGER;
   v_awarded INTEGER := 0;
 BEGIN
   IF v_user IS NULL THEN
     RAISE EXCEPTION 'Not authenticated';
   END IF;
   SELECT (last_login_at AT TIME ZONE 'UTC')::DATE, COALESCE(streak,0)
     INTO v_last, v_streak FROM public.profiles WHERE id = v_user;
   IF v_last IS NULL OR v_last < v_today THEN
     IF v_last = v_today - 1 THEN
       v_streak := v_streak + 1;
     ELSE
       v_streak := 1;
     END IF;
     UPDATE public.profiles SET last_login_at = now(), streak = v_streak WHERE id = v_user;
     PERFORM public.award_xp(v_user, 10, 'daily_login', NULL);
     v_awarded := 10;
     PERFORM public.check_achievements(v_user);
   END IF;
   RETURN QUERY SELECT v_awarded, v_streak, (SELECT xp FROM public.profiles WHERE id = v_user);
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.validate_certificate(_code text)
  RETURNS TABLE(validation_code text, issued_at timestamp with time zone, completion_date date, student_name text, course_title text, course_slug text, track_title text, workload_hours integer, status text, verification_url text, institution_name text, legal_footer text)
  LANGUAGE sql
  STABLE SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
   SELECT c.validation_code, c.issued_at, c.completion_date,
     COALESCE(c.student_name_snapshot, p.full_name, 'Aluno FCIA'),
     COALESCE(c.course_title_snapshot, co.title),
     co.slug, tr.title,
     COALESCE(c.workload_hours_snapshot, co.workload_hours),
     c.status, c.verification_url,
     s.institution_name, s.legal_footer
   FROM public.certificates c
   JOIN public.courses co ON co.id = c.course_id
   LEFT JOIN public.tracks tr ON tr.id = co.track_id
   LEFT JOIN public.profiles p ON p.id = c.user_id
   CROSS JOIN LATERAL (SELECT institution_name, legal_footer FROM public.certificate_settings WHERE id=1) s
   WHERE c.validation_code = upper(_code)
   LIMIT 1;
 $function$;

CREATE OR REPLACE FUNCTION public.xp_on_certificate()
  RETURNS trigger
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 DECLARE
   v_count INTEGER;
 BEGIN
   SELECT COUNT(*) INTO v_count FROM public.certificates WHERE user_id = NEW.user_id;
   PERFORM public.award_xp(NEW.user_id, 200, 'course_complete', NEW.course_id);
   IF v_count = 1 THEN
     PERFORM public.award_xp(NEW.user_id, 100, 'first_course_bonus', NEW.course_id);
   END IF;
   PERFORM public.check_achievements(NEW.user_id);
   RETURN NEW;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.xp_on_module_complete()
  RETURNS trigger
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 BEGIN
   IF NEW.completed = true AND (OLD IS NULL OR OLD.completed = false) THEN
     PERFORM public.award_xp(NEW.user_id, 50, 'module_complete', NEW.module_id);
     PERFORM public.check_achievements(NEW.user_id);
   END IF;
   RETURN NEW;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.xp_on_quiz_attempt()
  RETURNS trigger
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
 AS $function$
 BEGIN
   IF NEW.passed = true THEN
     IF NEW.score = 100 THEN
       PERFORM public.award_xp(NEW.user_id, 30, 'quiz_perfect', NEW.module_id);
     ELSE
       PERFORM public.award_xp(NEW.user_id, 10, 'quiz_passed', NEW.module_id);
     END IF;
     PERFORM public.check_achievements(NEW.user_id);
   END IF;
   RETURN NEW;
 END;
 $function$;

CREATE OR REPLACE FUNCTION public.allocate_first_n_bonus(
  _campaign_id uuid,
  _user_id uuid,
  _payment_id uuid,
  _bonus_type text,
  _course_id uuid
) RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  _campaign public.bonus_campaigns%ROWTYPE;
  _position integer;
BEGIN
  SELECT
    id, slug, name, bonus_type, bonus_target,
    max_allocations, allocated_count,
    starts_at, ends_at, is_active
  INTO _campaign
  FROM public.bonus_campaigns
  WHERE id = _campaign_id
  FOR UPDATE;

  IF NOT FOUND OR NOT _campaign.is_active OR now() < _campaign.starts_at
     OR (_campaign.ends_at IS NOT NULL AND now() > _campaign.ends_at)
     OR _campaign.allocated_count >= _campaign.max_allocations
     OR _bonus_type IS DISTINCT FROM _campaign.bonus_type
     OR _course_id IS DISTINCT FROM _campaign.bonus_target THEN
    RETURN jsonb_build_object('granted', false, 'position', NULL, 'campaign_id', _campaign_id, 'course_id', _course_id);
  END IF;

  IF EXISTS (SELECT 1 FROM public.bonus_allocations WHERE campaign_id = _campaign_id AND payment_id = _payment_id)
     OR EXISTS (SELECT 1 FROM public.bonus_allocations WHERE campaign_id = _campaign_id AND user_id = _user_id) THEN
    RETURN jsonb_build_object('granted', false, 'position', NULL, 'campaign_id', _campaign_id, 'course_id', _course_id);
  END IF;

  _position := _campaign.allocated_count + 1;

  BEGIN
    INSERT INTO public.bonus_allocations (campaign_id, payment_id, user_id, course_id, bonus_type, position, status)
    VALUES (_campaign_id, _payment_id, _user_id, _course_id, _bonus_type, _position, 'granted');
  EXCEPTION WHEN unique_violation THEN
    RETURN jsonb_build_object('granted', false, 'position', NULL, 'campaign_id', _campaign_id, 'course_id', _course_id);
  END;

  UPDATE public.bonus_campaigns SET allocated_count = allocated_count + 1 WHERE id = _campaign_id;

  RETURN jsonb_build_object('granted', true, 'position', _position, 'campaign_id', _campaign_id, 'course_id', _course_id);
END;
$$;

CREATE OR REPLACE FUNCTION public.set_bonus_campaigns_updated_at() RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

-- 5. Function Permissions
REVOKE EXECUTE ON FUNCTION public.admin_list_payments() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_payments() TO authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.admin_list_users() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_users() TO authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.admin_metrics() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_metrics() TO authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.question_bank_coverage() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.question_bank_coverage() TO authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.allocate_first_n_bonus(uuid, uuid, uuid, text, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.allocate_first_n_bonus(uuid, uuid, uuid, text, uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.has_role(uuid, public.app_role) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.validate_certificate(text) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.has_course_access(uuid, uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.enroll_in_course(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.mark_module_complete(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_quiz_eligibility(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_module_pdf_path(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_module_intro_video_path(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_bonus_download_path(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.register_daily_login() TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.assemble_exam(uuid, integer) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.mark_questions_used(uuid[]) TO authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.grant_paid_access(uuid, text, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.grant_paid_access(uuid, text, uuid) TO service_role;

-- 6. Triggers (public + auth.users)
DROP TRIGGER IF EXISTS trg_sync_certificate_status ON public.certificates;
CREATE TRIGGER trg_sync_certificate_status BEFORE INSERT OR UPDATE ON public.certificates FOR EACH ROW EXECUTE FUNCTION public.sync_certificate_status();
DROP TRIGGER IF EXISTS trg_xp_on_certificate ON public.certificates;
CREATE TRIGGER trg_xp_on_certificate AFTER INSERT ON public.certificates FOR EACH ROW EXECUTE FUNCTION public.xp_on_certificate();
DROP TRIGGER IF EXISTS trg_course_bonuses_updated_at ON public.course_bonuses;
CREATE TRIGGER trg_course_bonuses_updated_at BEFORE UPDATE ON public.course_bonuses FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS trg_courses_publish_rules ON public.courses;
CREATE TRIGGER trg_courses_publish_rules BEFORE INSERT OR UPDATE ON public.courses FOR EACH ROW EXECUTE FUNCTION public.enforce_course_publish_rules();
DROP TRIGGER IF EXISTS trg_courses_updated ON public.courses;
CREATE TRIGGER trg_courses_updated BEFORE UPDATE ON public.courses FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS trg_enrollments_updated ON public.enrollments;
CREATE TRIGGER trg_enrollments_updated BEFORE UPDATE ON public.enrollments FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS set_module_progress_updated_at ON public.module_progress;
CREATE TRIGGER set_module_progress_updated_at BEFORE UPDATE ON public.module_progress FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS trg_xp_on_module_complete ON public.module_progress;
CREATE TRIGGER trg_xp_on_module_complete AFTER INSERT OR UPDATE ON public.module_progress FOR EACH ROW EXECUTE FUNCTION public.xp_on_module_complete();
DROP TRIGGER IF EXISTS set_modules_updated_at ON public.modules;
CREATE TRIGGER set_modules_updated_at BEFORE UPDATE ON public.modules FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS trg_payments_updated ON public.payments;
CREATE TRIGGER trg_payments_updated BEFORE UPDATE ON public.payments FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS trg_plans_updated ON public.plans;
CREATE TRIGGER trg_plans_updated BEFORE UPDATE ON public.plans FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS profiles_set_updated_at ON public.profiles;
CREATE TRIGGER profiles_set_updated_at BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS trg_sync_profile_level ON public.profiles;
CREATE TRIGGER trg_sync_profile_level BEFORE INSERT OR UPDATE OF xp ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.sync_profile_level();
DROP TRIGGER IF EXISTS trg_questions_updated_at ON public.questions;
CREATE TRIGGER trg_questions_updated_at BEFORE UPDATE ON public.questions FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS trg_enforce_quiz_unlocked ON public.quiz_attempts;
CREATE TRIGGER trg_enforce_quiz_unlocked BEFORE INSERT ON public.quiz_attempts FOR EACH ROW EXECUTE FUNCTION public.enforce_quiz_unlocked();
DROP TRIGGER IF EXISTS trg_issue_certificate_on_pass ON public.quiz_attempts;
CREATE TRIGGER trg_issue_certificate_on_pass AFTER INSERT ON public.quiz_attempts FOR EACH ROW EXECUTE FUNCTION public.issue_certificate_on_pass();
DROP TRIGGER IF EXISTS trg_xp_on_quiz_attempt ON public.quiz_attempts;
CREATE TRIGGER trg_xp_on_quiz_attempt AFTER INSERT ON public.quiz_attempts FOR EACH ROW EXECUTE FUNCTION public.xp_on_quiz_attempt();
DROP TRIGGER IF EXISTS trg_subs_updated ON public.subscriptions;
CREATE TRIGGER trg_subs_updated BEFORE UPDATE ON public.subscriptions FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS trg_tracks_updated ON public.tracks;
CREATE TRIGGER trg_tracks_updated BEFORE UPDATE ON public.tracks FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS trg_bonus_campaigns_updated_at ON public.bonus_campaigns;
CREATE TRIGGER trg_bonus_campaigns_updated_at BEFORE UPDATE ON public.bonus_campaigns FOR EACH ROW EXECUTE FUNCTION public.set_bonus_campaigns_updated_at();
DROP TRIGGER IF EXISTS on_auth_user_created_admin ON auth.users;
CREATE TRIGGER on_auth_user_created_admin AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.auto_promote_admin();
DROP TRIGGER IF EXISTS on_auth_user_created_plan ON auth.users;
CREATE TRIGGER on_auth_user_created_plan AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.assign_free_plan();
DROP TRIGGER IF EXISTS on_auth_user_created_profile ON auth.users;
CREATE TRIGGER on_auth_user_created_profile AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();
DROP TRIGGER IF EXISTS on_auth_user_created_role ON auth.users;
CREATE TRIGGER on_auth_user_created_role AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.assign_default_role();

-- 7. Enable + FORCE Row Level Security on all 22 public tables
ALTER TABLE public.plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.plans FORCE ROW LEVEL SECURITY;
ALTER TABLE public.achievements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.achievements FORCE ROW LEVEL SECURITY;
ALTER TABLE public.certificate_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.certificate_settings FORCE ROW LEVEL SECURITY;
ALTER TABLE public.tracks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tracks FORCE ROW LEVEL SECURITY;
ALTER TABLE public.gateway_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.gateway_events FORCE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles FORCE ROW LEVEL SECURITY;
ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_roles FORCE ROW LEVEL SECURITY;
ALTER TABLE public.courses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.courses FORCE ROW LEVEL SECURITY;
ALTER TABLE public.modules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.modules FORCE ROW LEVEL SECURITY;
ALTER TABLE public.questions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.questions FORCE ROW LEVEL SECURITY;
ALTER TABLE public.course_bonuses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.course_bonuses FORCE ROW LEVEL SECURITY;
ALTER TABLE public.enrollments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.enrollments FORCE ROW LEVEL SECURITY;
ALTER TABLE public.subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subscriptions FORCE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments FORCE ROW LEVEL SECURITY;
ALTER TABLE public.module_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.module_progress FORCE ROW LEVEL SECURITY;
ALTER TABLE public.quiz_attempts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.quiz_attempts FORCE ROW LEVEL SECURITY;
ALTER TABLE public.certificates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.certificates FORCE ROW LEVEL SECURITY;
ALTER TABLE public.xp_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.xp_log FORCE ROW LEVEL SECURITY;
ALTER TABLE public.user_achievements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_achievements FORCE ROW LEVEL SECURITY;
ALTER TABLE public.bonus_downloads ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bonus_downloads FORCE ROW LEVEL SECURITY;
ALTER TABLE public.bonus_campaigns ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bonus_campaigns FORCE ROW LEVEL SECURITY;
ALTER TABLE public.bonus_allocations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bonus_allocations FORCE ROW LEVEL SECURITY;

-- 8. Private Storage Buckets
INSERT INTO storage.buckets (id, name, public) VALUES ('avatars', 'avatars', false) ON CONFLICT (id) DO UPDATE SET public = false;
INSERT INTO storage.buckets (id, name, public) VALUES ('certificates', 'certificates', false) ON CONFLICT (id) DO UPDATE SET public = false;
INSERT INTO storage.buckets (id, name, public) VALUES ('course-assets', 'course-assets', false) ON CONFLICT (id) DO UPDATE SET public = false;
INSERT INTO storage.buckets (id, name, public) VALUES ('course-videos', 'course-videos', false) ON CONFLICT (id) DO UPDATE SET public = false;

-- 9. RLS Policies
DROP POLICY IF EXISTS "Achievements readable by authenticated" ON public.achievements;
CREATE POLICY "Achievements readable by authenticated" ON public.achievements AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "users log own downloads" ON public.bonus_downloads;
CREATE POLICY "users log own downloads" ON public.bonus_downloads AS PERMISSIVE FOR INSERT TO public WITH CHECK ((auth.uid() = user_id));
DROP POLICY IF EXISTS "users read own downloads" ON public.bonus_downloads;
CREATE POLICY "users read own downloads" ON public.bonus_downloads AS PERMISSIVE FOR SELECT TO public USING (((auth.uid() = user_id) OR has_role(auth.uid(), 'admin'::app_role)));
DROP POLICY IF EXISTS "Admins manage certificate settings" ON public.certificate_settings;
CREATE POLICY "Admins manage certificate settings" ON public.certificate_settings AS PERMISSIVE FOR ALL TO authenticated USING (has_role(auth.uid(), 'admin'::app_role)) WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
DROP POLICY IF EXISTS "Authenticated read settings" ON public.certificate_settings;
CREATE POLICY "Authenticated read settings" ON public.certificate_settings AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Admins manage certificates" ON public.certificates;
CREATE POLICY "Admins manage certificates" ON public.certificates AS PERMISSIVE FOR ALL TO authenticated USING (has_role(auth.uid(), 'admin'::app_role)) WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
DROP POLICY IF EXISTS "Users view own certificates" ON public.certificates;
CREATE POLICY "Users view own certificates" ON public.certificates AS PERMISSIVE FOR SELECT TO authenticated USING ((auth.uid() = user_id));
DROP POLICY IF EXISTS "admins manage bonuses" ON public.course_bonuses;
CREATE POLICY "admins manage bonuses" ON public.course_bonuses AS PERMISSIVE FOR ALL TO public USING (has_role(auth.uid(), 'admin'::app_role)) WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
DROP POLICY IF EXISTS "public read published bonuses" ON public.course_bonuses;
CREATE POLICY "public read published bonuses" ON public.course_bonuses AS PERMISSIVE FOR SELECT TO public USING ((is_published = true));
DROP POLICY IF EXISTS "Admins manage courses" ON public.courses;
CREATE POLICY "Admins manage courses" ON public.courses AS PERMISSIVE FOR ALL TO authenticated USING (has_role(auth.uid(), 'admin'::app_role)) WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
DROP POLICY IF EXISTS "Public reads published courses" ON public.courses;
CREATE POLICY "Public reads published courses" ON public.courses AS PERMISSIVE FOR SELECT TO anon, authenticated USING ((is_published OR has_role(auth.uid(), 'admin'::app_role)));
DROP POLICY IF EXISTS "Admins manage enrollments" ON public.enrollments;
CREATE POLICY "Admins manage enrollments" ON public.enrollments AS PERMISSIVE FOR ALL TO authenticated USING (has_role(auth.uid(), 'admin'::app_role)) WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
DROP POLICY IF EXISTS "Users create own enrollments" ON public.enrollments;
CREATE POLICY "Users create own enrollments" ON public.enrollments AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK ((auth.uid() = user_id));
DROP POLICY IF EXISTS "Users update own enrollments" ON public.enrollments;
CREATE POLICY "Users update own enrollments" ON public.enrollments AS PERMISSIVE FOR UPDATE TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
DROP POLICY IF EXISTS "Users view own enrollments" ON public.enrollments;
CREATE POLICY "Users view own enrollments" ON public.enrollments AS PERMISSIVE FOR SELECT TO authenticated USING (((auth.uid() = user_id) OR has_role(auth.uid(), 'admin'::app_role)));
DROP POLICY IF EXISTS "admins read gateway events" ON public.gateway_events;
CREATE POLICY "admins read gateway events" ON public.gateway_events AS PERMISSIVE FOR SELECT TO authenticated USING (has_role(auth.uid(), 'admin'::app_role));
DROP POLICY IF EXISTS "Users manage own progress" ON public.module_progress;
CREATE POLICY "Users manage own progress" ON public.module_progress AS PERMISSIVE FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
DROP POLICY IF EXISTS "Admins manage modules" ON public.modules;
CREATE POLICY "Admins manage modules" ON public.modules AS PERMISSIVE FOR ALL TO authenticated USING (has_role(auth.uid(), 'admin'::app_role)) WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
DROP POLICY IF EXISTS "Public reads published modules" ON public.modules;
CREATE POLICY "Public reads published modules" ON public.modules AS PERMISSIVE FOR SELECT TO anon, authenticated USING ((is_published OR has_role(auth.uid(), 'admin'::app_role)));
DROP POLICY IF EXISTS "Admins manage payments" ON public.payments;
CREATE POLICY "Admins manage payments" ON public.payments AS PERMISSIVE FOR ALL TO authenticated USING (has_role(auth.uid(), 'admin'::app_role)) WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
DROP POLICY IF EXISTS "Users view own payments" ON public.payments;
CREATE POLICY "Users view own payments" ON public.payments AS PERMISSIVE FOR SELECT TO authenticated USING (((auth.uid() = user_id) OR has_role(auth.uid(), 'admin'::app_role)));
DROP POLICY IF EXISTS "Admins manage plans" ON public.plans;
CREATE POLICY "Admins manage plans" ON public.plans AS PERMISSIVE FOR ALL TO authenticated USING (has_role(auth.uid(), 'admin'::app_role)) WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
DROP POLICY IF EXISTS "Plans are public" ON public.plans;
CREATE POLICY "Plans are public" ON public.plans AS PERMISSIVE FOR SELECT TO public USING (true);
DROP POLICY IF EXISTS "Admins read all profiles" ON public.profiles;
CREATE POLICY "Admins read all profiles" ON public.profiles AS PERMISSIVE FOR SELECT TO authenticated USING (has_role(auth.uid(), 'admin'::app_role));
DROP POLICY IF EXISTS "Admins update profiles" ON public.profiles;
CREATE POLICY "Admins update profiles" ON public.profiles AS PERMISSIVE FOR UPDATE TO authenticated USING (has_role(auth.uid(), 'admin'::app_role)) WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
DROP POLICY IF EXISTS "Users can insert their own profile" ON public.profiles;
CREATE POLICY "Users can insert their own profile" ON public.profiles AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK ((auth.uid() = id));
DROP POLICY IF EXISTS "Users can update their own profile" ON public.profiles;
CREATE POLICY "Users can update their own profile" ON public.profiles AS PERMISSIVE FOR UPDATE TO authenticated USING ((auth.uid() = id)) WITH CHECK ((auth.uid() = id));
DROP POLICY IF EXISTS "Users can view their own profile" ON public.profiles;
CREATE POLICY "Users can view their own profile" ON public.profiles AS PERMISSIVE FOR SELECT TO authenticated USING ((auth.uid() = id));
DROP POLICY IF EXISTS "Admins manage questions" ON public.questions;
CREATE POLICY "Admins manage questions" ON public.questions AS PERMISSIVE FOR ALL TO authenticated USING (has_role(auth.uid(), 'admin'::app_role)) WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
DROP POLICY IF EXISTS "Authenticated can view questions" ON public.questions;
CREATE POLICY "Authenticated can view questions" ON public.questions AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Users insert own attempts" ON public.quiz_attempts;
CREATE POLICY "Users insert own attempts" ON public.quiz_attempts AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK ((auth.uid() = user_id));
DROP POLICY IF EXISTS "Users view own attempts" ON public.quiz_attempts;
CREATE POLICY "Users view own attempts" ON public.quiz_attempts AS PERMISSIVE FOR SELECT TO authenticated USING ((auth.uid() = user_id));
DROP POLICY IF EXISTS "Admins manage subs" ON public.subscriptions;
CREATE POLICY "Admins manage subs" ON public.subscriptions AS PERMISSIVE FOR ALL TO authenticated USING (has_role(auth.uid(), 'admin'::app_role)) WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
DROP POLICY IF EXISTS "Users view own subs" ON public.subscriptions;
CREATE POLICY "Users view own subs" ON public.subscriptions AS PERMISSIVE FOR SELECT TO authenticated USING (((auth.uid() = user_id) OR has_role(auth.uid(), 'admin'::app_role)));
DROP POLICY IF EXISTS "Admins manage tracks" ON public.tracks;
CREATE POLICY "Admins manage tracks" ON public.tracks AS PERMISSIVE FOR ALL TO authenticated USING (has_role(auth.uid(), 'admin'::app_role)) WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
DROP POLICY IF EXISTS "Public reads published tracks" ON public.tracks;
CREATE POLICY "Public reads published tracks" ON public.tracks AS PERMISSIVE FOR SELECT TO anon, authenticated USING ((is_published OR has_role(auth.uid(), 'admin'::app_role)));
DROP POLICY IF EXISTS "User reads own achievements" ON public.user_achievements;
CREATE POLICY "User reads own achievements" ON public.user_achievements AS PERMISSIVE FOR SELECT TO authenticated USING ((auth.uid() = user_id));
DROP POLICY IF EXISTS "Admins manage roles" ON public.user_roles;
CREATE POLICY "Admins manage roles" ON public.user_roles AS PERMISSIVE FOR ALL TO authenticated USING (has_role(auth.uid(), 'admin'::app_role)) WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
DROP POLICY IF EXISTS "Users view own roles" ON public.user_roles;
CREATE POLICY "Users view own roles" ON public.user_roles AS PERMISSIVE FOR SELECT TO authenticated USING (((auth.uid() = user_id) OR has_role(auth.uid(), 'admin'::app_role)));
DROP POLICY IF EXISTS "User reads own xp log" ON public.xp_log;
CREATE POLICY "User reads own xp log" ON public.xp_log AS PERMISSIVE FOR SELECT TO authenticated USING ((auth.uid() = user_id));
DROP POLICY IF EXISTS "Admins manage course-assets" ON storage.objects;
CREATE POLICY "Admins manage course-assets" ON storage.objects AS PERMISSIVE FOR ALL TO authenticated USING (((bucket_id = 'course-assets'::text) AND has_role(auth.uid(), 'admin'::app_role))) WITH CHECK (((bucket_id = 'course-assets'::text) AND has_role(auth.uid(), 'admin'::app_role)));
DROP POLICY IF EXISTS "Authenticated read course-assets" ON storage.objects;
CREATE POLICY "Authenticated read course-assets" ON storage.objects AS PERMISSIVE FOR SELECT TO authenticated USING ((bucket_id = 'course-assets'::text));
DROP POLICY IF EXISTS "Avatars readable by authenticated" ON storage.objects;
CREATE POLICY "Avatars readable by authenticated" ON storage.objects AS PERMISSIVE FOR SELECT TO authenticated USING ((bucket_id = 'avatars'::text));
DROP POLICY IF EXISTS "Users delete own avatar" ON storage.objects;
CREATE POLICY "Users delete own avatar" ON storage.objects AS PERMISSIVE FOR DELETE TO authenticated USING (((bucket_id = 'avatars'::text) AND ((auth.uid())::text = (storage.foldername(name))[1])));
DROP POLICY IF EXISTS "Users read own certificates" ON storage.objects;
CREATE POLICY "Users read own certificates" ON storage.objects AS PERMISSIVE FOR SELECT TO authenticated USING (((bucket_id = 'certificates'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)));
DROP POLICY IF EXISTS "Users update own avatar" ON storage.objects;
CREATE POLICY "Users update own avatar" ON storage.objects AS PERMISSIVE FOR UPDATE TO authenticated USING (((bucket_id = 'avatars'::text) AND ((auth.uid())::text = (storage.foldername(name))[1])));
DROP POLICY IF EXISTS "Users upload own avatar" ON storage.objects;
CREATE POLICY "Users upload own avatar" ON storage.objects AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((bucket_id = 'avatars'::text) AND ((auth.uid())::text = (storage.foldername(name))[1])));
DROP POLICY IF EXISTS "course-videos admin delete" ON storage.objects;
CREATE POLICY "course-videos admin delete" ON storage.objects AS PERMISSIVE FOR DELETE TO authenticated USING (((bucket_id = 'course-videos'::text) AND has_role(auth.uid(), 'admin'::app_role)));
DROP POLICY IF EXISTS "course-videos admin update" ON storage.objects;
CREATE POLICY "course-videos admin update" ON storage.objects AS PERMISSIVE FOR UPDATE TO authenticated USING (((bucket_id = 'course-videos'::text) AND has_role(auth.uid(), 'admin'::app_role)));
DROP POLICY IF EXISTS "course-videos admin write" ON storage.objects;
CREATE POLICY "course-videos admin write" ON storage.objects AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((bucket_id = 'course-videos'::text) AND has_role(auth.uid(), 'admin'::app_role)));
DROP POLICY IF EXISTS "course-videos authenticated read" ON storage.objects;
CREATE POLICY "course-videos authenticated read" ON storage.objects AS PERMISSIVE FOR SELECT TO authenticated USING ((bucket_id = 'course-videos'::text));
DROP POLICY IF EXISTS "courses_select_published_authenticated" ON public.courses;
CREATE POLICY "courses_select_published_authenticated" ON public.courses FOR SELECT TO authenticated USING (is_published = true);
DROP POLICY IF EXISTS "users_read_own_bonus_allocations" ON public.bonus_allocations;
CREATE POLICY "users_read_own_bonus_allocations" ON public.bonus_allocations FOR SELECT TO authenticated USING (user_id = auth.uid());
DROP POLICY IF EXISTS "admins_manage_bonus_campaigns" ON public.bonus_campaigns;
CREATE POLICY "admins_manage_bonus_campaigns" ON public.bonus_campaigns FOR ALL TO authenticated USING (public.has_role(auth.uid(), 'admin')) WITH CHECK (public.has_role(auth.uid(), 'admin'));
DROP POLICY IF EXISTS "admins_manage_bonus_allocations" ON public.bonus_allocations;
CREATE POLICY "admins_manage_bonus_allocations" ON public.bonus_allocations FOR ALL TO authenticated USING (public.has_role(auth.uid(), 'admin')) WITH CHECK (public.has_role(auth.uid(), 'admin'));

-- 10. Grants
GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;
GRANT SELECT ON public.plans TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.plans TO authenticated;
GRANT ALL ON public.plans TO service_role;
GRANT SELECT ON public.achievements TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.achievements TO authenticated;
GRANT ALL ON public.achievements TO service_role;
GRANT SELECT ON public.certificate_settings TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.certificate_settings TO authenticated;
GRANT ALL ON public.certificate_settings TO service_role;
GRANT SELECT ON public.tracks TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.tracks TO authenticated;
GRANT ALL ON public.tracks TO service_role;
GRANT SELECT ON public.gateway_events TO authenticated;
GRANT ALL ON public.gateway_events TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.profiles TO authenticated;
GRANT ALL ON public.profiles TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.user_roles TO authenticated;
GRANT ALL ON public.user_roles TO service_role;
GRANT SELECT ON public.courses TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.courses TO authenticated;
GRANT ALL ON public.courses TO service_role;
GRANT SELECT ON public.modules TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.modules TO authenticated;
GRANT ALL ON public.modules TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.questions TO authenticated;
GRANT ALL ON public.questions TO service_role;
GRANT SELECT ON public.course_bonuses TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.course_bonuses TO authenticated;
GRANT ALL ON public.course_bonuses TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.enrollments TO authenticated;
GRANT ALL ON public.enrollments TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.subscriptions TO authenticated;
GRANT ALL ON public.subscriptions TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.payments TO authenticated;
GRANT ALL ON public.payments TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.module_progress TO authenticated;
GRANT ALL ON public.module_progress TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.quiz_attempts TO authenticated;
GRANT ALL ON public.quiz_attempts TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.certificates TO authenticated;
GRANT ALL ON public.certificates TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.xp_log TO authenticated;
GRANT ALL ON public.xp_log TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.user_achievements TO authenticated;
GRANT ALL ON public.user_achievements TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.bonus_downloads TO authenticated;
GRANT ALL ON public.bonus_downloads TO service_role;
GRANT SELECT ON public.bonus_campaigns TO authenticated;
GRANT ALL ON public.bonus_campaigns TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.bonus_allocations TO authenticated;
GRANT ALL ON public.bonus_allocations TO service_role;

-- 11. Minimal Structural Seeds (FK integrity)
INSERT INTO public.plans (id, name, price, sort_order, is_active) VALUES
  ('free', 'Gratuito', 0, 0, true),
  ('course_purchase', 'Compra Avulsa', 0, 1, true),
  ('starter', 'Starter', 0, 2, false),
  ('pro', 'Pro', 0, 3, false),
  ('expert', 'Expert', 0, 4, false)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.certificate_settings (id) VALUES (1)
ON CONFLICT (id) DO NOTHING;

COMMIT;
