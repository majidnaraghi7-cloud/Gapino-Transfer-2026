CREATE INDEX IF NOT EXISTS payment_provider_events_order_id_idx
  ON private.payment_provider_events (order_id);

CREATE INDEX IF NOT EXISTS payment_refund_audit_refund_request_id_idx
  ON private.payment_refund_audit (refund_request_id);

CREATE INDEX IF NOT EXISTS report_review_audit_actor_id_idx
  ON private.report_review_audit (actor_id);
