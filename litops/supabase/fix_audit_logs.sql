-- Fix Governance Audit Log triggers, user metadata, and missing tables
-- Run this script in your Supabase Dashboard -> SQL Editor.

ALTER TABLE public.audit_extended ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Super admin can view extended audit" ON public.audit_extended;
CREATE POLICY "Super admin can view extended audit"
  ON public.audit_extended
  FOR SELECT
  TO authenticated
  USING (public.is_super_admin());

DROP POLICY IF EXISTS "System can insert extended audit" ON public.audit_extended;
CREATE POLICY "System can insert extended audit"
  ON public.audit_extended
  FOR INSERT
  TO authenticated
  WITH CHECK (true);

CREATE OR REPLACE FUNCTION public.log_audit_extended()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id UUID := auth.uid();
  v_email TEXT;
  v_role TEXT;
  v_entity_id UUID;
  v_row JSONB;
  v_action TEXT;
BEGIN
  IF TG_OP = 'INSERT' THEN
    v_action := 'CREATE';
    v_row := to_jsonb(NEW);
  ELSIF TG_OP = 'UPDATE' THEN
    v_action := 'UPDATE';
    v_row := to_jsonb(NEW);
  ELSIF TG_OP = 'DELETE' THEN
    v_action := 'DELETE';
    v_row := to_jsonb(OLD);
  END IF;

  -- Safely parse UUID id if the table has one (e.g. app_settings uses text key)
  BEGIN
    IF v_row ? 'id' AND (v_row->>'id') IS NOT NULL THEN
      v_entity_id := (v_row->>'id')::UUID;
    END IF;
  EXCEPTION WHEN OTHERS THEN
    v_entity_id := NULL;
  END;

  IF v_user_id IS NOT NULL THEN
    SELECT email, role::TEXT
      INTO v_email, v_role
      FROM public.profiles
     WHERE id = v_user_id
     LIMIT 1;
  END IF;

  INSERT INTO public.audit_extended (
    user_id,
    user_email,
    user_role,
    action,
    entity_type,
    entity_id,
    previous_value,
    new_value,
    created_at
  )
  VALUES (
    v_user_id,
    v_email,
    v_role,
    v_action,
    TG_TABLE_NAME,
    v_entity_id,
    CASE WHEN TG_OP IN ('UPDATE', 'DELETE') THEN to_jsonb(OLD) ELSE NULL END,
    CASE WHEN TG_OP IN ('INSERT', 'UPDATE') THEN to_jsonb(NEW) ELSE NULL END,
    NOW()
  );

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  -- Never block normal app operations if audit logging encounters an unexpected error.
  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$$;

-- Re-attach triggers on all key operational tables
DROP TRIGGER IF EXISTS trg_audit_ext_events ON public.events;
CREATE TRIGGER trg_audit_ext_events
  AFTER INSERT OR UPDATE OR DELETE ON public.events
  FOR EACH ROW EXECUTE FUNCTION public.log_audit_extended();

DROP TRIGGER IF EXISTS trg_audit_ext_registrations ON public.registrations;
CREATE TRIGGER trg_audit_ext_registrations
  AFTER INSERT OR UPDATE OR DELETE ON public.registrations
  FOR EACH ROW EXECUTE FUNCTION public.log_audit_extended();

DROP TRIGGER IF EXISTS trg_audit_ext_attendance ON public.attendance;
CREATE TRIGGER trg_audit_ext_attendance
  AFTER INSERT OR UPDATE OR DELETE ON public.attendance
  FOR EACH ROW EXECUTE FUNCTION public.log_audit_extended();

DROP TRIGGER IF EXISTS trg_audit_ext_results ON public.results;
CREATE TRIGGER trg_audit_ext_results
  AFTER INSERT OR UPDATE OR DELETE ON public.results
  FOR EACH ROW EXECUTE FUNCTION public.log_audit_extended();

DROP TRIGGER IF EXISTS trg_audit_ext_member_assignments ON public.member_assignments;
CREATE TRIGGER trg_audit_ext_member_assignments
  AFTER INSERT OR UPDATE OR DELETE ON public.member_assignments
  FOR EACH ROW EXECUTE FUNCTION public.log_audit_extended();

DROP TRIGGER IF EXISTS trg_audit_ext_event_points ON public.event_points;
CREATE TRIGGER trg_audit_ext_event_points
  AFTER INSERT OR UPDATE OR DELETE ON public.event_points
  FOR EACH ROW EXECUTE FUNCTION public.log_audit_extended();

DROP TRIGGER IF EXISTS trg_audit_ext_event_schedules ON public.event_schedules;
CREATE TRIGGER trg_audit_ext_event_schedules
  AFTER INSERT OR UPDATE OR DELETE ON public.event_schedules
  FOR EACH ROW EXECUTE FUNCTION public.log_audit_extended();

DROP TRIGGER IF EXISTS trg_audit_ext_yearly_archives ON public.yearly_archives;
CREATE TRIGGER trg_audit_ext_yearly_archives
  AFTER INSERT OR UPDATE OR DELETE ON public.yearly_archives
  FOR EACH ROW EXECUTE FUNCTION public.log_audit_extended();

DROP TRIGGER IF EXISTS trg_audit_ext_yearly_imports ON public.yearly_imports;
CREATE TRIGGER trg_audit_ext_yearly_imports
  AFTER INSERT ON public.yearly_imports
  FOR EACH ROW EXECUTE FUNCTION public.log_audit_extended();

DROP TRIGGER IF EXISTS trg_audit_ext_sarvottam_points ON public.sarvottam_points;
CREATE TRIGGER trg_audit_ext_sarvottam_points
  AFTER INSERT OR UPDATE OR DELETE ON public.sarvottam_points
  FOR EACH ROW EXECUTE FUNCTION public.log_audit_extended();

DROP TRIGGER IF EXISTS trg_audit_ext_profiles ON public.profiles;
CREATE TRIGGER trg_audit_ext_profiles
  AFTER UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.log_audit_extended();

DROP TRIGGER IF EXISTS trg_audit_ext_app_settings ON public.app_settings;
CREATE TRIGGER trg_audit_ext_app_settings
  AFTER INSERT OR UPDATE OR DELETE ON public.app_settings
  FOR EACH ROW EXECUTE FUNCTION public.log_audit_extended();
