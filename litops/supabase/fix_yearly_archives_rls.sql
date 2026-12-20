-- Fix RLS policy on yearly_archives (error 42501 on INSERT)
-- Run this script in your Supabase Dashboard -> SQL Editor.

ALTER TABLE public.yearly_archives ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Super admin can manage archives" ON public.yearly_archives;
DROP POLICY IF EXISTS "Admins can manage archives" ON public.yearly_archives;
DROP POLICY IF EXISTS "Authenticated users can view archives" ON public.yearly_archives;

CREATE POLICY "Authenticated users can view archives"
  ON public.yearly_archives
  FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Admins can manage archives"
  ON public.yearly_archives
  FOR ALL
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());
