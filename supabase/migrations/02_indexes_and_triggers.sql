CREATE INDEX IF NOT EXISTS idx_work_orders_created_by ON public.work_orders (created_by);
CREATE INDEX IF NOT EXISTS idx_work_orders_assigned_to ON public.work_orders (assigned_to);
CREATE INDEX IF NOT EXISTS idx_work_orders_status ON public.work_orders (status);
CREATE INDEX IF NOT EXISTS idx_work_orders_status_priority_created ON public.work_orders (status, priority, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_order_comments_order_created ON public.order_comments (order_id, created_at ASC);
CREATE INDEX IF NOT EXISTS idx_order_attachments_order_id ON public.order_attachments (order_id);

CREATE OR REPLACE FUNCTION public.handle_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at := NOW();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_profiles_updated_at ON public.profiles;
CREATE TRIGGER trg_profiles_updated_at BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

DROP TRIGGER IF EXISTS trg_work_orders_updated_at ON public.work_orders;
CREATE TRIGGER trg_work_orders_updated_at BEFORE UPDATE ON public.work_orders FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

CREATE OR REPLACE FUNCTION public.handle_order_resolution_timestamp()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.status IN ('resolved', 'closed') AND NEW.resolved_at IS NULL THEN
    NEW.resolved_at := NOW();
  ELSIF NEW.status IN ('open', 'in_progress') THEN
    NEW.resolved_at := NULL;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_work_orders_resolution_ts ON public.work_orders;
CREATE TRIGGER trg_work_orders_resolution_ts BEFORE INSERT OR UPDATE OF status ON public.work_orders FOR EACH ROW EXECUTE FUNCTION public.handle_order_resolution_timestamp();

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_full_name TEXT;
BEGIN
  v_full_name := NULLIF(trim(COALESCE(NEW.raw_user_meta_data ->> 'full_name', '')), '');
  IF v_full_name IS NULL OR char_length(v_full_name) < 2 THEN
    v_full_name := COALESCE(NULLIF(split_part(NEW.email, '@', 1), ''), 'Usuario');
  END IF;
  INSERT INTO public.profiles (id, full_name, role) VALUES (NEW.id, v_full_name, 'tecnico') ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

CREATE OR REPLACE FUNCTION public.get_dashboard_metrics()
RETURNS TABLE (
  total_orders BIGINT, open_count BIGINT, in_progress_count BIGINT,
  resolved_count BIGINT, closed_count BIGINT, critical_open_count BIGINT,
  avg_resolution_hours NUMERIC
) LANGUAGE sql STABLE SECURITY INVOKER SET search_path = public AS $$
  SELECT
    COUNT(*)::BIGINT,
    COUNT(*) FILTER (WHERE status = 'open')::BIGINT,
    COUNT(*) FILTER (WHERE status = 'in_progress')::BIGINT,
    COUNT(*) FILTER (WHERE status = 'resolved')::BIGINT,
    COUNT(*) FILTER (WHERE status = 'closed')::BIGINT,
    COUNT(*) FILTER (WHERE priority = 'critical' AND status IN ('open', 'in_progress'))::BIGINT,
    COALESCE(ROUND(AVG(EXTRACT(EPOCH FROM (resolved_at - created_at)) / 3600.0) FILTER (WHERE resolved_at IS NOT NULL)::NUMERIC, 2), 0)
  FROM public.work_orders;
$$;

GRANT EXECUTE ON FUNCTION public.get_dashboard_metrics() TO authenticated;
