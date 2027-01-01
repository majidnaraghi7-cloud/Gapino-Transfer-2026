REVOKE EXECUTE ON FUNCTION private.audit_report_status_change() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION private.cleanup_social_links_on_block() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION private.notify_follow_event() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION private.set_report_review_metadata() FROM PUBLIC, anon, authenticated;