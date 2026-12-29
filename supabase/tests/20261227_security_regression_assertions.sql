-- Read-only security regression assertions for the 2026-12-27 release hardening.
-- Run with a read-only database role or Supabase SQL editor; this file performs no writes.
WITH private_tables AS (
  SELECT c.oid,c.relname,c.relrowsecurity
  FROM pg_class c
  JOIN pg_namespace n ON n.oid=c.relnamespace
  WHERE n.nspname='private' AND c.relkind='r'
    AND c.relname = ANY (ARRAY[
      'gold_plan_price_history','media_cleanup_claims','report_review_audit',
      'account_deletion_requests','payment_provider_events','payment_receipts',
      'payment_refund_requests','payment_refund_audit','support_requests',
      'support_request_messages','support_request_audit'
    ])
),
checks AS (
  SELECT 'private_tables_present_and_rls_enabled' AS check_name,
    (count(*)=11 AND bool_and(relrowsecurity)) AS passed,
    count(*)::text || ' private tables checked' AS detail
  FROM private_tables
  UNION ALL
  SELECT 'private_tables_no_direct_client_or_service_select',
    bool_and(
      NOT has_table_privilege('anon',oid,'SELECT')
      AND NOT has_table_privilege('authenticated',oid,'SELECT')
      AND NOT has_table_privilege('service_role',oid,'SELECT')
    ),
    'No direct SELECT grants on audited private tables'
  FROM private_tables
  UNION ALL
  SELECT 'verified_payment_rpc_service_role_only',
    NOT has_function_privilege('anon','public.record_verified_payment(uuid,text,text,text,bigint,text)','EXECUTE')
    AND NOT has_function_privilege('authenticated','public.record_verified_payment(uuid,text,text,text,bigint,text)','EXECUTE')
    AND has_function_privilege('service_role','public.record_verified_payment(uuid,text,text,text,bigint,text)','EXECUTE')
    AND NOT has_function_privilege('anon','public.record_verified_refund(uuid,text,text,text,bigint,text)','EXECUTE')
    AND NOT has_function_privilege('authenticated','public.record_verified_refund(uuid,text,text,text,bigint,text)','EXECUTE')
    AND has_function_privilege('service_role','public.record_verified_refund(uuid,text,text,text,bigint,text)','EXECUTE'),
    'Payment/refund verification RPCs are executable only by service_role'
  UNION ALL
  SELECT 'moderator_public_wrappers_are_invoker',
    bool_and(NOT p.prosecdef),
    'Public moderator RPC wrappers use SECURITY INVOKER'
  FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='public' AND p.proname = ANY (ARRAY[
    'list_gapino_reports','review_gapino_report','list_order_refund_requests',
    'review_order_refund','list_support_requests','update_support_request_status'
  ])
  UNION ALL
  SELECT 'message_block_guard_insert_only',
    count(*)=1
    AND bool_and(pg_get_triggerdef(t.oid) ILIKE '%BEFORE INSERT%')
    AND bool_and(pg_get_triggerdef(t.oid) NOT ILIKE '%UPDATE%'),
    'messages_guard_direct_block must run only BEFORE INSERT'
  FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid
  WHERE NOT t.tgisinternal AND c.relname='messages'
    AND t.tgname='messages_guard_direct_block'
  UNION ALL
  SELECT 'direct_message_creation_checks_discovery_and_pair_lock',
    pg_get_functiondef(p.oid) ILIKE '%discoverable_by_username%'
    AND pg_get_functiondef(p.oid) ILIKE '%visibility%'
    AND pg_get_functiondef(p.oid) ILIKE '%lock_social_pair%',
    'Private direct-conversation RPC checks profile visibility and pair lock'
  FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='private' AND p.proname='get_or_create_direct_conversation'
  UNION ALL
  SELECT 'storage_upload_policies_use_cleanup_claim_lock',
    count(*)=5 AND bool_and(with_check ILIKE '%media_path_available%'),
    'Avatar, chat insert/update, post and story policies check cleanup claims'
  FROM pg_policies
  WHERE schemaname='storage' AND tablename='objects'
    AND policyname = ANY (ARRAY[
      'avatars_upload_own_folder','chat_attachments_upload_member_folder',
      'chat_attachments_update_sender','post_media_upload_own_folder',
      'story_media_upload_own_folder'
    ])
  UNION ALL
  SELECT 'reports_client_update_revoked',
    NOT has_table_privilege('authenticated','public.reports','UPDATE')
    AND NOT has_table_privilege('anon','public.reports','UPDATE'),
    'Clients cannot directly update moderation reports'
  UNION ALL
  SELECT 'media_cleanup_claims_rls_enabled',
    c.relrowsecurity,
    'private.media_cleanup_claims RLS state'
  FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
  WHERE n.nspname='private' AND c.relname='media_cleanup_claims'
)
SELECT check_name,passed,detail
FROM checks
ORDER BY check_name;
