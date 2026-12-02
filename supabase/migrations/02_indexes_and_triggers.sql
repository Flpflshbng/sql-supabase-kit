CREATE INDEX IF NOT EXISTS idx_work_orders_created_by
  ON public.work_orders (created_by);

CREATE INDEX IF NOT EXISTS idx_work_orders_assigned_to
  ON public.work_orders (assigned_to);

CREATE INDEX IF NOT EXISTS idx_work_orders_status
  ON public.work_orders (status);

CREATE INDEX IF NOT EXISTS idx_work_orders_status_priority_created
  ON public.work_orders (status, priority, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_order_comments_order_created
  ON public.order_comments (order_id, created_at ASC);

CREATE INDEX IF NOT EXISTS idx_order_attachments_order_id
  ON public.order_attachments (order_id);