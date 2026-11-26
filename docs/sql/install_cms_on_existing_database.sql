-- CAC CMS forward-installation candidate, revision cms-hosted-install-v1.
-- STATUS: BLOCKED. The publisher compatibility gate below intentionally raises
-- before ANY installation DDL. Do not delete/bypass it to install this candidate.
-- Automatic refresh stays enabled. A proposed guarded publisher replacement is
-- embedded AFTER the retained gate, together with the verified routing correction.
-- No installation SQL has been executed. This file is NOT release-ready.
-- Target: project uucneyuspeqpygiucfvr; PostgreSQL 17.11 discovery 2026-11-25.
-- Read docs/cms-existing-database-installation.md first. Backup and demonstrated
-- isolated restoration, publisher compatibility approval and execution tests
-- remain release prerequisites. No migration ledger is changed or repaired.
-- SQL Editor: eventual approved release must be selected/executed IN FULL as
-- postgres. Never run individual highlighted sections. No psql meta-commands.
-- One explicit transaction; no concurrent indexes, extensions, reset or seed.
-- Rows/IDs/obligations/numbers/ACLs survive unchanged. The captured publisher body
-- and routing trigger are the only existing-function replacements. Their hashes and
-- before/after preservation snapshots are separately recorded.
-- Re-execution/partial CMS state is rejected, never repaired or overwritten.
-- The source files below are immutable references, NOT an execution manifest.


-- Routing correction SHA256 fcdef4aa52b6506267d2f130d3ad3b7fb4fe7d64c1d18131c7c61b3f34a7f13b
-- 20261117020650_cms_scenario_workspace.sql SHA256 e97e0857d3e35d78611102f3e4f8709f774d79b3f790649e61642657110e7fbb
-- 20261117152243_cms_scenario_choices.sql SHA256 0e44598f0c06230c04d42aa4ef91a7191a18bb4469341f9fed43b885f5d614e3
-- 20261117155926_cms_draft_deletion.sql SHA256 338f6e44da5c28e8af623b8ee2c5e3fabda809239a1055da7413b25252250a74
-- 20261117163821_cms_scenario_deletion.sql SHA256 981a891d4f1a6dbd404681810dd7b3cce0ec5633853d02eb861d10075f6217cd
-- 20261117203330_cms_scenario_facts.sql SHA256 3cf9079539dafd6a4a5f151a0072f2994ab8f7df10b4d2ef068f5260a717aa59
-- 20261118003605_cms_persona_persistence.sql SHA256 cd4962a34af9ae544c74bd83509e9e48d06c069061dd89dcbdbf6219acfda07b
-- 20261118015750_cms_persona_preserve_expenses.sql SHA256 377b8f9957da94c60e82f62dee31b5b1170c2f59b959bf0015934091e9195655
-- 20261118043202_cms_persona_deletion.sql SHA256 79502beee2d74feb7699f86451318ac290e1cd4610a814f321bd9c79a3317d60
-- 20261118074410_cms_job_workspace.sql SHA256 2d28a7c1704a0f17de477c46a9d9c258b7f1c21ae75a414e92ae342c8e08c81f
-- 20261118130044_cms_publication_contract.sql SHA256 330ed334a53c1ddbbbb5fd970b5469230b368f26f3c36077249b6a0e48203c17
-- 20261118130349_cms_publication_preflight.sql SHA256 fecd44a81f8edd204df78ec3d1e1ee294db013e6a03eb096fe85f25d629d2b81
-- 20261118131554_cms_atomic_publication.sql SHA256 7506791336bed20f97a4e3f16b382d2ec0ddbf0dff64530482515ac7db769d94
-- 20261118185602_cms_minimum_publication.sql SHA256 cfb30394e35c42765965fd901d9b493c82a24b15d60d31fbb39a6c75a46f4758


BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '120s';
SET LOCAL search_path = pg_catalog, public;

-- 1. Compare actual catalog effects, not migration-history identifiers.
DO $cms_preconditions$
DECLARE
 reference constant jsonb := $cms_reference${
"columns": [
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "fact_id", "not_null": true, "table": "cac_service_facts", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "service_key", "not_null": true, "table": "cac_service_facts", "type": "character varying"},
{"default": null, "generated": "", "identity": "", "name": "fact_key", "not_null": true, "table": "cac_service_facts", "type": "character varying"},
{"default": null, "generated": "", "identity": "", "name": "fact_title", "not_null": true, "table": "cac_service_facts", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "value", "not_null": true, "table": "cac_service_facts", "type": "numeric"},
{"default": null, "generated": "", "identity": "", "name": "unit", "not_null": true, "table": "cac_service_facts", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "reporting_year", "not_null": true, "table": "cac_service_facts", "type": "integer"},
{"default": null, "generated": "", "identity": "", "name": "service_key", "not_null": true, "table": "cac_services", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "service_name", "not_null": true, "table": "cac_services", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "confirmed_by", "not_null": true, "table": "cac_services", "type": "uuid"},
{"default": "now()", "generated": "", "identity": "", "name": "confirmed_at", "not_null": true, "table": "cac_services", "type": "timestamp with time zone"},
{"default": null, "generated": "", "identity": "", "name": "user_id", "not_null": true, "table": "cac_staff", "type": "uuid"},
{"default": "true", "generated": "", "identity": "", "name": "active", "not_null": true, "table": "cac_staff", "type": "boolean"},
{"default": "now()", "generated": "", "identity": "", "name": "provisioned_at", "not_null": true, "table": "cac_staff", "type": "timestamp with time zone"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "support_effect_id", "not_null": true, "table": "cac_support_effects", "type": "uuid"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "choice_id", "not_null": true, "table": "cac_support_effects", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "assistance_amount", "not_null": false, "table": "cac_support_effects", "type": "numeric"},
{"default": null, "generated": "", "identity": "", "name": "response_text", "not_null": false, "table": "cac_support_effects", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "explanation", "not_null": false, "table": "cac_support_effects", "type": "text"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "version_id", "not_null": false, "table": "cac_support_effects", "type": "uuid"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "category_id", "not_null": true, "table": "categories", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "name", "not_null": true, "table": "categories", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "description", "not_null": false, "table": "categories", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "created_at", "not_null": false, "table": "categories", "type": "timestamp with time zone"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "choice_id", "not_null": true, "table": "choices", "type": "uuid"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "scenario_id", "not_null": true, "table": "choices", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "choice_text", "not_null": false, "table": "choices", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "balance_change", "not_null": false, "table": "choices", "type": "numeric"},
{"default": null, "generated": "", "identity": "", "name": "response_text", "not_null": false, "table": "choices", "type": "text"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "next_scenario_id", "not_null": false, "table": "choices", "type": "uuid"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "version_id", "not_null": false, "table": "choices", "type": "uuid"},
{"default": "false", "generated": "", "identity": "", "name": "requires_cac", "not_null": true, "table": "choices", "type": "boolean"},
{"default": "0", "generated": "", "identity": "", "name": "upfront_cost", "not_null": true, "table": "choices", "type": "numeric"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "version_id", "not_null": true, "table": "content_versions", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "version_number", "not_null": true, "table": "content_versions", "type": "smallint"},
{"default": null, "generated": "", "identity": "", "name": "status", "not_null": false, "table": "content_versions", "type": "text"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "created_by", "not_null": false, "table": "content_versions", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "created_at", "not_null": false, "table": "content_versions", "type": "timestamp with time zone"},
{"default": null, "generated": "", "identity": "", "name": "published_at", "not_null": false, "table": "content_versions", "type": "timestamp with time zone"},
{"default": null, "generated": "", "identity": "", "name": "change_summary", "not_null": false, "table": "content_versions", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "category_key", "not_null": true, "table": "explorer_categories", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "name", "not_null": true, "table": "explorer_categories", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "short_label", "not_null": true, "table": "explorer_categories", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "description", "not_null": true, "table": "explorer_categories", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "icon_key", "not_null": true, "table": "explorer_categories", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "display_order", "not_null": true, "table": "explorer_categories", "type": "integer"},
{"default": null, "generated": "", "identity": "", "name": "visualization_type", "not_null": true, "table": "explorer_categories", "type": "text"},
{"default": "true", "generated": "", "identity": "", "name": "published", "not_null": true, "table": "explorer_categories", "type": "boolean"},
{"default": "now()", "generated": "", "identity": "", "name": "created_at", "not_null": true, "table": "explorer_categories", "type": "timestamp with time zone"},
{"default": "now()", "generated": "", "identity": "", "name": "updated_at", "not_null": true, "table": "explorer_categories", "type": "timestamp with time zone"},
{"default": null, "generated": "", "identity": "", "name": "source_id", "not_null": true, "table": "explorer_sources", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "name", "not_null": true, "table": "explorer_sources", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "title", "not_null": true, "table": "explorer_sources", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "url", "not_null": true, "table": "explorer_sources", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "access_method", "not_null": true, "table": "explorer_sources", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "update_cadence", "not_null": false, "table": "explorer_sources", "type": "text"},
{"default": "now()", "generated": "", "identity": "", "name": "created_at", "not_null": true, "table": "explorer_sources", "type": "timestamp with time zone"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "observation_id", "not_null": true, "table": "explorer_statistic_observations", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "statistic_key", "not_null": true, "table": "explorer_statistic_observations", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "value", "not_null": true, "table": "explorer_statistic_observations", "type": "numeric"},
{"default": null, "generated": "", "identity": "", "name": "value_high", "not_null": false, "table": "explorer_statistic_observations", "type": "numeric"},
{"default": null, "generated": "", "identity": "", "name": "period_label", "not_null": true, "table": "explorer_statistic_observations", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "period_start", "not_null": false, "table": "explorer_statistic_observations", "type": "date"},
{"default": null, "generated": "", "identity": "", "name": "period_end", "not_null": false, "table": "explorer_statistic_observations", "type": "date"},
{"default": "''::text", "generated": "", "identity": "", "name": "revision_key", "not_null": true, "table": "explorer_statistic_observations", "type": "text"},
{"default": "now()", "generated": "", "identity": "", "name": "retrieved_at", "not_null": true, "table": "explorer_statistic_observations", "type": "timestamp with time zone"},
{"default": null, "generated": "", "identity": "", "name": "retrieval_method", "not_null": true, "table": "explorer_statistic_observations", "type": "text"},
{"default": "'staged'::text", "generated": "", "identity": "", "name": "status", "not_null": true, "table": "explorer_statistic_observations", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "published_at", "not_null": false, "table": "explorer_statistic_observations", "type": "timestamp with time zone"},
{"default": null, "generated": "", "identity": "", "name": "published_by", "not_null": false, "table": "explorer_statistic_observations", "type": "uuid"},
{"default": "now()", "generated": "", "identity": "", "name": "created_at", "not_null": true, "table": "explorer_statistic_observations", "type": "timestamp with time zone"},
{"default": null, "generated": "", "identity": "", "name": "statistic_key", "not_null": true, "table": "explorer_statistics", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "category_key", "not_null": true, "table": "explorer_statistics", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "source_id", "not_null": true, "table": "explorer_statistics", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "title", "not_null": true, "table": "explorer_statistics", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "description", "not_null": true, "table": "explorer_statistics", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "context_note", "not_null": false, "table": "explorer_statistics", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "unit", "not_null": true, "table": "explorer_statistics", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "geography", "not_null": true, "table": "explorer_statistics", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "geography_code", "not_null": false, "table": "explorer_statistics", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "visualization_type", "not_null": true, "table": "explorer_statistics", "type": "text"},
{"default": "'{}'::jsonb", "generated": "", "identity": "", "name": "visualization_config", "not_null": true, "table": "explorer_statistics", "type": "jsonb"},
{"default": "'{}'::jsonb", "generated": "", "identity": "", "name": "source_reference", "not_null": true, "table": "explorer_statistics", "type": "jsonb"},
{"default": "false", "generated": "", "identity": "", "name": "is_derived", "not_null": true, "table": "explorer_statistics", "type": "boolean"},
{"default": null, "generated": "", "identity": "", "name": "derivation_note", "not_null": false, "table": "explorer_statistics", "type": "text"},
{"default": "1", "generated": "", "identity": "", "name": "display_order", "not_null": true, "table": "explorer_statistics", "type": "integer"},
{"default": "true", "generated": "", "identity": "", "name": "active", "not_null": true, "table": "explorer_statistics", "type": "boolean"},
{"default": null, "generated": "", "identity": "", "name": "last_checked_at", "not_null": false, "table": "explorer_statistics", "type": "timestamp with time zone"},
{"default": "now()", "generated": "", "identity": "", "name": "created_at", "not_null": true, "table": "explorer_statistics", "type": "timestamp with time zone"},
{"default": "now()", "generated": "", "identity": "", "name": "updated_at", "not_null": true, "table": "explorer_statistics", "type": "timestamp with time zone"},
{"default": null, "generated": "", "identity": "", "name": "period", "not_null": true, "table": "game_data_refresh_runs", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "status", "not_null": true, "table": "game_data_refresh_runs", "type": "text"},
{"default": "now()", "generated": "", "identity": "", "name": "claimed_at", "not_null": true, "table": "game_data_refresh_runs", "type": "timestamp with time zone"},
{"default": null, "generated": "", "identity": "", "name": "result", "not_null": false, "table": "game_data_refresh_runs", "type": "jsonb"},
{"default": null, "generated": "", "identity": "", "name": "rentcast_cache", "not_null": false, "table": "game_data_refresh_runs", "type": "jsonb"},
{"default": null, "generated": "", "identity": "", "name": "rentcast_attempted_at", "not_null": false, "table": "game_data_refresh_runs", "type": "timestamp with time zone"},
{"default": null, "generated": "", "identity": "", "name": "published_version", "not_null": false, "table": "game_data_refresh_runs", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "session_id", "not_null": true, "table": "group_employment_votes", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "participant_id", "not_null": true, "table": "group_employment_votes", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "stage", "not_null": true, "table": "group_employment_votes", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "option_id", "not_null": true, "table": "group_employment_votes", "type": "text"},
{"default": "now()", "generated": "", "identity": "", "name": "updated_at", "not_null": true, "table": "group_employment_votes", "type": "timestamp with time zone"},
{"default": null, "generated": "", "identity": "", "name": "session_id", "not_null": true, "table": "group_job_votes", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "participant_id", "not_null": true, "table": "group_job_votes", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "job_id", "not_null": true, "table": "group_job_votes", "type": "uuid"},
{"default": "now()", "generated": "", "identity": "", "name": "updated_at", "not_null": true, "table": "group_job_votes", "type": "timestamp with time zone"},
{"default": null, "generated": "", "identity": "", "name": "session_id", "not_null": true, "table": "group_participants", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "user_id", "not_null": true, "table": "group_participants", "type": "uuid"},
{"default": "now()", "generated": "", "identity": "", "name": "joined_at", "not_null": true, "table": "group_participants", "type": "timestamp with time zone"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "participant_id", "not_null": true, "table": "group_participants", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "persona_id", "not_null": false, "table": "group_participants", "type": "uuid"},
{"default": "false", "generated": "", "identity": "", "name": "is_ready", "not_null": true, "table": "group_participants", "type": "boolean"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "bill_id", "not_null": true, "table": "group_private.bill_occurrences", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "session_id", "not_null": true, "table": "group_private.bill_occurrences", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "expense_id", "not_null": true, "table": "group_private.bill_occurrences", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "due_day", "not_null": true, "table": "group_private.bill_occurrences", "type": "integer"},
{"default": null, "generated": "", "identity": "", "name": "name", "not_null": true, "table": "group_private.bill_occurrences", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "principal", "not_null": true, "table": "group_private.bill_occurrences", "type": "numeric"},
{"default": null, "generated": "", "identity": "", "name": "late_fee", "not_null": true, "table": "group_private.bill_occurrences", "type": "numeric"},
{"default": null, "generated": "", "identity": "", "name": "ignored_at", "not_null": false, "table": "group_private.bill_occurrences", "type": "timestamp with time zone"},
{"default": null, "generated": "", "identity": "", "name": "paid_day", "not_null": false, "table": "group_private.bill_occurrences", "type": "integer"},
{"default": null, "generated": "", "identity": "", "name": "session_id", "not_null": true, "table": "group_private.bill_votes", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "bill_id", "not_null": true, "table": "group_private.bill_votes", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "participant_id", "not_null": true, "table": "group_private.bill_votes", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "choice", "not_null": true, "table": "group_private.bill_votes", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "user_id", "not_null": true, "table": "group_private.join_attempts", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "window_start", "not_null": true, "table": "group_private.join_attempts", "type": "timestamp with time zone"},
{"default": null, "generated": "", "identity": "", "name": "attempts", "not_null": true, "table": "group_private.join_attempts", "type": "integer"},
{"default": null, "generated": "", "identity": "", "name": "session_id", "not_null": true, "table": "group_session_questions", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "position", "not_null": true, "table": "group_session_questions", "type": "integer"},
{"default": null, "generated": "", "identity": "", "name": "scenario_id", "not_null": false, "table": "group_session_questions", "type": "uuid"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "session_id", "not_null": true, "table": "group_sessions", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "join_code", "not_null": true, "table": "group_sessions", "type": "text"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "facilitator_user_id", "not_null": false, "table": "group_sessions", "type": "uuid"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "current_scenario_id", "not_null": false, "table": "group_sessions", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "round_deadline", "not_null": false, "table": "group_sessions", "type": "timestamp with time zone"},
{"default": "now()", "generated": "", "identity": "", "name": "created_at", "not_null": true, "table": "group_sessions", "type": "timestamp with time zone"},
{"default": "'open'::text", "generated": "", "identity": "", "name": "status", "not_null": true, "table": "group_sessions", "type": "text"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "version_id", "not_null": true, "table": "group_sessions", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "host_user_id", "not_null": false, "table": "group_sessions", "type": "uuid"},
{"default": "60", "generated": "", "identity": "", "name": "decision_duration_seconds", "not_null": true, "table": "group_sessions", "type": "integer"},
{"default": "'lobby'::text", "generated": "", "identity": "", "name": "round_state", "not_null": true, "table": "group_sessions", "type": "text"},
{"default": "0", "generated": "", "identity": "", "name": "current_question_number", "not_null": true, "table": "group_sessions", "type": "integer"},
{"default": "'scenario'::text", "generated": "", "identity": "", "name": "round_type", "not_null": true, "table": "group_sessions", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "selected_job_id", "not_null": false, "table": "group_sessions", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "selected_persona_id", "not_null": false, "table": "group_sessions", "type": "uuid"},
{"default": "false", "generated": "", "identity": "", "name": "cac_support_enabled", "not_null": true, "table": "group_sessions", "type": "boolean"},
{"default": null, "generated": "", "identity": "", "name": "shared_balance", "not_null": false, "table": "group_sessions", "type": "numeric"},
{"default": "'household'::text", "generated": "", "identity": "", "name": "employment_stage", "not_null": true, "table": "group_sessions", "type": "text"},
{"default": "1", "generated": "", "identity": "", "name": "employment_attempt", "not_null": true, "table": "group_sessions", "type": "integer"},
{"default": "false", "generated": "", "identity": "", "name": "employment_prepared", "not_null": true, "table": "group_sessions", "type": "boolean"},
{"default": null, "generated": "", "identity": "", "name": "clothing_choice", "not_null": false, "table": "group_sessions", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "interview_hired", "not_null": false, "table": "group_sessions", "type": "boolean"},
{"default": "0", "generated": "", "identity": "", "name": "weekly_income", "not_null": true, "table": "group_sessions", "type": "numeric"},
{"default": "false", "generated": "", "identity": "", "name": "ended_by_host", "not_null": true, "table": "group_sessions", "type": "boolean"},
{"default": null, "generated": "", "identity": "", "name": "last_payday", "not_null": false, "table": "group_sessions", "type": "integer"},
{"default": null, "generated": "", "identity": "", "name": "active_bill_id", "not_null": false, "table": "group_sessions", "type": "uuid"},
{"default": "0", "generated": "", "identity": "", "name": "bill_vote_round", "not_null": true, "table": "group_sessions", "type": "integer"},
{"default": null, "generated": "", "identity": "", "name": "session_id", "not_null": true, "table": "group_votes", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "scenario_id", "not_null": true, "table": "group_votes", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "participant_id", "not_null": true, "table": "group_votes", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "choice_id", "not_null": true, "table": "group_votes", "type": "uuid"},
{"default": "now()", "generated": "", "identity": "", "name": "updated_at", "not_null": true, "table": "group_votes", "type": "timestamp with time zone"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "id", "not_null": true, "table": "integration_test", "type": "uuid"},
{"default": "auth.uid()", "generated": "", "identity": "", "name": "owner_id", "not_null": true, "table": "integration_test", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "message", "not_null": true, "table": "integration_test", "type": "text"},
{"default": "now()", "generated": "", "identity": "", "name": "created_at", "not_null": true, "table": "integration_test", "type": "timestamp with time zone"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "job_id", "not_null": true, "table": "jobs", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "version_id", "not_null": false, "table": "jobs", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "soc_code", "not_null": true, "table": "jobs", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "title", "not_null": true, "table": "jobs", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "description", "not_null": false, "table": "jobs", "type": "text"},
{"default": "'12060'::text", "generated": "", "identity": "", "name": "area_code", "not_null": true, "table": "jobs", "type": "text"},
{"default": "'Atlanta-Sandy Springs-Roswell, GA'::text", "generated": "", "identity": "", "name": "area_name", "not_null": true, "table": "jobs", "type": "text"},
{"default": "'MSA'::text", "generated": "", "identity": "", "name": "geography_level", "not_null": true, "table": "jobs", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "wage_year", "not_null": false, "table": "jobs", "type": "integer"},
{"default": null, "generated": "", "identity": "", "name": "median_hourly_wage", "not_null": false, "table": "jobs", "type": "numeric(10,2)"},
{"default": "40", "generated": "", "identity": "", "name": "hours_per_week", "not_null": true, "table": "jobs", "type": "numeric(5,2)"},
{"default": "round((median_hourly_wage * hours_per_week), 2)", "generated": "s", "identity": "", "name": "weekly_gross_income", "not_null": false, "table": "jobs", "type": "numeric(12,2)"},
{"default": null, "generated": "", "identity": "", "name": "entry_education", "not_null": false, "table": "jobs", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "related_experience", "not_null": false, "table": "jobs", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "on_job_training", "not_null": false, "table": "jobs", "type": "text"},
{"default": "'{}'::jsonb", "generated": "", "identity": "", "name": "simulation_requirements", "not_null": true, "table": "jobs", "type": "jsonb"},
{"default": "'https://www.bls.gov/oes/tables.htm'::text", "generated": "", "identity": "", "name": "wage_source_url", "not_null": true, "table": "jobs", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "requirements_source_url", "not_null": false, "table": "jobs", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "reviewed_at", "not_null": false, "table": "jobs", "type": "timestamp with time zone"},
{"default": null, "generated": "", "identity": "", "name": "last_synced_at", "not_null": false, "table": "jobs", "type": "timestamp with time zone"},
{"default": "false", "generated": "", "identity": "", "name": "is_approved", "not_null": true, "table": "jobs", "type": "boolean"},
{"default": "false", "generated": "", "identity": "", "name": "is_active", "not_null": true, "table": "jobs", "type": "boolean"},
{"default": "now()", "generated": "", "identity": "", "name": "created_at", "not_null": true, "table": "jobs", "type": "timestamp with time zone"},
{"default": null, "generated": "", "identity": "", "name": "needs_english_skills", "not_null": false, "table": "jobs", "type": "boolean"},
{"default": null, "generated": "", "identity": "", "name": "needs_computer_skills", "not_null": false, "table": "jobs", "type": "boolean"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "expense_id", "not_null": true, "table": "persona_expenses", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "persona_id", "not_null": true, "table": "persona_expenses", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "name", "not_null": true, "table": "persona_expenses", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "amount", "not_null": true, "table": "persona_expenses", "type": "numeric"},
{"default": null, "generated": "", "identity": "", "name": "first_due_day", "not_null": true, "table": "persona_expenses", "type": "smallint"},
{"default": null, "generated": "", "identity": "", "name": "repeat_interval_days", "not_null": false, "table": "persona_expenses", "type": "smallint"},
{"default": null, "generated": "", "identity": "", "name": "version_id", "not_null": true, "table": "persona_expenses", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "late_fee_amount", "not_null": true, "table": "persona_expenses", "type": "numeric"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "persona_id", "not_null": true, "table": "personas", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "name", "not_null": true, "table": "personas", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "description", "not_null": false, "table": "personas", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "general_starting_balance", "not_null": false, "table": "personas", "type": "numeric"},
{"default": null, "generated": "", "identity": "", "name": "weekly_income", "not_null": false, "table": "personas", "type": "numeric"},
{"default": null, "generated": "", "identity": "", "name": "version_id", "not_null": false, "table": "personas", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "starting_job_id", "not_null": false, "table": "personas", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "has_english_skills", "not_null": false, "table": "personas", "type": "boolean"},
{"default": null, "generated": "", "identity": "", "name": "has_computer_skills", "not_null": false, "table": "personas", "type": "boolean"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "response_id", "not_null": true, "table": "player_responses", "type": "uuid"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "playthrough_id", "not_null": true, "table": "player_responses", "type": "uuid"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "choice_id", "not_null": false, "table": "player_responses", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "balance_change_applied", "not_null": false, "table": "player_responses", "type": "numeric"},
{"default": null, "generated": "", "identity": "", "name": "balance_after", "not_null": false, "table": "player_responses", "type": "numeric"},
{"default": null, "generated": "", "identity": "", "name": "answered_at", "not_null": false, "table": "player_responses", "type": "timestamp with time zone"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "version_id", "not_null": false, "table": "player_responses", "type": "uuid"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "playthrough_expense_id", "not_null": true, "table": "playthrough_expenses", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "playthrough_id", "not_null": true, "table": "playthrough_expenses", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "expense_id", "not_null": true, "table": "playthrough_expenses", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "due_day", "not_null": true, "table": "playthrough_expenses", "type": "smallint"},
{"default": null, "generated": "", "identity": "", "name": "amount_due", "not_null": true, "table": "playthrough_expenses", "type": "numeric"},
{"default": null, "generated": "", "identity": "", "name": "paid_at", "not_null": false, "table": "playthrough_expenses", "type": "timestamp with time zone"},
{"default": null, "generated": "", "identity": "", "name": "version_id", "not_null": true, "table": "playthrough_expenses", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "name_snapshot", "not_null": true, "table": "playthrough_expenses", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "late_fee_amount", "not_null": true, "table": "playthrough_expenses", "type": "numeric"},
{"default": null, "generated": "", "identity": "", "name": "ignored_at", "not_null": false, "table": "playthrough_expenses", "type": "timestamp with time zone"},
{"default": null, "generated": "", "identity": "", "name": "paid_day", "not_null": false, "table": "playthrough_expenses", "type": "smallint"},
{"default": null, "generated": "", "identity": "", "name": "payment_balance_after", "not_null": false, "table": "playthrough_expenses", "type": "numeric"},
{"default": "false", "generated": "", "identity": "", "name": "paid_with_cac", "not_null": true, "table": "playthrough_expenses", "type": "boolean"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "playthrough_id", "not_null": true, "table": "playthroughs", "type": "uuid"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "persona_id", "not_null": true, "table": "playthroughs", "type": "uuid"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "current_scenario_id", "not_null": false, "table": "playthroughs", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "current_balance", "not_null": false, "table": "playthroughs", "type": "numeric"},
{"default": null, "generated": "", "identity": "", "name": "current_day", "not_null": false, "table": "playthroughs", "type": "smallint"},
{"default": null, "generated": "", "identity": "", "name": "cac_support_enabledabled", "not_null": false, "table": "playthroughs", "type": "boolean"},
{"default": null, "generated": "", "identity": "", "name": "status", "not_null": false, "table": "playthroughs", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "started_at", "not_null": false, "table": "playthroughs", "type": "timestamp with time zone"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "version_id", "not_null": false, "table": "playthroughs", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "session_id", "not_null": false, "table": "playthroughs", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "employment_state", "not_null": false, "table": "playthroughs", "type": "jsonb"},
{"default": null, "generated": "", "identity": "", "name": "current_job_id", "not_null": false, "table": "playthroughs", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "owner_user_id", "not_null": false, "table": "playthroughs", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "participant_id", "not_null": false, "table": "playthroughs", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "period", "not_null": true, "table": "rentcast_monthly_zip_cache", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "zip_code", "not_null": true, "table": "rentcast_monthly_zip_cache", "type": "text"},
{"default": "now()", "generated": "", "identity": "", "name": "attempted_at", "not_null": true, "table": "rentcast_monthly_zip_cache", "type": "timestamp with time zone"},
{"default": null, "generated": "", "identity": "", "name": "cache", "not_null": false, "table": "rentcast_monthly_zip_cache", "type": "jsonb"},
{"default": null, "generated": "", "identity": "", "name": "expense_id", "not_null": true, "table": "scenario_bill_links", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "scenario_id", "not_null": true, "table": "scenario_bill_links", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "version_id", "not_null": true, "table": "scenario_bill_links", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "version_id", "not_null": true, "table": "scenario_edition_prices", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "clothing_cost", "not_null": true, "table": "scenario_edition_prices", "type": "numeric"},
{"default": null, "generated": "", "identity": "", "name": "source_snapshot", "not_null": true, "table": "scenario_edition_prices", "type": "jsonb"},
{"default": null, "generated": "", "identity": "", "name": "scenario_id", "not_null": true, "table": "scenario_fact_copy", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "version_id", "not_null": true, "table": "scenario_fact_copy", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "fact_role", "not_null": true, "table": "scenario_fact_copy", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "semantic_key", "not_null": true, "table": "scenario_fact_copy", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "display_text", "not_null": true, "table": "scenario_fact_copy", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "source_url", "not_null": true, "table": "scenario_fact_copy", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "reporting_period", "not_null": false, "table": "scenario_fact_copy", "type": "text"},
{"default": "'{}'::jsonb", "generated": "", "identity": "", "name": "evidence", "not_null": true, "table": "scenario_fact_copy", "type": "jsonb"},
{"default": "'fact'::text", "generated": "", "identity": "", "name": "copy_kind", "not_null": true, "table": "scenario_fact_copy", "type": "text"},
{"default": "false", "generated": "", "identity": "", "name": "verified", "not_null": true, "table": "scenario_fact_copy", "type": "boolean"},
{"default": null, "generated": "", "identity": "", "name": "scenario_id", "not_null": true, "table": "scenario_library_metadata", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "version_id", "not_null": true, "table": "scenario_library_metadata", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "library_key", "not_null": true, "table": "scenario_library_metadata", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "engine", "not_null": true, "table": "scenario_library_metadata", "type": "text"},
{"default": "false", "generated": "", "identity": "", "name": "requires_employment", "not_null": true, "table": "scenario_library_metadata", "type": "boolean"},
{"default": "true", "generated": "", "identity": "", "name": "enabled", "not_null": true, "table": "scenario_library_metadata", "type": "boolean"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "scenario_id", "not_null": true, "table": "scenario_statistics", "type": "uuid"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "statistic_id", "not_null": true, "table": "scenario_statistics", "type": "uuid"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "version_id", "not_null": false, "table": "scenario_statistics", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "fact_role", "not_null": false, "table": "scenario_statistics", "type": "text"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "scenario_id", "not_null": true, "table": "scenarios", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "title", "not_null": true, "table": "scenarios", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "description", "not_null": false, "table": "scenarios", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "default_day", "not_null": false, "table": "scenarios", "type": "smallint"},
{"default": null, "generated": "", "identity": "", "name": "version_id", "not_null": false, "table": "scenarios", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "category_id", "not_null": false, "table": "scenarios", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "persona_intent", "not_null": false, "table": "scenarios", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "schedule_type", "not_null": false, "table": "scenarios", "type": "text"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "statistic_id", "not_null": true, "table": "statistics", "type": "uuid"},
{"default": null, "generated": "", "identity": "", "name": "description", "not_null": true, "table": "statistics", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "value", "not_null": false, "table": "statistics", "type": "numeric"},
{"default": null, "generated": "", "identity": "", "name": "unit", "not_null": false, "table": "statistics", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "geography", "not_null": false, "table": "statistics", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "data_period", "not_null": false, "table": "statistics", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "source_url", "not_null": false, "table": "statistics", "type": "text"},
{"default": null, "generated": "", "identity": "", "name": "last_reviewed_at", "not_null": false, "table": "statistics", "type": "timestamp with time zone"},
{"default": "gen_random_uuid()", "generated": "", "identity": "", "name": "version_id", "not_null": false, "table": "statistics", "type": "uuid"}
],
"constraints": [
{"definition": "FOREIGN KEY (version_id) REFERENCES content_versions(version_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "group_sessions_version_id_fkey", "table": "group_sessions", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (version_id) REFERENCES content_versions(version_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "persona_expenses_version_id_fkey", "table": "persona_expenses", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (version_id) REFERENCES content_versions(version_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "personas_version_id_fkey", "table": "personas", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (version_id) REFERENCES content_versions(version_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "player_responses_version_id_fkey", "table": "player_responses", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (version_id) REFERENCES content_versions(version_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "playthrough_expenses_version_id_fkey", "table": "playthrough_expenses", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (version_id) REFERENCES content_versions(version_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "playthroughs_version_id_fkey", "table": "playthroughs", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (version_id) REFERENCES content_versions(version_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "scenario_statistics_version_id_fkey", "table": "scenario_statistics", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (version_id) REFERENCES content_versions(version_id)", "name": "statistics_version_id_fkey", "table": "statistics", "type": "f", "validated": true},
{"definition": "UNIQUE (idempotency_key)", "name": "schema_migrations_idempotency_key_key", "table": "supabase_migrations.schema_migrations", "type": "u", "validated": true},
{"definition": "CHECK ((soc_code ~ '^[0-9]{2}-[0-9]{4}$'::text))", "name": "jobs_soc_code_check", "table": "jobs", "type": "c", "validated": true},
{"definition": "FOREIGN KEY (session_id) REFERENCES group_sessions(session_id) ON DELETE CASCADE", "name": "group_participants_session_id_fkey", "table": "group_participants", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE", "name": "group_participants_user_id_fkey", "table": "group_participants", "type": "f", "validated": true},
{"definition": "CHECK ((length(btrim(message)) > 0))", "name": "integration_test_message_check", "table": "integration_test", "type": "c", "validated": true},
{"definition": "PRIMARY KEY (id)", "name": "integration_test_pkey", "table": "integration_test", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (owner_id) REFERENCES auth.users(id) ON DELETE CASCADE", "name": "integration_test_owner_id_fkey", "table": "integration_test", "type": "f", "validated": true},
{"definition": "PRIMARY KEY (persona_id)", "name": "personas_pkey", "table": "personas", "type": "p", "validated": true},
{"definition": "PRIMARY KEY (scenario_id)", "name": "scenarios_pkey", "table": "scenarios", "type": "p", "validated": true},
{"definition": "PRIMARY KEY (choice_id)", "name": "choices_pkey", "table": "choices", "type": "p", "validated": true},
{"definition": "PRIMARY KEY (statistic_id)", "name": "statistics_pkey", "table": "statistics", "type": "p", "validated": true},
{"definition": "PRIMARY KEY (scenario_id)", "name": "scenario_statistics_pkey", "table": "scenario_statistics", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (scenario_id) REFERENCES scenarios(scenario_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "scenario_statistics_scenario_id_fkey", "table": "scenario_statistics", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (statistic_id) REFERENCES statistics(statistic_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "scenario_statistics_statistic_id_fkey", "table": "scenario_statistics", "type": "f", "validated": true},
{"definition": "PRIMARY KEY (playthrough_id)", "name": "playthroughs_pkey", "table": "playthroughs", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (persona_id) REFERENCES personas(persona_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "playthroughs_persona_id_fkey", "table": "playthroughs", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (current_scenario_id) REFERENCES scenarios(scenario_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "playthroughs_current_scenario_id_fkey", "table": "playthroughs", "type": "f", "validated": true},
{"definition": "PRIMARY KEY (playthrough_expense_id)", "name": "playthrough_expenses_pkey", "table": "playthrough_expenses", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (playthrough_id) REFERENCES playthroughs(playthrough_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "playthrough_expenses_playthrough_id_fkey", "table": "playthrough_expenses", "type": "f", "validated": true},
{"definition": "PRIMARY KEY (response_id)", "name": "player_responses_pkey", "table": "player_responses", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (playthrough_id) REFERENCES playthroughs(playthrough_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "player_responses_playthrough_id_fkey", "table": "player_responses", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (choice_id) REFERENCES choices(choice_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "player_responses_choice_id_fkey", "table": "player_responses", "type": "f", "validated": true},
{"definition": "PRIMARY KEY (session_id)", "name": "group_sessions_pkey", "table": "group_sessions", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (current_scenario_id) REFERENCES scenarios(scenario_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "group_sessions_current_scenario_id_fkey", "table": "group_sessions", "type": "f", "validated": true},
{"definition": "PRIMARY KEY (expense_id)", "name": "persona_expenses_pkey", "table": "persona_expenses", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (persona_id) REFERENCES personas(persona_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "persona_expenses_persona_id_fkey", "table": "persona_expenses", "type": "f", "validated": true},
{"definition": "PRIMARY KEY (support_effect_id)", "name": "cac_support_effects_pkey", "table": "cac_support_effects", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (choice_id) REFERENCES choices(choice_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "cac_support_effects_choice_id_fkey", "table": "cac_support_effects", "type": "f", "validated": true},
{"definition": "PRIMARY KEY (version_id)", "name": "content_versions_pkey", "table": "content_versions", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (version_id) REFERENCES content_versions(version_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "cac_support_effects_version_id_fkey", "table": "cac_support_effects", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (version_id) REFERENCES content_versions(version_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "choices_version_id_fkey", "table": "choices", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (scenario_id) REFERENCES scenarios(scenario_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "choices_scenario_id_fkey", "table": "choices", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (next_scenario_id) REFERENCES scenarios(scenario_id) ON UPDATE CASCADE ON DELETE CASCADE", "name": "choices_next_scenario_id_fkey", "table": "choices", "type": "f", "validated": true},
{"definition": "PRIMARY KEY (version)", "name": "schema_migrations_pkey", "table": "supabase_migrations.schema_migrations", "type": "p", "validated": true},
{"definition": "CHECK ((geography_level = ANY (ARRAY['MSA'::text, 'STATE'::text])))", "name": "jobs_geography_level_check", "table": "jobs", "type": "c", "validated": true},
{"definition": "CHECK (((wage_year >= 2000) AND (wage_year <= 2100)))", "name": "jobs_wage_year_check", "table": "jobs", "type": "c", "validated": true},
{"definition": "CHECK ((median_hourly_wage >= (0)::numeric))", "name": "jobs_median_hourly_wage_check", "table": "jobs", "type": "c", "validated": true},
{"definition": "CHECK (((hours_per_week > (0)::numeric) AND (hours_per_week <= (168)::numeric)))", "name": "jobs_hours_per_week_check", "table": "jobs", "type": "c", "validated": true},
{"definition": "CHECK ((jsonb_typeof(simulation_requirements) = 'object'::text))", "name": "jobs_simulation_requirements_check", "table": "jobs", "type": "c", "validated": true},
{"definition": "CHECK (((NOT is_active) OR (is_approved AND (version_id IS NOT NULL) AND (median_hourly_wage IS NOT NULL) AND (wage_year IS NOT NULL) AND (reviewed_at IS NOT NULL))))", "name": "jobs_check", "table": "jobs", "type": "c", "validated": true},
{"definition": "PRIMARY KEY (job_id)", "name": "jobs_pkey", "table": "jobs", "type": "p", "validated": true},
{"definition": "UNIQUE (version_id, soc_code)", "name": "jobs_version_id_soc_code_key", "table": "jobs", "type": "u", "validated": true},
{"definition": "FOREIGN KEY (version_id) REFERENCES content_versions(version_id)", "name": "jobs_version_id_fkey", "table": "jobs", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (starting_job_id) REFERENCES jobs(job_id)", "name": "personas_starting_job_id_fkey", "table": "personas", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (current_job_id) REFERENCES jobs(job_id)", "name": "playthroughs_current_job_id_fkey", "table": "playthroughs", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (owner_user_id) REFERENCES auth.users(id) ON DELETE SET NULL", "name": "playthroughs_owner_user_id_fkey", "table": "playthroughs", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (host_user_id) REFERENCES auth.users(id) ON DELETE SET NULL", "name": "group_sessions_host_user_id_fkey", "table": "group_sessions", "type": "f", "validated": true},
{"definition": "PRIMARY KEY (session_id, user_id)", "name": "group_participants_pkey", "table": "group_participants", "type": "p", "validated": true},
{"definition": "PRIMARY KEY (user_id)", "name": "cac_staff_pkey", "table": "cac_staff", "type": "p", "validated": true},
{"definition": "PRIMARY KEY (category_id)", "name": "categories_pkey", "table": "categories", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (category_id) REFERENCES categories(category_id) ON UPDATE RESTRICT ON DELETE RESTRICT", "name": "scenarios_category_id_fkey", "table": "scenarios", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (persona_intent) REFERENCES personas(persona_id) ON UPDATE RESTRICT ON DELETE RESTRICT", "name": "scenarios_persona_intent_fkey", "table": "scenarios", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (version_id) REFERENCES content_versions(version_id) ON UPDATE RESTRICT ON DELETE RESTRICT", "name": "scenarios_version_id_fkey", "table": "scenarios", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (user_id) REFERENCES auth.users(id)", "name": "cac_staff_user_id_fkey", "table": "cac_staff", "type": "f", "validated": true},
{"definition": "CHECK ((service_key ~ '^[a-z][a-z0-9_]{1,99}$'::text))", "name": "cac_services_service_key_check", "table": "cac_services", "type": "c", "validated": true},
{"definition": "CHECK (((length(btrim(service_name)) >= 1) AND (length(btrim(service_name)) <= 200)))", "name": "cac_services_service_name_check", "table": "cac_services", "type": "c", "validated": true},
{"definition": "PRIMARY KEY (service_key)", "name": "cac_services_pkey", "table": "cac_services", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (confirmed_by) REFERENCES auth.users(id)", "name": "cac_services_confirmed_by_fkey", "table": "cac_services", "type": "f", "validated": true},
{"definition": "PRIMARY KEY (fact_id)", "name": "cac_service_facts_pkey", "table": "cac_service_facts", "type": "p", "validated": true},
{"definition": "UNIQUE (service_key, fact_key, reporting_year)", "name": "cac_service_facts_identity", "table": "cac_service_facts", "type": "u", "validated": true},
{"definition": "FOREIGN KEY (service_key) REFERENCES cac_services(service_key)", "name": "cac_service_facts_service_fkey", "table": "cac_service_facts", "type": "f", "validated": true},
{"definition": "CHECK (((fact_key)::text ~ '^[a-z][a-z0-9_]{1,99}$'::text))", "name": "cac_service_facts_key", "table": "cac_service_facts", "type": "c", "validated": true},
{"definition": "CHECK (((reporting_year >= 1900) AND (reporting_year <= 2199)))", "name": "cac_service_facts_year", "table": "cac_service_facts", "type": "c", "validated": true},
{"definition": "CHECK (((value)::text <> ALL (ARRAY['NaN'::text, 'Infinity'::text, '-Infinity'::text])))", "name": "cac_service_facts_finite", "table": "cac_service_facts", "type": "c", "validated": true},
{"definition": "UNIQUE (playthrough_id, version_id)", "name": "playthroughs_bill_edition_key", "table": "playthroughs", "type": "u", "validated": true},
{"definition": "UNIQUE (expense_id, version_id)", "name": "persona_expenses_bill_edition_key", "table": "persona_expenses", "type": "u", "validated": true},
{"definition": "CHECK ((length(btrim(name)) > 0))", "name": "persona_expenses_bill_name", "table": "persona_expenses", "type": "c", "validated": true},
{"definition": "CHECK (((amount >= (0)::numeric) AND (amount < ('10000000000'::bigint)::numeric) AND (amount = round(amount, 2)) AND (late_fee_amount >= (0)::numeric) AND (late_fee_amount < ('10000000000'::bigint)::numeric) AND (late_fee_amount = round(late_fee_amount, 2))))", "name": "persona_expenses_bill_money", "table": "persona_expenses", "type": "c", "validated": true},
{"definition": "CHECK (((first_due_day >= 1) AND ((repeat_interval_days IS NULL) OR (repeat_interval_days > 0))))", "name": "persona_expenses_bill_schedule", "table": "persona_expenses", "type": "c", "validated": true},
{"definition": "UNIQUE (playthrough_id, expense_id, due_day)", "name": "playthrough_expenses_bill_occurrence_key", "table": "playthrough_expenses", "type": "u", "validated": true},
{"definition": "FOREIGN KEY (playthrough_id, version_id) REFERENCES playthroughs(playthrough_id, version_id)", "name": "playthrough_expenses_bill_run_edition_fk", "table": "playthrough_expenses", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (expense_id, version_id) REFERENCES persona_expenses(expense_id, version_id)", "name": "playthrough_expenses_bill_definition_edition_fk", "table": "playthrough_expenses", "type": "f", "validated": true},
{"definition": "CHECK (((length(btrim(name_snapshot)) > 0) AND ((due_day >= 1) AND (due_day <= 30)) AND (amount_due >= (0)::numeric) AND (amount_due < ('10000000000'::bigint)::numeric) AND (amount_due = round(amount_due, 2)) AND (late_fee_amount >= (0)::numeric) AND (late_fee_amount < ('10000000000'::bigint)::numeric) AND (late_fee_amount = round(late_fee_amount, 2))))", "name": "playthrough_expenses_bill_snapshot", "table": "playthrough_expenses", "type": "c", "validated": true},
{"definition": "CHECK ((library_key ~ '^D[0-9]{3}$'::text))", "name": "scenario_library_metadata_library_key_check", "table": "scenario_library_metadata", "type": "c", "validated": true},
{"definition": "CHECK ((((paid_at IS NULL) AND (paid_day IS NULL) AND (payment_balance_after IS NULL)) OR ((paid_at IS NOT NULL) AND (paid_day IS NOT NULL) AND (payment_balance_after IS NOT NULL) AND ((paid_day >= due_day) AND (paid_day <= 30)) AND (payment_balance_after >= (0)::numeric) AND (payment_balance_after < 'Infinity'::numeric) AND (payment_balance_after = round(payment_balance_after, 2)) AND ((ignored_at IS NULL) OR (ignored_at <= paid_at)))))", "name": "playthrough_expenses_bill_payment", "table": "playthrough_expenses", "type": "c", "validated": true},
{"definition": "CHECK ((fact_role = ANY (ARRAY['general'::text, 'cac'::text])))", "name": "scenario_fact_copy_fact_role_check", "table": "scenario_fact_copy", "type": "c", "validated": true},
{"definition": "CHECK ((length(TRIM(BOTH FROM semantic_key)) > 0))", "name": "scenario_fact_copy_semantic_key_check", "table": "scenario_fact_copy", "type": "c", "validated": true},
{"definition": "CHECK (((length(TRIM(BOTH FROM display_text)) > 0) AND (display_text !~ '[{}]'::text)))", "name": "scenario_fact_copy_display_text_check", "table": "scenario_fact_copy", "type": "c", "validated": true},
{"definition": "CHECK ((source_url ~ '^https://'::text))", "name": "scenario_fact_copy_source_url_check", "table": "scenario_fact_copy", "type": "c", "validated": true},
{"definition": "CHECK ((copy_kind = ANY (ARRAY['fact'::text, 'context'::text])))", "name": "scenario_fact_copy_copy_kind_check", "table": "scenario_fact_copy", "type": "c", "validated": true},
{"definition": "PRIMARY KEY (scenario_id, version_id, fact_role)", "name": "scenario_fact_copy_pkey", "table": "scenario_fact_copy", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (scenario_id) REFERENCES scenarios(scenario_id)", "name": "scenario_fact_copy_scenario_id_fkey", "table": "scenario_fact_copy", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (version_id) REFERENCES content_versions(version_id)", "name": "scenario_fact_copy_version_id_fkey", "table": "scenario_fact_copy", "type": "f", "validated": true},
{"definition": "CHECK (((upfront_cost >= (0)::numeric) AND (upfront_cost = round(upfront_cost, 2))))", "name": "choices_upfront_cost_check", "table": "choices", "type": "c", "validated": true},
{"definition": "CHECK ((engine = ANY (ARRAY['ordinary'::text, 'employment'::text, 'bill'::text])))", "name": "scenario_library_metadata_engine_check", "table": "scenario_library_metadata", "type": "c", "validated": true},
{"definition": "PRIMARY KEY (scenario_id)", "name": "scenario_library_metadata_pkey", "table": "scenario_library_metadata", "type": "p", "validated": true},
{"definition": "UNIQUE (version_id, library_key, scenario_id)", "name": "scenario_library_metadata_version_id_library_key_scenario_i_key", "table": "scenario_library_metadata", "type": "u", "validated": true},
{"definition": "FOREIGN KEY (scenario_id) REFERENCES scenarios(scenario_id)", "name": "scenario_library_metadata_scenario_id_fkey", "table": "scenario_library_metadata", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (version_id) REFERENCES content_versions(version_id)", "name": "scenario_library_metadata_version_id_fkey", "table": "scenario_library_metadata", "type": "f", "validated": true},
{"definition": "PRIMARY KEY (expense_id)", "name": "scenario_bill_links_pkey", "table": "scenario_bill_links", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (expense_id) REFERENCES persona_expenses(expense_id)", "name": "scenario_bill_links_expense_id_fkey", "table": "scenario_bill_links", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (scenario_id) REFERENCES scenarios(scenario_id)", "name": "scenario_bill_links_scenario_id_fkey", "table": "scenario_bill_links", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (version_id) REFERENCES content_versions(version_id)", "name": "scenario_bill_links_version_id_fkey", "table": "scenario_bill_links", "type": "f", "validated": true},
{"definition": "PRIMARY KEY (user_id)", "name": "join_attempts_pkey", "table": "group_private.join_attempts", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE", "name": "join_attempts_user_id_fkey", "table": "group_private.join_attempts", "type": "f", "validated": true},
{"definition": "CHECK ((decision_duration_seconds = ANY (ARRAY[30, 60, 90, 120])))", "name": "group_sessions_decision_duration_allowed", "table": "group_sessions", "type": "c", "validated": true},
{"definition": "CHECK ((status = ANY (ARRAY['open'::text, 'closed'::text])))", "name": "group_sessions_status_allowed", "table": "group_sessions", "type": "c", "validated": true},
{"definition": "UNIQUE (participant_id)", "name": "group_participants_participant_id_unique", "table": "group_participants", "type": "u", "validated": true},
{"definition": "UNIQUE (session_id, participant_id)", "name": "group_participants_session_participant_unique", "table": "group_participants", "type": "u", "validated": true},
{"definition": "CHECK ((((session_id IS NULL) AND (participant_id IS NULL)) OR ((session_id IS NOT NULL) AND (participant_id IS NOT NULL))))", "name": "playthroughs_group_participant_pair", "table": "playthroughs", "type": "c", "validated": true},
{"definition": "FOREIGN KEY (session_id, participant_id) REFERENCES group_participants(session_id, participant_id) ON UPDATE RESTRICT ON DELETE RESTRICT", "name": "playthroughs_group_participant_fkey", "table": "playthroughs", "type": "f", "validated": true},
{"definition": "CHECK ((round_state = ANY (ARRAY['lobby'::text, 'voting'::text, 'results'::text, 'completed'::text])))", "name": "group_sessions_round_state_allowed", "table": "group_sessions", "type": "c", "validated": true},
{"definition": "CHECK ((current_question_number >= 0))", "name": "group_sessions_question_number_nonnegative", "table": "group_sessions", "type": "c", "validated": true},
{"definition": "CHECK ((\"position\" > 0))", "name": "group_session_questions_position_check", "table": "group_session_questions", "type": "c", "validated": true},
{"definition": "PRIMARY KEY (session_id, \"position\")", "name": "group_session_questions_pkey", "table": "group_session_questions", "type": "p", "validated": true},
{"definition": "UNIQUE (session_id, scenario_id)", "name": "group_session_questions_session_id_scenario_id_key", "table": "group_session_questions", "type": "u", "validated": true},
{"definition": "FOREIGN KEY (session_id) REFERENCES group_sessions(session_id) ON DELETE CASCADE", "name": "group_session_questions_session_id_fkey", "table": "group_session_questions", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (scenario_id) REFERENCES scenarios(scenario_id) ON DELETE RESTRICT", "name": "group_session_questions_scenario_id_fkey", "table": "group_session_questions", "type": "f", "validated": true},
{"definition": "PRIMARY KEY (session_id, scenario_id, participant_id)", "name": "group_votes_pkey", "table": "group_votes", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (choice_id) REFERENCES choices(choice_id) ON DELETE RESTRICT", "name": "group_votes_choice_id_fkey", "table": "group_votes", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (session_id, scenario_id) REFERENCES group_session_questions(session_id, scenario_id) ON DELETE CASCADE", "name": "group_votes_session_id_scenario_id_fkey", "table": "group_votes", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (session_id, participant_id) REFERENCES group_participants(session_id, participant_id) ON DELETE CASCADE", "name": "group_votes_session_id_participant_id_fkey", "table": "group_votes", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (persona_id) REFERENCES personas(persona_id) ON DELETE RESTRICT", "name": "group_participants_persona_id_fkey", "table": "group_participants", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (selected_job_id) REFERENCES jobs(job_id) ON DELETE RESTRICT", "name": "group_sessions_selected_job_id_fkey", "table": "group_sessions", "type": "f", "validated": true},
{"definition": "PRIMARY KEY (session_id, participant_id)", "name": "group_job_votes_pkey", "table": "group_job_votes", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (session_id) REFERENCES group_sessions(session_id) ON DELETE CASCADE", "name": "group_job_votes_session_id_fkey", "table": "group_job_votes", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (job_id) REFERENCES jobs(job_id) ON DELETE RESTRICT", "name": "group_job_votes_job_id_fkey", "table": "group_job_votes", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (session_id, participant_id) REFERENCES group_participants(session_id, participant_id) ON DELETE CASCADE", "name": "group_job_votes_session_id_participant_id_fkey", "table": "group_job_votes", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (selected_persona_id) REFERENCES personas(persona_id) ON DELETE RESTRICT", "name": "group_sessions_selected_persona_id_fkey", "table": "group_sessions", "type": "f", "validated": true},
{"definition": "CHECK ((round_type = ANY (ARRAY['preparation'::text, 'job'::text, 'clothing'::text, 'scenario'::text])))", "name": "group_sessions_round_type_allowed", "table": "group_sessions", "type": "c", "validated": true},
{"definition": "CHECK ((employment_stage = ANY (ARRAY['household'::text, 'preparation'::text, 'job'::text, 'clothing'::text, 'interview-result'::text, 'complete'::text])))", "name": "group_sessions_employment_stage_allowed", "table": "group_sessions", "type": "c", "validated": true},
{"definition": "CHECK ((employment_attempt = ANY (ARRAY[1, 2])))", "name": "group_sessions_employment_attempt_allowed", "table": "group_sessions", "type": "c", "validated": true},
{"definition": "FOREIGN KEY (statistic_key) REFERENCES explorer_statistics(statistic_key) ON UPDATE CASCADE", "name": "explorer_statistic_observations_statistic_key_fkey", "table": "explorer_statistic_observations", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (published_by) REFERENCES auth.users(id)", "name": "explorer_statistic_observations_published_by_fkey", "table": "explorer_statistic_observations", "type": "f", "validated": true},
{"definition": "CHECK (((clothing_choice IS NULL) OR (clothing_choice = ANY (ARRAY['purchase'::text, 'current'::text, 'cac'::text, 'owned'::text]))))", "name": "group_sessions_clothing_choice_allowed", "table": "group_sessions", "type": "c", "validated": true},
{"definition": "CHECK ((stage = ANY (ARRAY['preparation'::text, 'clothing'::text])))", "name": "group_employment_votes_stage_check", "table": "group_employment_votes", "type": "c", "validated": true},
{"definition": "PRIMARY KEY (session_id, participant_id, stage)", "name": "group_employment_votes_pkey", "table": "group_employment_votes", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (session_id) REFERENCES group_sessions(session_id) ON DELETE CASCADE", "name": "group_employment_votes_session_id_fkey", "table": "group_employment_votes", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (session_id, participant_id) REFERENCES group_participants(session_id, participant_id) ON DELETE CASCADE", "name": "group_employment_votes_session_id_participant_id_fkey", "table": "group_employment_votes", "type": "f", "validated": true},
{"definition": "CHECK (((clothing_cost > (0)::numeric) AND (clothing_cost < (1000000)::numeric) AND (clothing_cost = round(clothing_cost, 2))))", "name": "scenario_edition_prices_clothing_cost_check", "table": "scenario_edition_prices", "type": "c", "validated": true},
{"definition": "PRIMARY KEY (version_id)", "name": "scenario_edition_prices_pkey", "table": "scenario_edition_prices", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (version_id) REFERENCES content_versions(version_id)", "name": "scenario_edition_prices_version_id_fkey", "table": "scenario_edition_prices", "type": "f", "validated": true},
{"definition": "CHECK ((period ~ '^[0-9]{4}-[0-9]{2}$'::text))", "name": "game_data_refresh_runs_period_check", "table": "game_data_refresh_runs", "type": "c", "validated": true},
{"definition": "CHECK ((status = ANY (ARRAY['running'::text, 'ready'::text, 'blocked'::text, 'published'::text])))", "name": "game_data_refresh_runs_status_check", "table": "game_data_refresh_runs", "type": "c", "validated": true},
{"definition": "PRIMARY KEY (period)", "name": "game_data_refresh_runs_pkey", "table": "game_data_refresh_runs", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (published_version) REFERENCES content_versions(version_id)", "name": "game_data_refresh_runs_published_version_fkey", "table": "game_data_refresh_runs", "type": "f", "validated": true},
{"definition": "CHECK ((period ~ '^[0-9]{4}-[0-9]{2}$'::text))", "name": "rentcast_monthly_zip_cache_period_check", "table": "rentcast_monthly_zip_cache", "type": "c", "validated": true},
{"definition": "CHECK ((zip_code = ANY (ARRAY['30327'::text, '30328'::text, '30338'::text, '30342'::text, '30346'::text, '30350'::text])))", "name": "rentcast_monthly_zip_cache_zip_code_check", "table": "rentcast_monthly_zip_cache", "type": "c", "validated": true},
{"definition": "PRIMARY KEY (period, zip_code)", "name": "rentcast_monthly_zip_cache_pkey", "table": "rentcast_monthly_zip_cache", "type": "p", "validated": true},
{"definition": "CHECK ((source_id ~ '^[a-z][a-z0-9_]{1,62}$'::text))", "name": "explorer_sources_source_id_check", "table": "explorer_sources", "type": "c", "validated": true},
{"definition": "CHECK ((btrim(name) <> ''::text))", "name": "explorer_sources_name_check", "table": "explorer_sources", "type": "c", "validated": true},
{"definition": "CHECK ((btrim(title) <> ''::text))", "name": "explorer_sources_title_check", "table": "explorer_sources", "type": "c", "validated": true},
{"definition": "CHECK ((url ~ '^https://[^[:space:]]+$'::text))", "name": "explorer_sources_url_check", "table": "explorer_sources", "type": "c", "validated": true},
{"definition": "CHECK ((access_method = ANY (ARRAY['api'::text, 'file_import'::text, 'manual'::text, 'client_provided'::text])))", "name": "explorer_sources_access_method_check", "table": "explorer_sources", "type": "c", "validated": true},
{"definition": "PRIMARY KEY (source_id)", "name": "explorer_sources_pkey", "table": "explorer_sources", "type": "p", "validated": true},
{"definition": "CHECK ((category_key ~ '^[a-z][a-z0-9_]{1,30}$'::text))", "name": "explorer_categories_category_key_check", "table": "explorer_categories", "type": "c", "validated": true},
{"definition": "CHECK ((btrim(name) <> ''::text))", "name": "explorer_categories_name_check", "table": "explorer_categories", "type": "c", "validated": true},
{"definition": "CHECK ((btrim(short_label) <> ''::text))", "name": "explorer_categories_short_label_check", "table": "explorer_categories", "type": "c", "validated": true},
{"definition": "CHECK ((btrim(description) <> ''::text))", "name": "explorer_categories_description_check", "table": "explorer_categories", "type": "c", "validated": true},
{"definition": "CHECK ((icon_key ~ '^[a-z][a-z0-9_-]{1,30}$'::text))", "name": "explorer_categories_icon_key_check", "table": "explorer_categories", "type": "c", "validated": true},
{"definition": "CHECK ((display_order > 0))", "name": "explorer_categories_display_order_check", "table": "explorer_categories", "type": "c", "validated": true},
{"definition": "CHECK ((visualization_type = ANY (ARRAY['housing_windows'::text, 'grocery_cart'::text, 'job_board'::text, 'garment_rail'::text, 'school_bus'::text, 'budget_workbench'::text])))", "name": "explorer_categories_visualization_type_check", "table": "explorer_categories", "type": "c", "validated": true},
{"definition": "PRIMARY KEY (category_key)", "name": "explorer_categories_pkey", "table": "explorer_categories", "type": "p", "validated": true},
{"definition": "UNIQUE (display_order) DEFERRABLE INITIALLY DEFERRED", "name": "explorer_categories_display_order_key", "table": "explorer_categories", "type": "u", "validated": true},
{"definition": "CHECK ((statistic_key ~ '^[a-z][a-z0-9_]{2,62}$'::text))", "name": "explorer_statistics_statistic_key_check", "table": "explorer_statistics", "type": "c", "validated": true},
{"definition": "CHECK ((btrim(title) <> ''::text))", "name": "explorer_statistics_title_check", "table": "explorer_statistics", "type": "c", "validated": true},
{"definition": "CHECK ((btrim(description) <> ''::text))", "name": "explorer_statistics_description_check", "table": "explorer_statistics", "type": "c", "validated": true},
{"definition": "CHECK ((unit = ANY (ARRAY['percent'::text, 'percent_change'::text, 'usd'::text, 'cents_per_kwh'::text, 'index'::text, 'count'::text])))", "name": "explorer_statistics_unit_check", "table": "explorer_statistics", "type": "c", "validated": true},
{"definition": "CHECK ((btrim(geography) <> ''::text))", "name": "explorer_statistics_geography_check", "table": "explorer_statistics", "type": "c", "validated": true},
{"definition": "CHECK ((visualization_type = ANY (ARRAY['meter'::text, 'pictogram'::text, 'trend'::text, 'comparison'::text, 'figure'::text])))", "name": "explorer_statistics_visualization_type_check", "table": "explorer_statistics", "type": "c", "validated": true},
{"definition": "CHECK ((jsonb_typeof(visualization_config) = 'object'::text))", "name": "explorer_statistics_visualization_config_check", "table": "explorer_statistics", "type": "c", "validated": true},
{"definition": "CHECK ((jsonb_typeof(source_reference) = 'object'::text))", "name": "explorer_statistics_source_reference_check", "table": "explorer_statistics", "type": "c", "validated": true},
{"definition": "CHECK ((display_order > 0))", "name": "explorer_statistics_display_order_check", "table": "explorer_statistics", "type": "c", "validated": true},
{"definition": "CHECK (((NOT is_derived) OR (NULLIF(btrim(derivation_note), ''::text) IS NOT NULL)))", "name": "explorer_statistics_derived_note", "table": "explorer_statistics", "type": "c", "validated": true},
{"definition": "CHECK (((status = ANY (ARRAY['published'::text, 'superseded'::text])) = (published_at IS NOT NULL)))", "name": "explorer_observations_publication", "table": "explorer_statistic_observations", "type": "c", "validated": true},
{"definition": "CHECK (((visualization_type <> ALL (ARRAY['meter'::text, 'pictogram'::text])) OR (unit = 'percent'::text)))", "name": "explorer_statistics_share_unit", "table": "explorer_statistics", "type": "c", "validated": true},
{"definition": "CHECK (((visualization_type <> 'pictogram'::text) OR ((visualization_config ? 'icon'::text) AND\nCASE\n    WHEN ((visualization_config ->> 'total'::text) ~ '^[0-9]{1,3}$'::text) THEN ((((visualization_config ->> 'total'::text))::integer >= 1) AND (((visualization_config ->> 'total'::text))::integer <= 100))\n    ELSE false\nEND)))", "name": "explorer_statistics_pictogram_config", "table": "explorer_statistics", "type": "c", "validated": true},
{"definition": "PRIMARY KEY (statistic_key)", "name": "explorer_statistics_pkey", "table": "explorer_statistics", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (category_key) REFERENCES explorer_categories(category_key) ON UPDATE CASCADE", "name": "explorer_statistics_category_key_fkey", "table": "explorer_statistics", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (source_id) REFERENCES explorer_sources(source_id) ON UPDATE CASCADE", "name": "explorer_statistics_source_id_fkey", "table": "explorer_statistics", "type": "f", "validated": true},
{"definition": "CHECK ((btrim(period_label) <> ''::text))", "name": "explorer_statistic_observations_period_label_check", "table": "explorer_statistic_observations", "type": "c", "validated": true},
{"definition": "CHECK ((retrieval_method = ANY (ARRAY['api'::text, 'file_import'::text, 'manual'::text])))", "name": "explorer_statistic_observations_retrieval_method_check", "table": "explorer_statistic_observations", "type": "c", "validated": true},
{"definition": "CHECK ((status = ANY (ARRAY['staged'::text, 'published'::text, 'superseded'::text, 'rejected'::text])))", "name": "explorer_statistic_observations_status_check", "table": "explorer_statistic_observations", "type": "c", "validated": true},
{"definition": "CHECK (((value_high IS NULL) OR (value_high >= value)))", "name": "explorer_observations_range", "table": "explorer_statistic_observations", "type": "c", "validated": true},
{"definition": "CHECK (((period_start IS NULL) OR (period_end IS NULL) OR (period_end >= period_start)))", "name": "explorer_observations_period", "table": "explorer_statistic_observations", "type": "c", "validated": true},
{"definition": "PRIMARY KEY (observation_id)", "name": "explorer_statistic_observations_pkey", "table": "explorer_statistic_observations", "type": "p", "validated": true},
{"definition": "UNIQUE (statistic_key, period_label, revision_key)", "name": "explorer_observations_identity", "table": "explorer_statistic_observations", "type": "u", "validated": true},
{"definition": "CHECK (((NOT paid_with_cac) OR (paid_at IS NOT NULL)))", "name": "cac_bill_payment_requires_settlement", "table": "playthrough_expenses", "type": "c", "validated": true},
{"definition": "CHECK ((last_payday = ANY (ARRAY[7, 14, 21, 28])))", "name": "group_sessions_last_payday_valid", "table": "group_sessions", "type": "c", "validated": true},
{"definition": "CHECK (((due_day >= 1) AND (due_day <= 30)))", "name": "bill_occurrences_due_day_check", "table": "group_private.bill_occurrences", "type": "c", "validated": true},
{"definition": "CHECK (((paid_day >= due_day) AND (paid_day <= 30)))", "name": "bill_occurrences_check", "table": "group_private.bill_occurrences", "type": "c", "validated": true},
{"definition": "PRIMARY KEY (bill_id)", "name": "bill_occurrences_pkey", "table": "group_private.bill_occurrences", "type": "p", "validated": true},
{"definition": "UNIQUE (session_id, expense_id, due_day)", "name": "bill_occurrences_session_id_expense_id_due_day_key", "table": "group_private.bill_occurrences", "type": "u", "validated": true},
{"definition": "UNIQUE (session_id, bill_id)", "name": "bill_occurrences_session_id_bill_id_key", "table": "group_private.bill_occurrences", "type": "u", "validated": true},
{"definition": "FOREIGN KEY (session_id) REFERENCES group_sessions(session_id) ON DELETE CASCADE", "name": "bill_occurrences_session_id_fkey", "table": "group_private.bill_occurrences", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (expense_id) REFERENCES persona_expenses(expense_id)", "name": "bill_occurrences_expense_id_fkey", "table": "group_private.bill_occurrences", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (session_id, active_bill_id) REFERENCES group_private.bill_occurrences(session_id, bill_id)", "name": "group_sessions_session_id_active_bill_id_fkey", "table": "group_sessions", "type": "f", "validated": true},
{"definition": "CHECK ((choice = ANY (ARRAY['pay'::text, 'ignore'::text])))", "name": "bill_votes_choice_check", "table": "group_private.bill_votes", "type": "c", "validated": true},
{"definition": "PRIMARY KEY (session_id, bill_id, participant_id)", "name": "bill_votes_pkey", "table": "group_private.bill_votes", "type": "p", "validated": true},
{"definition": "FOREIGN KEY (session_id, bill_id) REFERENCES group_private.bill_occurrences(session_id, bill_id) ON DELETE CASCADE", "name": "bill_votes_session_id_bill_id_fkey", "table": "group_private.bill_votes", "type": "f", "validated": true},
{"definition": "FOREIGN KEY (session_id, participant_id) REFERENCES group_participants(session_id, participant_id) ON DELETE CASCADE", "name": "bill_votes_session_id_participant_id_fkey", "table": "group_private.bill_votes", "type": "f", "validated": true}
],
"indexes": [
{"definition": "CREATE UNIQUE INDEX cac_services_pkey ON public.cac_services USING btree (service_key)", "name": "cac_services_pkey", "schema": "public", "table": "cac_services"},
{"definition": "CREATE UNIQUE INDEX join_attempts_pkey ON group_private.join_attempts USING btree (user_id)", "name": "join_attempts_pkey", "schema": "group_private", "table": "join_attempts"},
{"definition": "CREATE UNIQUE INDEX cac_service_facts_pkey ON public.cac_service_facts USING btree (fact_id)", "name": "cac_service_facts_pkey", "schema": "public", "table": "cac_service_facts"},
{"definition": "CREATE UNIQUE INDEX cac_service_facts_identity ON public.cac_service_facts USING btree (service_key, fact_key, reporting_year)", "name": "cac_service_facts_identity", "schema": "public", "table": "cac_service_facts"},
{"definition": "CREATE UNIQUE INDEX scenario_statistics_pkey ON public.scenario_statistics USING btree (scenario_id)", "name": "scenario_statistics_pkey", "schema": "public", "table": "scenario_statistics"},
{"definition": "CREATE UNIQUE INDEX player_responses_pkey ON public.player_responses USING btree (response_id)", "name": "player_responses_pkey", "schema": "public", "table": "player_responses"},
{"definition": "CREATE UNIQUE INDEX group_employment_votes_pkey ON public.group_employment_votes USING btree (session_id, participant_id, stage)", "name": "group_employment_votes_pkey", "schema": "public", "table": "group_employment_votes"},
{"definition": "CREATE INDEX group_employment_votes_tally_idx ON public.group_employment_votes USING btree (session_id, stage, option_id)", "name": "group_employment_votes_tally_idx", "schema": "public", "table": "group_employment_votes"},
{"definition": "CREATE UNIQUE INDEX game_data_refresh_runs_pkey ON public.game_data_refresh_runs USING btree (period)", "name": "game_data_refresh_runs_pkey", "schema": "public", "table": "game_data_refresh_runs"},
{"definition": "CREATE UNIQUE INDEX categories_pkey ON public.categories USING btree (category_id)", "name": "categories_pkey", "schema": "public", "table": "categories"},
{"definition": "CREATE UNIQUE INDEX scenario_fact_copy_pkey ON public.scenario_fact_copy USING btree (scenario_id, version_id, fact_role)", "name": "scenario_fact_copy_pkey", "schema": "public", "table": "scenario_fact_copy"},
{"definition": "CREATE UNIQUE INDEX personas_pkey ON public.personas USING btree (persona_id)", "name": "personas_pkey", "schema": "public", "table": "personas"},
{"definition": "CREATE UNIQUE INDEX integration_test_pkey ON public.integration_test USING btree (id)", "name": "integration_test_pkey", "schema": "public", "table": "integration_test"},
{"definition": "CREATE UNIQUE INDEX scenarios_pkey ON public.scenarios USING btree (scenario_id)", "name": "scenarios_pkey", "schema": "public", "table": "scenarios"},
{"definition": "CREATE UNIQUE INDEX playthroughs_pkey ON public.playthroughs USING btree (playthrough_id)", "name": "playthroughs_pkey", "schema": "public", "table": "playthroughs"},
{"definition": "CREATE INDEX playthrough_owner_user_idx ON public.playthroughs USING btree (owner_user_id)", "name": "playthrough_owner_user_idx", "schema": "public", "table": "playthroughs"},
{"definition": "CREATE UNIQUE INDEX playthroughs_bill_edition_key ON public.playthroughs USING btree (playthrough_id, version_id)", "name": "playthroughs_bill_edition_key", "schema": "public", "table": "playthroughs"},
{"definition": "CREATE INDEX playthroughs_group_participant_idx ON public.playthroughs USING btree (session_id, participant_id) WHERE (session_id IS NOT NULL)", "name": "playthroughs_group_participant_idx", "schema": "public", "table": "playthroughs"},
{"definition": "CREATE UNIQUE INDEX scenario_library_metadata_pkey ON public.scenario_library_metadata USING btree (scenario_id)", "name": "scenario_library_metadata_pkey", "schema": "public", "table": "scenario_library_metadata"},
{"definition": "CREATE UNIQUE INDEX scenario_library_metadata_version_id_library_key_scenario_i_key ON public.scenario_library_metadata USING btree (version_id, library_key, scenario_id)", "name": "scenario_library_metadata_version_id_library_key_scenario_i_key", "schema": "public", "table": "scenario_library_metadata"},
{"definition": "CREATE UNIQUE INDEX persona_expenses_pkey ON public.persona_expenses USING btree (expense_id)", "name": "persona_expenses_pkey", "schema": "public", "table": "persona_expenses"},
{"definition": "CREATE UNIQUE INDEX persona_expenses_bill_edition_key ON public.persona_expenses USING btree (expense_id, version_id)", "name": "persona_expenses_bill_edition_key", "schema": "public", "table": "persona_expenses"},
{"definition": "CREATE INDEX persona_expenses_bill_persona_edition_idx ON public.persona_expenses USING btree (persona_id, version_id)", "name": "persona_expenses_bill_persona_edition_idx", "schema": "public", "table": "persona_expenses"},
{"definition": "CREATE UNIQUE INDEX playthrough_expenses_pkey ON public.playthrough_expenses USING btree (playthrough_expense_id)", "name": "playthrough_expenses_pkey", "schema": "public", "table": "playthrough_expenses"},
{"definition": "CREATE UNIQUE INDEX playthrough_expenses_bill_occurrence_key ON public.playthrough_expenses USING btree (playthrough_id, expense_id, due_day)", "name": "playthrough_expenses_bill_occurrence_key", "schema": "public", "table": "playthrough_expenses"},
{"definition": "CREATE INDEX playthrough_expenses_bill_unpaid_idx ON public.playthrough_expenses USING btree (playthrough_id, due_day) WHERE (paid_at IS NULL)", "name": "playthrough_expenses_bill_unpaid_idx", "schema": "public", "table": "playthrough_expenses"},
{"definition": "CREATE UNIQUE INDEX group_sessions_pkey ON public.group_sessions USING btree (session_id)", "name": "group_sessions_pkey", "schema": "public", "table": "group_sessions"},
{"definition": "CREATE UNIQUE INDEX group_join_code_unique ON public.group_sessions USING btree (join_code)", "name": "group_join_code_unique", "schema": "public", "table": "group_sessions"},
{"definition": "CREATE UNIQUE INDEX group_one_open_host ON public.group_sessions USING btree (host_user_id) WHERE (status = 'open'::text)", "name": "group_one_open_host", "schema": "public", "table": "group_sessions"},
{"definition": "CREATE UNIQUE INDEX choices_pkey ON public.choices USING btree (choice_id)", "name": "choices_pkey", "schema": "public", "table": "choices"},
{"definition": "CREATE UNIQUE INDEX statistics_pkey ON public.statistics USING btree (statistic_id)", "name": "statistics_pkey", "schema": "public", "table": "statistics"},
{"definition": "CREATE UNIQUE INDEX cac_support_effects_pkey ON public.cac_support_effects USING btree (support_effect_id)", "name": "cac_support_effects_pkey", "schema": "public", "table": "cac_support_effects"},
{"definition": "CREATE UNIQUE INDEX group_job_votes_pkey ON public.group_job_votes USING btree (session_id, participant_id)", "name": "group_job_votes_pkey", "schema": "public", "table": "group_job_votes"},
{"definition": "CREATE INDEX group_job_votes_tally_idx ON public.group_job_votes USING btree (session_id, job_id)", "name": "group_job_votes_tally_idx", "schema": "public", "table": "group_job_votes"},
{"definition": "CREATE UNIQUE INDEX content_versions_pkey ON public.content_versions USING btree (version_id)", "name": "content_versions_pkey", "schema": "public", "table": "content_versions"},
{"definition": "CREATE UNIQUE INDEX scenario_bill_links_pkey ON public.scenario_bill_links USING btree (expense_id)", "name": "scenario_bill_links_pkey", "schema": "public", "table": "scenario_bill_links"},
{"definition": "CREATE UNIQUE INDEX group_session_questions_pkey ON public.group_session_questions USING btree (session_id, \"position\")", "name": "group_session_questions_pkey", "schema": "public", "table": "group_session_questions"},
{"definition": "CREATE UNIQUE INDEX group_session_questions_session_id_scenario_id_key ON public.group_session_questions USING btree (session_id, scenario_id)", "name": "group_session_questions_session_id_scenario_id_key", "schema": "public", "table": "group_session_questions"},
{"definition": "CREATE UNIQUE INDEX group_votes_pkey ON public.group_votes USING btree (session_id, scenario_id, participant_id)", "name": "group_votes_pkey", "schema": "public", "table": "group_votes"},
{"definition": "CREATE INDEX group_votes_round_choice_idx ON public.group_votes USING btree (session_id, scenario_id, choice_id)", "name": "group_votes_round_choice_idx", "schema": "public", "table": "group_votes"},
{"definition": "CREATE UNIQUE INDEX scenario_edition_prices_pkey ON public.scenario_edition_prices USING btree (version_id)", "name": "scenario_edition_prices_pkey", "schema": "public", "table": "scenario_edition_prices"},
{"definition": "CREATE UNIQUE INDEX schema_migrations_pkey ON supabase_migrations.schema_migrations USING btree (version)", "name": "schema_migrations_pkey", "schema": "supabase_migrations", "table": "schema_migrations"},
{"definition": "CREATE UNIQUE INDEX schema_migrations_idempotency_key_key ON supabase_migrations.schema_migrations USING btree (idempotency_key)", "name": "schema_migrations_idempotency_key_key", "schema": "supabase_migrations", "table": "schema_migrations"},
{"definition": "CREATE UNIQUE INDEX group_participants_pkey ON public.group_participants USING btree (session_id, user_id)", "name": "group_participants_pkey", "schema": "public", "table": "group_participants"},
{"definition": "CREATE UNIQUE INDEX group_participants_participant_id_unique ON public.group_participants USING btree (participant_id)", "name": "group_participants_participant_id_unique", "schema": "public", "table": "group_participants"},
{"definition": "CREATE UNIQUE INDEX group_participants_session_participant_unique ON public.group_participants USING btree (session_id, participant_id)", "name": "group_participants_session_participant_unique", "schema": "public", "table": "group_participants"},
{"definition": "CREATE INDEX group_participants_persona_idx ON public.group_participants USING btree (persona_id) WHERE (persona_id IS NOT NULL)", "name": "group_participants_persona_idx", "schema": "public", "table": "group_participants"},
{"definition": "CREATE UNIQUE INDEX jobs_pkey ON public.jobs USING btree (job_id)", "name": "jobs_pkey", "schema": "public", "table": "jobs"},
{"definition": "CREATE UNIQUE INDEX jobs_version_id_soc_code_key ON public.jobs USING btree (version_id, soc_code)", "name": "jobs_version_id_soc_code_key", "schema": "public", "table": "jobs"},
{"definition": "CREATE INDEX jobs_version_active_idx ON public.jobs USING btree (version_id) WHERE (is_active = true)", "name": "jobs_version_active_idx", "schema": "public", "table": "jobs"},
{"definition": "CREATE UNIQUE INDEX cac_staff_pkey ON public.cac_staff USING btree (user_id)", "name": "cac_staff_pkey", "schema": "public", "table": "cac_staff"},
{"definition": "CREATE UNIQUE INDEX rentcast_monthly_zip_cache_pkey ON public.rentcast_monthly_zip_cache USING btree (period, zip_code)", "name": "rentcast_monthly_zip_cache_pkey", "schema": "public", "table": "rentcast_monthly_zip_cache"},
{"definition": "CREATE UNIQUE INDEX explorer_sources_pkey ON public.explorer_sources USING btree (source_id)", "name": "explorer_sources_pkey", "schema": "public", "table": "explorer_sources"},
{"definition": "CREATE UNIQUE INDEX explorer_categories_pkey ON public.explorer_categories USING btree (category_key)", "name": "explorer_categories_pkey", "schema": "public", "table": "explorer_categories"},
{"definition": "CREATE UNIQUE INDEX explorer_categories_display_order_key ON public.explorer_categories USING btree (display_order)", "name": "explorer_categories_display_order_key", "schema": "public", "table": "explorer_categories"},
{"definition": "CREATE INDEX explorer_statistics_category_idx ON public.explorer_statistics USING btree (category_key, display_order)", "name": "explorer_statistics_category_idx", "schema": "public", "table": "explorer_statistics"},
{"definition": "CREATE UNIQUE INDEX explorer_statistics_pkey ON public.explorer_statistics USING btree (statistic_key)", "name": "explorer_statistics_pkey", "schema": "public", "table": "explorer_statistics"},
{"definition": "CREATE UNIQUE INDEX explorer_statistic_observations_pkey ON public.explorer_statistic_observations USING btree (observation_id)", "name": "explorer_statistic_observations_pkey", "schema": "public", "table": "explorer_statistic_observations"},
{"definition": "CREATE UNIQUE INDEX explorer_observations_identity ON public.explorer_statistic_observations USING btree (statistic_key, period_label, revision_key)", "name": "explorer_observations_identity", "schema": "public", "table": "explorer_statistic_observations"},
{"definition": "CREATE UNIQUE INDEX explorer_observations_one_published ON public.explorer_statistic_observations USING btree (statistic_key) WHERE (status = 'published'::text)", "name": "explorer_observations_one_published", "schema": "public", "table": "explorer_statistic_observations"},
{"definition": "CREATE INDEX explorer_observations_lookup_idx ON public.explorer_statistic_observations USING btree (statistic_key, status)", "name": "explorer_observations_lookup_idx", "schema": "public", "table": "explorer_statistic_observations"},
{"definition": "CREATE UNIQUE INDEX bill_occurrences_pkey ON group_private.bill_occurrences USING btree (bill_id)", "name": "bill_occurrences_pkey", "schema": "group_private", "table": "bill_occurrences"},
{"definition": "CREATE UNIQUE INDEX bill_occurrences_session_id_expense_id_due_day_key ON group_private.bill_occurrences USING btree (session_id, expense_id, due_day)", "name": "bill_occurrences_session_id_expense_id_due_day_key", "schema": "group_private", "table": "bill_occurrences"},
{"definition": "CREATE UNIQUE INDEX bill_occurrences_session_id_bill_id_key ON group_private.bill_occurrences USING btree (session_id, bill_id)", "name": "bill_occurrences_session_id_bill_id_key", "schema": "group_private", "table": "bill_occurrences"},
{"definition": "CREATE UNIQUE INDEX bill_votes_pkey ON group_private.bill_votes USING btree (session_id, bill_id, participant_id)", "name": "bill_votes_pkey", "schema": "group_private", "table": "bill_votes"}
],
"triggers": [
{"definition": "CREATE TRIGGER scenario_fact_copy_guard BEFORE INSERT OR DELETE OR UPDATE ON public.scenario_fact_copy FOR EACH ROW EXECUTE FUNCTION guard_scenario_fact_copy()", "enabled": "O", "function": "guard_scenario_fact_copy()", "name": "scenario_fact_copy_guard", "table": "scenario_fact_copy"},
{"definition": "CREATE TRIGGER personas_library_immutable BEFORE INSERT OR DELETE OR UPDATE ON public.personas FOR EACH ROW EXECUTE FUNCTION guard_published_library_content()", "enabled": "O", "function": "guard_published_library_content()", "name": "personas_library_immutable", "table": "personas"},
{"definition": "CREATE TRIGGER scenarios_guard_bill_collision BEFORE INSERT OR UPDATE ON public.scenarios FOR EACH ROW EXECUTE FUNCTION guard_scenario_bill_collision()", "enabled": "O", "function": "guard_scenario_bill_collision()", "name": "scenarios_guard_bill_collision", "table": "scenarios"},
{"definition": "CREATE TRIGGER scenarios_library_immutable BEFORE INSERT OR DELETE OR UPDATE ON public.scenarios FOR EACH ROW EXECUTE FUNCTION guard_published_library_content()", "enabled": "O", "function": "guard_published_library_content()", "name": "scenarios_library_immutable", "table": "scenarios"},
{"definition": "CREATE TRIGGER initialize_fresh_bill_schedule AFTER INSERT ON public.playthroughs FOR EACH ROW EXECUTE FUNCTION initialize_fresh_bill_schedule()", "enabled": "O", "function": "initialize_fresh_bill_schedule()", "name": "initialize_fresh_bill_schedule", "table": "playthroughs"},
{"definition": "CREATE TRIGGER mark_fresh_employment_run AFTER INSERT ON public.playthroughs FOR EACH ROW EXECUTE FUNCTION mark_fresh_employment_run()", "enabled": "O", "function": "mark_fresh_employment_run()", "name": "mark_fresh_employment_run", "table": "playthroughs"},
{"definition": "CREATE TRIGGER playthroughs_manage_scheduled_scenario_progression BEFORE UPDATE ON public.playthroughs FOR EACH ROW EXECUTE FUNCTION manage_scheduled_scenario_progression()", "enabled": "O", "function": "manage_scheduled_scenario_progression()", "name": "playthroughs_manage_scheduled_scenario_progression", "table": "playthroughs"},
{"definition": "CREATE TRIGGER z_bill_advancement BEFORE UPDATE ON public.playthroughs FOR EACH ROW EXECUTE FUNCTION guard_bill_advancement()", "enabled": "O", "function": "guard_bill_advancement()", "name": "z_bill_advancement", "table": "playthroughs"},
{"definition": "CREATE TRIGGER library_metadata_immutable BEFORE INSERT OR DELETE OR UPDATE ON public.scenario_library_metadata FOR EACH ROW EXECUTE FUNCTION guard_published_library_content()", "enabled": "O", "function": "guard_published_library_content()", "name": "library_metadata_immutable", "table": "scenario_library_metadata"},
{"definition": "CREATE TRIGGER persona_expenses_guard_bill_definition BEFORE INSERT OR DELETE OR UPDATE ON public.persona_expenses FOR EACH ROW EXECUTE FUNCTION guard_bill_definition()", "enabled": "O", "function": "guard_bill_definition()", "name": "persona_expenses_guard_bill_definition", "table": "persona_expenses"},
{"definition": "CREATE TRIGGER playthrough_expenses_guard_bill_snapshot BEFORE UPDATE ON public.playthrough_expenses FOR EACH ROW EXECUTE FUNCTION guard_bill_occurrence_snapshot()", "enabled": "O", "function": "guard_bill_occurrence_snapshot()", "name": "playthrough_expenses_guard_bill_snapshot", "table": "playthrough_expenses"},
{"definition": "CREATE TRIGGER group_sessions_credit_paycheck BEFORE UPDATE OF current_question_number ON public.group_sessions FOR EACH ROW EXECUTE FUNCTION group_private.credit_scheduled_paycheck()", "enabled": "O", "function": "group_private.credit_scheduled_paycheck()", "name": "group_sessions_credit_paycheck", "table": "group_sessions"},
{"definition": "CREATE TRIGGER group_sessions_open_due_bill BEFORE UPDATE OF current_question_number ON public.group_sessions FOR EACH ROW EXECUTE FUNCTION group_private.open_due_bill()", "enabled": "O", "function": "group_private.open_due_bill()", "name": "group_sessions_open_due_bill", "table": "group_sessions"},
{"definition": "CREATE TRIGGER group_sessions_require_ready BEFORE UPDATE OF round_state ON public.group_sessions FOR EACH ROW EXECUTE FUNCTION group_private.require_ready_to_start()", "enabled": "O", "function": "group_private.require_ready_to_start()", "name": "group_sessions_require_ready", "table": "group_sessions"},
{"definition": "CREATE TRIGGER choices_library_immutable BEFORE INSERT OR DELETE OR UPDATE ON public.choices FOR EACH ROW EXECUTE FUNCTION guard_published_library_content()", "enabled": "O", "function": "guard_published_library_content()", "name": "choices_library_immutable", "table": "choices"},
{"definition": "CREATE TRIGGER content_versions_guard_bill_publication BEFORE UPDATE ON public.content_versions FOR EACH ROW EXECUTE FUNCTION guard_bill_publication()", "enabled": "O", "function": "guard_bill_publication()", "name": "content_versions_guard_bill_publication", "table": "content_versions"},
{"definition": "CREATE TRIGGER library_bill_links_immutable BEFORE INSERT OR DELETE OR UPDATE ON public.scenario_bill_links FOR EACH ROW EXECUTE FUNCTION guard_published_library_content()", "enabled": "O", "function": "guard_published_library_content()", "name": "library_bill_links_immutable", "table": "scenario_bill_links"},
{"definition": "CREATE TRIGGER scenario_edition_price_guard BEFORE INSERT OR DELETE OR UPDATE ON public.scenario_edition_prices FOR EACH ROW EXECUTE FUNCTION guard_scenario_edition_prices()", "enabled": "O", "function": "guard_scenario_edition_prices()", "name": "scenario_edition_price_guard", "table": "scenario_edition_prices"},
{"definition": "CREATE TRIGGER group_participants_lobby_join BEFORE INSERT ON public.group_participants FOR EACH ROW EXECUTE FUNCTION group_private.enforce_lobby_join()", "enabled": "O", "function": "group_private.enforce_lobby_join()", "name": "group_participants_lobby_join", "table": "group_participants"},
{"definition": "CREATE TRIGGER jobs_reject_published_changes BEFORE INSERT OR DELETE OR UPDATE ON public.jobs FOR EACH ROW EXECUTE FUNCTION jobs_reject_published_changes()", "enabled": "O", "function": "jobs_reject_published_changes()", "name": "jobs_reject_published_changes", "table": "jobs"},
{"definition": "CREATE TRIGGER explorer_categories_touch BEFORE UPDATE ON public.explorer_categories FOR EACH ROW EXECUTE FUNCTION explorer_touch_updated_at()", "enabled": "O", "function": "explorer_touch_updated_at()", "name": "explorer_categories_touch", "table": "explorer_categories"},
{"definition": "CREATE TRIGGER explorer_statistics_touch BEFORE UPDATE ON public.explorer_statistics FOR EACH ROW EXECUTE FUNCTION explorer_touch_updated_at()", "enabled": "O", "function": "explorer_touch_updated_at()", "name": "explorer_statistics_touch", "table": "explorer_statistics"},
{"definition": "CREATE TRIGGER explorer_observations_guard BEFORE DELETE OR UPDATE ON public.explorer_statistic_observations FOR EACH ROW EXECUTE FUNCTION explorer_guard_observation()", "enabled": "O", "function": "explorer_guard_observation()", "name": "explorer_observations_guard", "table": "explorer_statistic_observations"},
{"definition": "CREATE TRIGGER explorer_observations_validate BEFORE INSERT ON public.explorer_statistic_observations FOR EACH ROW EXECUTE FUNCTION explorer_validate_observation()", "enabled": "O", "function": "explorer_validate_observation()", "name": "explorer_observations_validate", "table": "explorer_statistic_observations"}
],
"policies": [
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "staff_read_services", "qual": "is_cac_staff()", "roles": ["authenticated"], "schemaname": "public", "tablename": "cac_services", "with_check": null},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "staff_read_service_facts", "qual": "is_cac_staff()", "roles": ["authenticated"], "schemaname": "public", "tablename": "cac_service_facts", "with_check": null},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "public_read_published_scenario_statistics", "qual": "(version_id IN ( SELECT content_versions.version_id\n   FROM content_versions\n  WHERE ((content_versions.status = 'published'::text) AND (content_versions.published_at IS NOT NULL))))", "roles": ["anon", "authenticated"], "schemaname": "public", "tablename": "scenario_statistics", "with_check": null},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "player_read_own_responses", "qual": "(EXISTS ( SELECT 1\n   FROM playthroughs p\n  WHERE ((p.playthrough_id = player_responses.playthrough_id) AND (p.owner_user_id = ( SELECT auth.uid() AS uid)))))", "roles": ["authenticated"], "schemaname": "public", "tablename": "player_responses", "with_check": null},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "staff_read_categories", "qual": "( SELECT is_cac_staff() AS is_cac_staff)", "roles": ["authenticated"], "schemaname": "public", "tablename": "categories", "with_check": null},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "public_read_published_personas", "qual": "(version_id IN ( SELECT content_versions.version_id\n   FROM content_versions\n  WHERE ((content_versions.status = 'published'::text) AND (content_versions.published_at IS NOT NULL))))", "roles": ["anon", "authenticated"], "schemaname": "public", "tablename": "personas", "with_check": null},
{"cmd": "INSERT", "permissive": "PERMISSIVE", "policyname": "integration_test_insert_own", "qual": null, "roles": ["authenticated"], "schemaname": "public", "tablename": "integration_test", "with_check": "((owner_id = ( SELECT auth.uid() AS uid)) AND (( SELECT (auth.jwt() ->> 'is_anonymous'::text)) = 'true'::text))"},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "integration_test_select_own", "qual": "((owner_id = ( SELECT auth.uid() AS uid)) AND (( SELECT (auth.jwt() ->> 'is_anonymous'::text)) = 'true'::text))", "roles": ["authenticated"], "schemaname": "public", "tablename": "integration_test", "with_check": null},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "public_read_published_scenarios", "qual": "(version_id IN ( SELECT content_versions.version_id\n   FROM content_versions\n  WHERE ((content_versions.status = 'published'::text) AND (content_versions.published_at IS NOT NULL))))", "roles": ["anon", "authenticated"], "schemaname": "public", "tablename": "scenarios", "with_check": null},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "player_read_own_playthrough", "qual": "((owner_user_id = ( SELECT auth.uid() AS uid)) AND ((session_id IS NOT NULL) OR ( SELECT is_individual_player() AS is_individual_player)))", "roles": ["authenticated"], "schemaname": "public", "tablename": "playthroughs", "with_check": null},
{"cmd": "INSERT", "permissive": "PERMISSIVE", "policyname": "player_start_own_playthrough", "qual": null, "roles": ["authenticated"], "schemaname": "public", "tablename": "playthroughs", "with_check": "((owner_user_id = ( SELECT auth.uid() AS uid)) AND (session_id IS NULL) AND (status = 'active'::text) AND (current_day = 1) AND (current_scenario_id IS NULL) AND (current_job_id IS NULL) AND (employment_state IS NULL) AND (cac_support_enabledabled IS NULL) AND (started_at IS NOT NULL) AND (current_balance = ( SELECT COALESCE(p.general_starting_balance, (0)::numeric) AS \"coalesce\"\n   FROM personas p\n  WHERE ((p.persona_id = playthroughs.persona_id) AND (p.version_id = playthroughs.version_id)))) AND (EXISTS ( SELECT 1\n   FROM content_versions v\n  WHERE ((v.version_id = playthroughs.version_id) AND (v.status = 'published'::text) AND (v.published_at IS NOT NULL)))) AND ( SELECT is_individual_player() AS is_individual_player))"},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "library_metadata_published", "qual": "(EXISTS ( SELECT 1\n   FROM content_versions v\n  WHERE ((v.version_id = scenario_library_metadata.version_id) AND (v.status = 'published'::text))))", "roles": ["authenticated"], "schemaname": "public", "tablename": "scenario_library_metadata", "with_check": null},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "public_read_published_persona_expenses", "qual": "(version_id IN ( SELECT content_versions.version_id\n   FROM content_versions\n  WHERE ((content_versions.status = 'published'::text) AND (content_versions.published_at IS NOT NULL))))", "roles": ["anon", "authenticated"], "schemaname": "public", "tablename": "persona_expenses", "with_check": null},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "player_read_own_expenses", "qual": "(EXISTS ( SELECT 1\n   FROM playthroughs p\n  WHERE ((p.playthrough_id = playthrough_expenses.playthrough_id) AND (p.owner_user_id = ( SELECT auth.uid() AS uid)))))", "roles": ["authenticated"], "schemaname": "public", "tablename": "playthrough_expenses", "with_check": null},
{"cmd": "INSERT", "permissive": "PERMISSIVE", "policyname": "host_create_group", "qual": null, "roles": ["authenticated"], "schemaname": "public", "tablename": "group_sessions", "with_check": "((host_user_id = ( SELECT auth.uid() AS uid)) AND (( SELECT ((auth.jwt() ->> 'is_anonymous'::text))::boolean AS bool) IS TRUE) AND (status = 'open'::text) AND (current_scenario_id IS NULL) AND (round_deadline IS NULL) AND (facilitator_user_id IS NULL) AND (EXISTS ( SELECT 1\n   FROM content_versions v\n  WHERE ((v.version_id = group_sessions.version_id) AND (v.status = 'published'::text) AND (v.published_at IS NOT NULL)))))"},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "host_read_group", "qual": "((host_user_id = ( SELECT auth.uid() AS uid)) OR (EXISTS ( SELECT 1\n   FROM group_participants m\n  WHERE ((m.session_id = group_sessions.session_id) AND (m.user_id = ( SELECT auth.uid() AS uid))))))", "roles": ["authenticated"], "schemaname": "public", "tablename": "group_sessions", "with_check": null},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "public_read_published_choices", "qual": "(version_id IN ( SELECT content_versions.version_id\n   FROM content_versions\n  WHERE ((content_versions.status = 'published'::text) AND (content_versions.published_at IS NOT NULL))))", "roles": ["anon", "authenticated"], "schemaname": "public", "tablename": "choices", "with_check": null},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "public_read_published_statistics", "qual": "(version_id IN ( SELECT content_versions.version_id\n   FROM content_versions\n  WHERE ((content_versions.status = 'published'::text) AND (content_versions.published_at IS NOT NULL))))", "roles": ["anon", "authenticated"], "schemaname": "public", "tablename": "statistics", "with_check": null},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "public_read_published_support_effects", "qual": "(version_id IN ( SELECT content_versions.version_id\n   FROM content_versions\n  WHERE ((content_versions.status = 'published'::text) AND (content_versions.published_at IS NOT NULL))))", "roles": ["anon", "authenticated"], "schemaname": "public", "tablename": "cac_support_effects", "with_check": null},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "public_read_published_versions", "qual": "((status = 'published'::text) AND (published_at IS NOT NULL))", "roles": ["anon", "authenticated"], "schemaname": "public", "tablename": "content_versions", "with_check": null},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "member_read_own_membership", "qual": "(user_id = ( SELECT auth.uid() AS uid))", "roles": ["authenticated"], "schemaname": "public", "tablename": "group_participants", "with_check": null},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "read_approved_active_jobs", "qual": "(is_active AND is_approved AND (version_id IN ( SELECT content_versions.version_id\n   FROM content_versions\n  WHERE ((content_versions.status = 'published'::text) AND (content_versions.published_at IS NOT NULL)))))", "roles": ["anon", "authenticated"], "schemaname": "public", "tablename": "jobs", "with_check": null},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "staff_read_explorer_sources", "qual": "( SELECT is_cac_staff() AS is_cac_staff)", "roles": ["authenticated"], "schemaname": "public", "tablename": "explorer_sources", "with_check": null},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "staff_read_explorer_categories", "qual": "( SELECT is_cac_staff() AS is_cac_staff)", "roles": ["authenticated"], "schemaname": "public", "tablename": "explorer_categories", "with_check": null},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "staff_read_explorer_statistics", "qual": "( SELECT is_cac_staff() AS is_cac_staff)", "roles": ["authenticated"], "schemaname": "public", "tablename": "explorer_statistics", "with_check": null},
{"cmd": "SELECT", "permissive": "PERMISSIVE", "policyname": "staff_read_explorer_observations", "qual": "( SELECT is_cac_staff() AS is_cac_staff)", "roles": ["authenticated"], "schemaname": "public", "tablename": "explorer_statistic_observations", "with_check": null}
],
"defaults": [
{"acl": "{postgres=arwdDxtm/postgres,anon=arwdDxtm/postgres,authenticated=arwdDxtm/postgres,service_role=arwdDxtm/postgres}", "kind": "r", "owner": "postgres", "schema": "public"},
{"acl": "{postgres=X/postgres,anon=X/postgres,authenticated=X/postgres,service_role=X/postgres}", "kind": "f", "owner": "postgres", "schema": "public"},
{"acl": "{postgres=rwU/postgres,anon=rwU/postgres,authenticated=rwU/postgres,service_role=rwU/postgres}", "kind": "S", "owner": "postgres", "schema": "public"},
{"acl": "{postgres=rwU/supabase_admin,anon=rwU/supabase_admin,authenticated=rwU/supabase_admin,service_role=rwU/supabase_admin}", "kind": "S", "owner": "supabase_admin", "schema": "public"},
{"acl": "{postgres=arwdDxtm/supabase_admin,anon=arwdDxtm/supabase_admin,authenticated=arwdDxtm/supabase_admin,service_role=arwdDxtm/supabase_admin}", "kind": "r", "owner": "supabase_admin", "schema": "public"},
{"acl": "{postgres=X/supabase_admin,anon=X/supabase_admin,authenticated=X/supabase_admin,service_role=X/supabase_admin}", "kind": "f", "owner": "supabase_admin", "schema": "public"},
{"acl": "{postgres=arwdDxtm/postgres,anon=arwdDxtm/postgres,authenticated=arwdDxtm/postgres,service_role=arwdDxtm/postgres}", "kind": "r", "owner": "postgres", "schema": "storage"},
{"acl": "{postgres=X/postgres,anon=X/postgres,authenticated=X/postgres,service_role=X/postgres}", "kind": "f", "owner": "postgres", "schema": "storage"},
{"acl": "{postgres=rwU/postgres,anon=rwU/postgres,authenticated=rwU/postgres,service_role=rwU/postgres}", "kind": "S", "owner": "postgres", "schema": "storage"},
{"acl": "{postgres=arwdDxtm/supabase_auth_admin,dashboard_user=arwdDxtm/supabase_auth_admin}", "kind": "r", "owner": "supabase_auth_admin", "schema": "auth"},
{"acl": "{postgres=rwU/supabase_auth_admin,dashboard_user=rwU/supabase_auth_admin}", "kind": "S", "owner": "supabase_auth_admin", "schema": "auth"},
{"acl": "{postgres=X/supabase_auth_admin,dashboard_user=X/supabase_auth_admin}", "kind": "f", "owner": "supabase_auth_admin", "schema": "auth"},
{"acl": "{postgres=rwU/supabase_admin,anon=rwU/supabase_admin,authenticated=rwU/supabase_admin,service_role=rwU/supabase_admin}", "kind": "S", "owner": "supabase_admin", "schema": "graphql_public"},
{"acl": "{postgres=arwdDxtm/supabase_admin,anon=arwdDxtm/supabase_admin,authenticated=arwdDxtm/supabase_admin,service_role=arwdDxtm/supabase_admin}", "kind": "r", "owner": "supabase_admin", "schema": "graphql_public"},
{"acl": "{postgres=X/supabase_admin,anon=X/supabase_admin,authenticated=X/supabase_admin,service_role=X/supabase_admin}", "kind": "f", "owner": "supabase_admin", "schema": "graphql_public"},
{"acl": "{postgres=a*r*w*d*D*x*t*m*/supabase_admin}", "kind": "r", "owner": "supabase_admin", "schema": "extensions"},
{"acl": "{postgres=X*/supabase_admin}", "kind": "f", "owner": "supabase_admin", "schema": "extensions"},
{"acl": "{postgres=r*w*U*/supabase_admin}", "kind": "S", "owner": "supabase_admin", "schema": "extensions"},
{"acl": "{postgres=arwdDxtm/supabase_admin,anon=arwdDxtm/supabase_admin,authenticated=arwdDxtm/supabase_admin,service_role=arwdDxtm/supabase_admin}", "kind": "r", "owner": "supabase_admin", "schema": "graphql"},
{"acl": "{postgres=X/supabase_admin,anon=X/supabase_admin,authenticated=X/supabase_admin,service_role=X/supabase_admin}", "kind": "f", "owner": "supabase_admin", "schema": "graphql"},
{"acl": "{postgres=rwU/supabase_admin,anon=rwU/supabase_admin,authenticated=rwU/supabase_admin,service_role=rwU/supabase_admin}", "kind": "S", "owner": "supabase_admin", "schema": "graphql"},
{"acl": "{postgres=rwU/supabase_admin,dashboard_user=rwU/supabase_admin}", "kind": "S", "owner": "supabase_admin", "schema": "realtime"},
{"acl": "{postgres=X/supabase_admin,dashboard_user=X/supabase_admin}", "kind": "f", "owner": "supabase_admin", "schema": "realtime"},
{"acl": "{postgres=a*r*wdDxtm/supabase_admin,dashboard_user=arwdDxtm/supabase_admin}", "kind": "r", "owner": "supabase_admin", "schema": "realtime"},
{"acl": "{postgres=r*w*U*/supabase_admin}", "kind": "S", "owner": "supabase_admin", "schema": "cron"},
{"acl": "{postgres=a*r*w*d*D*x*t*m*/supabase_admin}", "kind": "r", "owner": "supabase_admin", "schema": "cron"},
{"acl": "{postgres=X*/supabase_admin}", "kind": "f", "owner": "supabase_admin", "schema": "cron"}
],
"functions": [
{"acl": "{postgres=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "eb5b5962e1c2368d513e0f632ad23baa", "inspection_execute": false, "name": "bill_snapshot", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "s", "schema": "group_private", "security_definer": false, "service_execute": false, "signature": "group_private.bill_snapshot(group_sessions)"},
{"acl": "{postgres=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "83bb6e04a33eaa4065dfd46c6220878a", "inspection_execute": false, "name": "build_bill_calendar", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": false, "service_execute": false, "signature": "group_private.build_bill_calendar(group_sessions,uuid)"},
{"acl": "{postgres=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "14c27238315a9f2e0f60119c20d51261", "inspection_execute": false, "name": "choice_balance_change", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "s", "schema": "group_private", "security_definer": false, "service_execute": false, "signature": "group_private.choice_balance_change(choices)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "9e71127a1e5e63a3d62383dbdaae5913", "inspection_execute": false, "name": "configure_host_session", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": true, "service_execute": false, "signature": "group_private.configure_host_session(boolean,integer,boolean)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "b31a7c763561606e58d25338910a3e3e", "inspection_execute": false, "name": "configure_host_session", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": true, "service_execute": false, "signature": "group_private.configure_host_session(boolean,integer)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "ea63e3e86e0cb865f1c746af605ba85a", "inspection_execute": false, "name": "control_bill", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": true, "service_execute": false, "signature": "group_private.control_bill(uuid,uuid,integer,text)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "4caef408b4d74f5185e4edcdf50a89c6", "inspection_execute": false, "name": "control_session", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": true, "service_execute": false, "signature": "group_private.control_session(uuid,text)"},
{"acl": "{postgres=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "d9c3bc6d8149ac6c0f5f47c4ec29db7a", "inspection_execute": false, "name": "credit_scheduled_paycheck", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": false, "service_execute": false, "signature": "group_private.credit_scheduled_paycheck()"},
{"acl": "{postgres=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "160b40a4ce11a94446e4198e9780bb7c", "inspection_execute": false, "name": "eligible_group_jobs", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "s", "schema": "group_private", "security_definer": false, "service_execute": false, "signature": "group_private.eligible_group_jobs(group_sessions)"},
{"acl": null, "anon_execute": true, "authenticated_execute": true, "definition_hash": "6b77ef3a29c69822c76d000e7ff6cd3d", "inspection_execute": true, "name": "enforce_lobby_join", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": false, "service_execute": true, "signature": "group_private.enforce_lobby_join()"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "726347cc4c5144ec6f6e3697f19563a7", "inspection_execute": false, "name": "join_session", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": true, "service_execute": false, "signature": "group_private.join_session(text)"},
{"acl": "{postgres=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "b04af72551b3a024a87bf6f306c57ad1", "inspection_execute": false, "name": "open_due_bill", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": false, "service_execute": false, "signature": "group_private.open_due_bill()"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "b941c404541f48f3bbb2b66700316407", "inspection_execute": false, "name": "read_session_review", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": true, "service_execute": false, "signature": "group_private.read_session_review(uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "92e5e10c5e1afde61b277404e4a39935", "inspection_execute": false, "name": "read_session_state", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": true, "service_execute": false, "signature": "group_private.read_session_state(uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "bdd5fe941d88490e42963347d26fb7fb", "inspection_execute": false, "name": "read_session_state_base", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": true, "service_execute": false, "signature": "group_private.read_session_state_base(uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "6a39caddb35a53ad86108fae11c3f8e5", "inspection_execute": false, "name": "read_session_state_month", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": true, "service_execute": false, "signature": "group_private.read_session_state_month(uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "5c2f4954433c0b6125587dfe0d8940fe", "inspection_execute": false, "name": "read_session_state_setup", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": true, "service_execute": false, "signature": "group_private.read_session_state_setup(uuid)"},
{"acl": null, "anon_execute": true, "authenticated_execute": true, "definition_hash": "728db79337ddfad1091b139bfb10922b", "inspection_execute": true, "name": "require_ready_to_start", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": false, "service_execute": true, "signature": "group_private.require_ready_to_start()"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "3da96724180f8ee347c20a87c77502c2", "inspection_execute": false, "name": "submit_employment_vote", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": true, "service_execute": false, "signature": "group_private.submit_employment_vote(uuid,text)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "315f81349e0d786c381992c8b31ce368", "inspection_execute": false, "name": "submit_job_vote", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": true, "service_execute": false, "signature": "group_private.submit_job_vote(uuid,uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "b5f436ca93c0176cdb186c77c11d179c", "inspection_execute": false, "name": "submit_vote", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": true, "service_execute": false, "signature": "group_private.submit_vote(uuid,uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "2d221d18d6bfd01d03078dedaffbd758", "inspection_execute": false, "name": "update_participant_setup", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": true, "service_execute": false, "signature": "group_private.update_participant_setup(uuid,uuid,boolean)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "cfa82efb4bfe3d3211af0e8e3a40515b", "inspection_execute": false, "name": "update_session_state", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": true, "service_execute": false, "signature": "group_private.update_session_state(uuid,text,uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "a88f488b982ed49485e71bd5a2377b42", "inspection_execute": false, "name": "vote_bill", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "group_private", "security_definer": true, "service_execute": false, "signature": "group_private.vote_bill(uuid,uuid,integer,text)"},
{"acl": "{postgres=X/postgres,service_role=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "f4f5734584cf220ea12d9e1a7217a9e4", "inspection_execute": false, "name": "assert_cac_staff", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": true, "signature": "assert_cac_staff(uuid)"},
{"acl": "{postgres=X/postgres,service_role=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "a35204e27efe26fe64ba8884faec9328", "inspection_execute": false, "name": "bill_description", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "s", "schema": "public", "security_definer": true, "service_execute": true, "signature": "bill_description(uuid)"},
{"acl": "{postgres=X/postgres,service_role=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "11fd931c3d63e1b291078edfac6bd393", "inspection_execute": false, "name": "capped_bill_schedule", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "s", "schema": "public", "security_definer": false, "service_execute": true, "signature": "capped_bill_schedule(uuid,uuid)"},
{"acl": "{postgres=X/postgres,service_role=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "40050ee4a2350a5b5a02db44855d3c0f", "inspection_execute": false, "name": "claim_game_data_refresh", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": true, "signature": "claim_game_data_refresh(text)"},
{"acl": "{postgres=X/postgres,service_role=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "12987b27f4d76404fd3bfa9f173c0e3d", "inspection_execute": false, "name": "claim_game_data_refresh_for_policy", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": true, "signature": "claim_game_data_refresh_for_policy(text,text)"},
{"acl": "{postgres=X/postgres,service_role=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "0e68bc8fa007c926ad7df0ef9213164f", "inspection_execute": false, "name": "claim_rentcast_monthly_request", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": true, "signature": "claim_rentcast_monthly_request(text)"},
{"acl": "{postgres=X/postgres,service_role=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "4e5cba2015044833da37f65bd814e39e", "inspection_execute": false, "name": "claim_rentcast_zip_request", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": true, "signature": "claim_rentcast_zip_request(text,text)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "ad2952012bd2892e5afc460863fcc7fb", "inspection_execute": false, "name": "configure_host_group_session", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": false, "signature": "configure_host_group_session(boolean,integer,boolean)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "0fb28f81cf9442e40e125fd17d3d023a", "inspection_execute": false, "name": "configure_host_group_session", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": false, "signature": "configure_host_group_session(boolean,integer)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "6db52fee2d40c81a9563be446112f076", "inspection_execute": false, "name": "control_group_bill", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": false, "signature": "control_group_bill(uuid,uuid,integer,text)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "9748d33e2509cc455298439930f04b72", "inspection_execute": false, "name": "control_group_session", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": false, "signature": "control_group_session(uuid,text)"},
{"acl": "{postgres=X/postgres,service_role=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "5ce84dbf83358208b5774944b871e364", "inspection_execute": false, "name": "edition_clothing_cost", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "s", "schema": "public", "security_definer": true, "service_execute": true, "signature": "edition_clothing_cost(uuid)"},
{"acl": "{=X/postgres,postgres=X/postgres,anon=X/postgres,authenticated=X/postgres,service_role=X/postgres}", "anon_execute": true, "authenticated_execute": true, "definition_hash": "e0bc9a094cecdfe8444a278852d3046f", "inspection_execute": true, "name": "explorer_guard_observation", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": true, "signature": "explorer_guard_observation()"},
{"acl": "{postgres=X/postgres,service_role=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "81394c2a2b64929eb5d2229ffcf073f8", "inspection_execute": false, "name": "explorer_promote_observation", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": true, "signature": "explorer_promote_observation(uuid,text)"},
{"acl": "{postgres=X/postgres,service_role=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "272e3ae3d99d0fab67840368cdc91907", "inspection_execute": false, "name": "explorer_refresh_token_valid", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "s", "schema": "public", "security_definer": true, "service_execute": true, "signature": "explorer_refresh_token_valid(text)"},
{"acl": "{=X/postgres,postgres=X/postgres,anon=X/postgres,authenticated=X/postgres,service_role=X/postgres}", "anon_execute": true, "authenticated_execute": true, "definition_hash": "2d4a3bdf9f6524d06e51760d1095140e", "inspection_execute": true, "name": "explorer_touch_updated_at", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": true, "signature": "explorer_touch_updated_at()"},
{"acl": "{=X/postgres,postgres=X/postgres,anon=X/postgres,authenticated=X/postgres,service_role=X/postgres}", "anon_execute": true, "authenticated_execute": true, "definition_hash": "c22e235d2f48f0ce10c160f6c475869e", "inspection_execute": true, "name": "explorer_validate_observation", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": true, "signature": "explorer_validate_observation()"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "f86a38b3b510cd771d32fc88e4cc2bfb", "inspection_execute": false, "name": "get_bill_snapshot", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "s", "schema": "public", "security_definer": false, "service_execute": false, "signature": "get_bill_snapshot(uuid)"},
{"acl": "{postgres=X/postgres,anon=X/postgres,authenticated=X/postgres,service_role=X/postgres}", "anon_execute": true, "authenticated_execute": true, "definition_hash": "36ebc79959cf15a34456a1524572f781", "inspection_execute": false, "name": "get_edition_price_updates", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "s", "schema": "public", "security_definer": true, "service_execute": true, "signature": "get_edition_price_updates(uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "e1c4fe47b8ee755321d439bddda568de", "inspection_execute": false, "name": "get_event_recap_facts", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "s", "schema": "public", "security_definer": true, "service_execute": false, "signature": "get_event_recap_facts(uuid,text)"},
{"acl": "{postgres=X/postgres,anon=X/postgres,authenticated=X/postgres,service_role=X/postgres}", "anon_execute": true, "authenticated_execute": true, "definition_hash": "fe9e04bd3cf8f88619ac923177f9331b", "inspection_execute": false, "name": "get_explorer_categories", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "s", "schema": "public", "security_definer": true, "service_execute": true, "signature": "get_explorer_categories()"},
{"acl": "{postgres=X/postgres,anon=X/postgres,authenticated=X/postgres,service_role=X/postgres}", "anon_execute": true, "authenticated_execute": true, "definition_hash": "7401eb2570f41a19809136637dee1ef7", "inspection_execute": false, "name": "get_explorer_category_statistics", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "s", "schema": "public", "security_definer": true, "service_execute": true, "signature": "get_explorer_category_statistics(text)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "1a636a1016cdf10314e3ca081ffd0c40", "inspection_execute": false, "name": "get_group_scenario_facts", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "s", "schema": "public", "security_definer": true, "service_execute": false, "signature": "get_group_scenario_facts(uuid,uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "fd3162371847e9b407a594d71d296c2d", "inspection_execute": false, "name": "get_group_session_review", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": false, "signature": "get_group_session_review(uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "5f851db0cdc267b8eab57f3bfe720a45", "inspection_execute": false, "name": "get_group_session_state", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": false, "signature": "get_group_session_state(uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "9ab9ec4633b68dce471033916400aa48", "inspection_execute": false, "name": "get_individual_result_comparisons", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "s", "schema": "public", "security_definer": true, "service_execute": false, "signature": "get_individual_result_comparisons(uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "26c99d7a30034deaa4034982637882cf", "inspection_execute": false, "name": "get_scenario_recap_facts", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "s", "schema": "public", "security_definer": true, "service_execute": false, "signature": "get_scenario_recap_facts(uuid,uuid)"},
{"acl": "{postgres=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "7b4c655fe9ac7fc87649954f1a00d415", "inspection_execute": false, "name": "guard_bill_advancement", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": false, "signature": "guard_bill_advancement()"},
{"acl": "{postgres=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "e44135904c2094544d9c7bc30b1547ac", "inspection_execute": false, "name": "guard_bill_definition", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": false, "signature": "guard_bill_definition()"},
{"acl": "{postgres=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "f0284fae7af012bd6b5590d22d025a6c", "inspection_execute": false, "name": "guard_bill_occurrence_snapshot", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": false, "signature": "guard_bill_occurrence_snapshot()"},
{"acl": "{postgres=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "4abf6c0057b7a83392aa2c99d9619df8", "inspection_execute": false, "name": "guard_bill_publication", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": false, "signature": "guard_bill_publication()"},
{"acl": "{postgres=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "cf80d61a0aa24dc032c2c3fac6cfc2e6", "inspection_execute": false, "name": "guard_published_library_content", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": false, "signature": "guard_published_library_content()"},
{"acl": "{postgres=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "7c9ec84f0097519ec94978f80750b4b2", "inspection_execute": false, "name": "guard_scenario_bill_collision", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": false, "signature": "guard_scenario_bill_collision()"},
{"acl": "{postgres=X/postgres,service_role=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "8b8850589d65987d24c0a87d5f440d30", "inspection_execute": false, "name": "guard_scenario_edition_prices", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": true, "signature": "guard_scenario_edition_prices()"},
{"acl": "{postgres=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "6b57cf19205927671f180ebac62f4658", "inspection_execute": false, "name": "guard_scenario_fact_copy", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": false, "signature": "guard_scenario_fact_copy()"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "35b1d28c748502441d981d40f0160885", "inspection_execute": false, "name": "ignore_bill", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": false, "signature": "ignore_bill(uuid,uuid)"},
{"acl": "{postgres=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "d01a34872abfae7378c5a4bb51a4e75a", "inspection_execute": false, "name": "initialize_fresh_bill_schedule", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": false, "signature": "initialize_fresh_bill_schedule()"},
{"acl": "{postgres=X/postgres,service_role=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "f017dec2d2bf2e7c238e2b66754ada64", "inspection_execute": false, "name": "is_cac_staff", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "s", "schema": "public", "security_definer": true, "service_execute": true, "signature": "is_cac_staff()"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres,service_role=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "f0290103f16e8f2c1d502d7ff503e9df", "inspection_execute": false, "name": "is_individual_player", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "s", "schema": "public", "security_definer": false, "service_execute": true, "signature": "is_individual_player()"},
{"acl": "{=X/postgres,postgres=X/postgres,anon=X/postgres,authenticated=X/postgres,service_role=X/postgres}", "anon_execute": true, "authenticated_execute": true, "definition_hash": "3977753dd659ab187638bb6dc392f92f", "inspection_execute": true, "name": "jobs_reject_published_changes", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": true, "signature": "jobs_reject_published_changes()"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "2649ebb7f45c180f2ebf10b5f3fafe2b", "inspection_execute": false, "name": "join_group_session", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": false, "signature": "join_group_session(text)"},
{"acl": "{postgres=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "045c1c74b6d3cd9633129fd3f5f2821e", "inspection_execute": false, "name": "manage_scheduled_scenario_progression", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": false, "signature": "manage_scheduled_scenario_progression()"},
{"acl": "{postgres=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "586b6284dbcfb2ca431934ad18488880", "inspection_execute": false, "name": "mark_fresh_employment_run", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": false, "signature": "mark_fresh_employment_run()"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "23042ea3452429259ae150a61e026888", "inspection_execute": false, "name": "pay_bill", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": false, "signature": "pay_bill(uuid,uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "e7989393f0dfa43909e40d95d2a246ce", "inspection_execute": false, "name": "pay_bill_with_cac", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": false, "signature": "pay_bill_with_cac(uuid,uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres,service_role=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "2afd4b971b3c97f1a8a1b6cf45bcfa75", "inspection_execute": false, "name": "publish_explorer_observation", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": true, "signature": "publish_explorer_observation(uuid)"},
{"acl": "{postgres=X/postgres,service_role=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "50aca7c8a1fc0f11ef05891c200d0373", "inspection_execute": false, "name": "publish_scenario_source_edition", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": true, "signature": "publish_scenario_source_edition(jsonb)"},
{"acl": "{postgres=X/postgres,service_role=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "bccd16b6fb00cfd71a3944bb71652a1a", "inspection_execute": false, "name": "record_explorer_observation", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": true, "signature": "record_explorer_observation(text,numeric,numeric,text,date,date,text,text)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres,service_role=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "e1fd1b36b0b629c93bbbb5b230f3d4a4", "inspection_execute": false, "name": "restore_explorer_observation", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": true, "signature": "restore_explorer_observation(uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "d662e44cbac5db6c15c776f7cb792a07", "inspection_execute": false, "name": "restore_scenario_decision", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "s", "schema": "public", "security_definer": false, "service_execute": false, "signature": "restore_scenario_decision(uuid,uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres,service_role=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "9a52f4e6594eda39da98523a6bfe4a4a", "inspection_execute": false, "name": "start_individual_playthrough", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": true, "signature": "start_individual_playthrough(uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "e64799dce4bc37c72771fc2d94ec5253", "inspection_execute": false, "name": "submit_employment_action", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": false, "signature": "submit_employment_action(uuid,uuid,integer,jsonb)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "9691c7bc1ddbdc59ecc2cb840b41e0d2", "inspection_execute": false, "name": "submit_group_employment_vote", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": false, "signature": "submit_group_employment_vote(uuid,text)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "a084c8e5864030a8755d3ef121674ee4", "inspection_execute": false, "name": "submit_group_job_vote", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": false, "signature": "submit_group_job_vote(uuid,uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "2a944dff3ef3ee172fdd3648b54de2f2", "inspection_execute": false, "name": "submit_group_vote", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": false, "signature": "submit_group_vote(uuid,uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "600bd77e46b36d084a82240b6ad57b9c", "inspection_execute": false, "name": "submit_scenario_decision", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": false, "signature": "submit_scenario_decision(uuid,uuid,uuid)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "1dac8adc0e4f21c5e9eb267837616efe", "inspection_execute": false, "name": "update_group_participant_setup", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": false, "signature": "update_group_participant_setup(uuid,uuid,boolean)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "03120b080ded90bd8f45711eccacb359", "inspection_execute": false, "name": "update_group_session_state", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": false, "signature": "update_group_session_state(uuid,text,uuid)"},
{"acl": "{postgres=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "f2f39b0b259f527b1be7e29f475da6d7", "inspection_execute": false, "name": "valid_employment_document", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "i", "schema": "public", "security_definer": false, "service_execute": false, "signature": "valid_employment_document(jsonb)"},
{"acl": "{postgres=X/postgres,service_role=X/postgres}", "anon_execute": false, "authenticated_execute": false, "definition_hash": "b39e0f64aaa24cfbbf22add9f3748d45", "inspection_execute": false, "name": "verify_game_data_refresh_token", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": true, "service_execute": true, "signature": "verify_game_data_refresh_token(text)"},
{"acl": "{postgres=X/postgres,authenticated=X/postgres}", "anon_execute": false, "authenticated_execute": true, "definition_hash": "c6f677b2c41f6ac9c36d8d9cc1d72ae6", "inspection_execute": false, "name": "vote_group_bill", "owner": "postgres", "proconfig": ["search_path=\"\""], "prokind": "f", "provolatile": "v", "schema": "public", "security_definer": false, "service_execute": false, "signature": "vote_group_bill(uuid,uuid,integer,text)"}
]
}$cms_reference$::jsonb;
 actual jsonb; expected jsonb; item jsonb; oid_value oid; section text;
BEGIN
 IF current_setting('server_version_num')::integer <> 170011 THEN
  RAISE EXCEPTION 'CMS-INSTALL-VERSION: expected reviewed PostgreSQL 17.11'; END IF;
 IF current_user <> 'postgres' OR current_database() <> 'postgres' THEN
  RAISE EXCEPTION 'CMS-INSTALL-IDENTITY: use the verified project SQL Editor postgres role'; END IF;
 IF current_setting('transaction_read_only')::boolean THEN
  RAISE EXCEPTION 'CMS-INSTALL-READ-ONLY: installation requires a separately authorized writer'; END IF;
 IF EXISTS(SELECT 1 FROM unnest(ARRAY['plpgsql','pgcrypto','supabase_vault','pg_cron','pg_net']) e
    WHERE NOT EXISTS(SELECT 1 FROM pg_extension WHERE extname=e)) THEN
  RAISE EXCEPTION 'CMS-INSTALL-EXTENSION: required existing extension missing; none will be installed'; END IF;
 IF to_regclass('auth.users') IS NULL OR to_regprocedure('auth.uid()') IS NULL
  OR to_regprocedure('auth.role()') IS NULL OR to_regprocedure('auth.jwt()') IS NULL
  OR (SELECT count(*) FROM pg_roles WHERE rolname IN('anon','authenticated','service_role','postgres'))<>4 THEN
  RAISE EXCEPTION 'CMS-INSTALL-AUTH: expected existing Auth/role prerequisites missing'; END IF;
 IF (SELECT count(*) FROM cron.job WHERE jobname IN('refresh-scenario-prices-monthly','refresh-explorer-statistics-monthly')
     AND position('https://uucneyuspeqpygiucfvr.supabase.co/' IN command)>0) <> 2 THEN
  RAISE EXCEPTION 'CMS-INSTALL-PROJECT: expected project refresh endpoint metadata not found'; END IF;
 IF to_regnamespace('cms_private') IS NOT NULL
  OR EXISTS(SELECT 1 FROM pg_proc WHERE proname LIKE 'cms_%')
  OR EXISTS(SELECT 1 FROM pg_trigger WHERE tgname LIKE 'cms_%')
  OR EXISTS(SELECT 1 FROM pg_attribute WHERE attrelid='public.content_versions'::regclass AND attname='cms_managed' AND NOT attisdropped)
  OR to_regclass('public.content_versions_number_unique') IS NOT NULL THEN
  RAISE EXCEPTION 'CMS-INSTALL-EXISTING: CMS/partial state exists; investigate, do not rerun'; END IF;

 SELECT jsonb_agg(jsonb_build_object('table',c.oid::regclass::text,'name',a.attname,
  'type',format_type(a.atttypid,a.atttypmod),'not_null',a.attnotnull,'identity',a.attidentity,
  'generated',a.attgenerated,'default',pg_get_expr(d.adbin,d.adrelid))) INTO actual
 FROM pg_attribute a JOIN pg_class c ON c.oid=a.attrelid JOIN pg_namespace n ON n.oid=c.relnamespace
 LEFT JOIN pg_attrdef d ON d.adrelid=a.attrelid AND d.adnum=a.attnum
 WHERE n.nspname IN('public','group_private') AND c.relkind IN('r','p','v','m','S') AND a.attnum>0 AND NOT a.attisdropped;
 SELECT jsonb_agg(value ORDER BY value::text) INTO actual FROM jsonb_array_elements(actual);
 SELECT jsonb_agg(value ORDER BY value::text) INTO expected FROM jsonb_array_elements(reference->'columns');
 IF actual IS DISTINCT FROM expected THEN RAISE EXCEPTION 'CMS-INSTALL-COLUMNS: hosted schema drift; compare discovery metadata'; END IF;
 IF EXISTS(SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
  WHERE n.nspname IN('public','group_private') AND c.relkind='r'
   AND (pg_get_userbyid(c.relowner)<>'postgres' OR NOT c.relrowsecurity)) THEN
  RAISE EXCEPTION 'CMS-INSTALL-TABLE-SECURITY: owner or RLS differs'; END IF;

 FOREACH section IN ARRAY ARRAY['constraints','indexes','triggers','policies','defaults'] LOOP
  CASE section
  WHEN 'constraints' THEN
   SELECT jsonb_agg(jsonb_build_object('table',conrelid::regclass::text,'name',conname,'type',contype,
    'validated',convalidated,'definition',pg_get_constraintdef(oid))) INTO actual FROM pg_constraint
    WHERE connamespace IN(SELECT oid FROM pg_namespace WHERE nspname IN('public','group_private','supabase_migrations'));
  WHEN 'indexes' THEN
   SELECT jsonb_agg(jsonb_build_object('schema',schemaname,'table',tablename,'name',indexname,'definition',indexdef)) INTO actual
    FROM pg_indexes WHERE schemaname IN('public','group_private','supabase_migrations');
  WHEN 'triggers' THEN
   SELECT jsonb_agg(jsonb_build_object('table',tgrelid::regclass::text,'name',tgname,'enabled',tgenabled,
    'function',tgfoid::regprocedure::text,'definition',pg_get_triggerdef(t.oid))) INTO actual
    FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE NOT tgisinternal AND n.nspname IN('public','group_private');
  WHEN 'policies' THEN
   SELECT jsonb_agg(to_jsonb(p)) INTO actual FROM pg_policies p WHERE schemaname IN('public','group_private');
  WHEN 'defaults' THEN
   SELECT jsonb_agg(jsonb_build_object('owner',pg_get_userbyid(defaclrole),'schema',defaclnamespace::regnamespace::text,
    'kind',defaclobjtype,'acl',defaclacl::text)) INTO actual FROM pg_default_acl;
  END CASE;
  SELECT jsonb_agg(value ORDER BY value::text) INTO actual FROM jsonb_array_elements(actual);
  SELECT jsonb_agg(value ORDER BY value::text) INTO expected FROM jsonb_array_elements(reference->section);
  IF actual IS DISTINCT FROM expected THEN RAISE EXCEPTION 'CMS-INSTALL-CATALOG: % differs from discovery',section; END IF;
 END LOOP;

 IF (SELECT count(*) FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname IN('public','group_private') AND p.prokind IN('f','p')) <> jsonb_array_length(reference->'functions') THEN
  RAISE EXCEPTION 'CMS-INSTALL-FUNCTION-SET: unexpected function additions/removals'; END IF;
 FOR item IN SELECT value FROM jsonb_array_elements(reference->'functions') LOOP
  oid_value:=to_regprocedure(CASE WHEN item->>'schema'='public' THEN 'public.' ELSE '' END || (item->>'signature'));
  IF oid_value IS NULL THEN RAISE EXCEPTION 'CMS-INSTALL-FUNCTION: missing %',item->>'signature'; END IF;
  IF md5(pg_get_functiondef(oid_value)) IS DISTINCT FROM item->>'definition_hash'
   OR (SELECT pg_get_userbyid(proowner) FROM pg_proc WHERE oid=oid_value) IS DISTINCT FROM item->>'owner'
   OR (SELECT proacl::text FROM pg_proc WHERE oid=oid_value) IS DISTINCT FROM item->>'acl'
   OR has_function_privilege('anon',oid_value,'EXECUTE') IS DISTINCT FROM (item->>'anon_execute')::boolean
   OR has_function_privilege('authenticated',oid_value,'EXECUTE') IS DISTINCT FROM (item->>'authenticated_execute')::boolean
   OR has_function_privilege('service_role',oid_value,'EXECUTE') IS DISTINCT FROM (item->>'service_execute')::boolean THEN
    RAISE EXCEPTION 'CMS-INSTALL-FUNCTION-DRIFT: body/owner/ACL differs for %',item->>'signature'; END IF;
 END LOOP;
 IF EXISTS(SELECT 1 FROM public.content_versions GROUP BY version_number HAVING count(*)>1)
  OR (SELECT coalesce(max(version_number),0) FROM public.content_versions)>=32767 THEN
  RAISE EXCEPTION 'CMS-INSTALL-ALLOCATION: duplicate numbers or exhausted smallint; no historical renumbering allowed'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.content_versions WHERE status='published' AND published_at IS NOT NULL)
  OR (SELECT version_id FROM public.content_versions WHERE status='published' AND published_at IS NOT NULL ORDER BY version_number DESC LIMIT 1)
   IS DISTINCT FROM (SELECT version_id FROM public.content_versions WHERE status='published' AND published_at IS NOT NULL ORDER BY published_at DESC,version_id LIMIT 1) THEN
  RAISE EXCEPTION 'CMS-INSTALL-HEADS: current individual/group publication heads do not agree'; END IF;
END $cms_preconditions$;

-- 2. RELEASE BLOCKER. This is not a user-configurable acknowledgement switch.
-- The exact observed publisher body is pinned above, including D019 retirement.
-- Even that known body cannot preserve arbitrary CMS edits, accepts exactly four
-- personas, and can publish a regenerated higher-number default outside CMS.
-- Shared locking prevents collisions, not this semantic loss or head-time race.
-- Neither disabling refresh nor blessing this body is authorized. A reviewed
-- compatible publisher contract AND isolated execution evidence must precede
-- a new installer revision. Keep this gate intact in this review candidate.
DO $cms_publisher_compatibility_gate$
BEGIN
 RAISE EXCEPTION USING ERRCODE='0A000',
  MESSAGE='CMS-INSTALL-BLOCKED: automatic publisher/CMS coexistence is unresolved; nothing was installed',
  DETAIL='The current publisher rebuilds fixed catalog content, can supersede CMS-authored editions, requires four personas, and uses transaction-start publication time. Its hosted D019 retirement must also survive.',
  HINT='Do not bypass this gate. Approve the compatibility contract, demonstrate recovery and isolated rehearsal, then review a new artifact revision.';
END $cms_publisher_compatibility_gate$;

-- 3. Candidate installation below is intentionally unreachable on this revision.
-- Serialize with the existing publisher before any content table lock. Short
-- timeouts bound waits; an approved rollout still needs an operational window.
SELECT pg_advisory_xact_lock(6310,1115);
LOCK TABLE public.content_versions IN ACCESS EXCLUSIVE MODE;
DO $cms_lock_existing$
DECLARE r record;
BEGIN
 FOR r IN SELECT c.oid FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
  WHERE n.nspname IN('public','group_private','supabase_migrations') AND c.relkind='r'
   AND c.oid<>'public.content_versions'::regclass ORDER BY c.oid LOOP
  EXECUTE format('LOCK TABLE %s IN SHARE MODE',r.oid::regclass);
 END LOOP;
 LOCK TABLE cron.job IN SHARE MODE;
END $cms_lock_existing$;

CREATE SCHEMA cms_private AUTHORIZATION postgres;
REVOKE ALL ON SCHEMA cms_private FROM PUBLIC,anon,authenticated,service_role;


CREATE FUNCTION cms_private.installation_snapshot() RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE r record; total bigint; fingerprint text; relations jsonb:='{}'; routines jsonb; policies jsonb; triggers jsonb; defaults jsonb; constraints_state jsonb; indexes_state jsonb;
BEGIN
 FOR r IN SELECT c.oid,n.nspname,c.relname FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
  WHERE c.relkind='r' AND (n.nspname IN('public','group_private','supabase_migrations') OR (n.nspname='cron' AND c.relname='job')) ORDER BY c.oid LOOP
  EXECUTE format('SELECT count(*),md5(coalesce(string_agg(md5((to_jsonb(t)-%L::text[])::text), ORDER BY md5((to_jsonb(t)-%L::text[])::text)),)) FROM %I.%I t',
   CASE WHEN r.nspname='public' AND r.relname='content_versions' THEN ARRAY['cms_managed'] ELSE ARRAY[]::text[] END,
   CASE WHEN r.nspname='public' AND r.relname='content_versions' THEN ARRAY['cms_managed'] ELSE ARRAY[]::text[] END,r.nspname,r.relname)
   INTO total,fingerprint;
  relations:=relations||jsonb_build_object(r.nspname||'.'||r.relname,jsonb_build_object('rows',total,'hash',fingerprint,
   'owner',(SELECT pg_get_userbyid(relowner) FROM pg_class WHERE oid=r.oid),
   'acl',(SELECT relacl::text FROM pg_class WHERE oid=r.oid),
   'column_acls',(SELECT jsonb_object_agg(attname,attacl::text) FROM pg_attribute WHERE attrelid=r.oid AND attnum>0 AND NOT attisdropped AND attname<>'cms_managed'),
   'rls',(SELECT relrowsecurity FROM pg_class WHERE oid=r.oid),
   'force_rls',(SELECT relforcerowsecurity FROM pg_class WHERE oid=r.oid)));
 END LOOP;
 SELECT jsonb_object_agg(p.oid::regprocedure::text,jsonb_build_object('hash',md5(pg_get_functiondef(p.oid)),
  'owner',pg_get_userbyid(p.proowner),'acl',p.proacl::text)) INTO routines
 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
 WHERE n.nspname IN('public','group_private') AND p.prokind IN('f','p') AND p.proname NOT LIKE 'cms_%';
 SELECT jsonb_agg(to_jsonb(p) ORDER BY schemaname,tablename,policyname) INTO policies FROM pg_policies p WHERE schemaname IN('public','group_private');
 SELECT jsonb_agg(jsonb_build_object('table',tgrelid::regclass::text,'name',tgname,'enabled',tgenabled,'definition',pg_get_triggerdef(t.oid)) ORDER BY tgrelid,tgname) INTO triggers
 FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid JOIN pg_namespace n ON n.oid=c.relnamespace
 WHERE NOT tgisinternal AND n.nspname IN('public','group_private') AND tgname NOT LIKE 'cms_%';
 SELECT jsonb_agg(jsonb_build_array(defaclrole,defaclnamespace,defaclobjtype,defaclacl::text) ORDER BY oid) INTO defaults FROM pg_default_acl;
 SELECT jsonb_agg(jsonb_build_array(conrelid::regclass::text,conname,convalidated,pg_get_constraintdef(c.oid)) ORDER BY c.oid)
  INTO constraints_state FROM pg_constraint c JOIN pg_namespace n ON n.oid=c.connamespace WHERE n.nspname IN('public','group_private','supabase_migrations');
 SELECT jsonb_agg(to_jsonb(i) ORDER BY schemaname,indexname) INTO indexes_state FROM pg_indexes i
  WHERE schemaname IN('public','group_private','supabase_migrations') AND NOT(schemaname='public' AND indexname='content_versions_number_unique');
 RETURN jsonb_build_object('relations',relations,'routines',routines,'policies',policies,'triggers',triggers,'default_privileges',defaults,
  'constraints',constraints_state,'indexes',indexes_state);
END $$;
REVOKE ALL ON FUNCTION cms_private.installation_snapshot() FROM PUBLIC,anon,authenticated,service_role;
DO $cms_capture_before$
BEGIN
 PERFORM set_config('cac.cms_installation_before',cms_private.installation_snapshot()::text,true);
END $cms_capture_before$;
ALTER TABLE public.content_versions ADD COLUMN cms_managed boolean NOT NULL DEFAULT false;
CREATE UNIQUE INDEX content_versions_number_unique ON public.content_versions(version_number);



-- 4. Final private persistence, defined once.


CREATE TABLE cms_private.workspaces (
 version_id uuid PRIMARY KEY REFERENCES public.content_versions(version_id),
 source_version uuid NOT NULL REFERENCES public.content_versions(version_id),
 name text NOT NULL CHECK(length(btrim(name)) BETWEEN 1 AND 120),
 created_by uuid NOT NULL REFERENCES auth.users(id),
 created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(),
 revision integer NOT NULL DEFAULT 0, request_id uuid NOT NULL,
 UNIQUE(created_by,request_id)
);

CREATE TABLE cms_private.lineage (
 version_id uuid NOT NULL REFERENCES cms_private.workspaces(version_id),
 table_name text NOT NULL, source_id uuid NOT NULL, draft_id uuid NOT NULL,
 PRIMARY KEY(version_id,table_name,source_id), UNIQUE(version_id,table_name,draft_id)
);

CREATE TABLE cms_private.receipts (
 version_id uuid NOT NULL REFERENCES cms_private.workspaces(version_id), request_id uuid NOT NULL,
 actor uuid NOT NULL REFERENCES auth.users(id), payload jsonb NOT NULL, result jsonb NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(), PRIMARY KEY(version_id,request_id)
);

CREATE TABLE cms_private.choice_order (
 version_id uuid NOT NULL REFERENCES cms_private.workspaces(version_id),
 choice_id uuid PRIMARY KEY REFERENCES public.choices(choice_id) ON DELETE CASCADE,
 position integer NOT NULL CHECK(position>=0)
);

CREATE TABLE cms_private.deleting(version_id uuid PRIMARY KEY);

CREATE TABLE cms_private.publications (
  version_id uuid PRIMARY KEY REFERENCES cms_private.workspaces(version_id),
  request_id uuid NOT NULL,
  actor uuid NOT NULL REFERENCES auth.users(id),
  saved_revision integer NOT NULL CHECK(saved_revision>=0),
  validator text NOT NULL,
  heads jsonb NOT NULL CHECK(jsonb_typeof(heads)='object'),
  published_at timestamptz NOT NULL,
  report jsonb NOT NULL,
  payload jsonb NOT NULL,
  result jsonb NOT NULL,
  UNIQUE(actor,request_id)
);

CREATE TABLE cms_private.publication_permits (
  version_id uuid PRIMARY KEY REFERENCES cms_private.workspaces(version_id),
  transaction_id xid8 NOT NULL,
  actor uuid NOT NULL,
  revision integer NOT NULL,
  request_id uuid NOT NULL
);

CREATE TABLE cms_private.publication_runtime_contract (
 signature text PRIMARY KEY, definition_hash text NOT NULL
);

CREATE TABLE cms_private.installations (
 installation_id text PRIMARY KEY,
 installed_at timestamptz NOT NULL,
 installed_by name NOT NULL,
 discovery_project text NOT NULL,
 preservation_snapshot jsonb NOT NULL,
 before_snapshot jsonb NOT NULL,
 approved_changes jsonb NOT NULL,
 installed_definitions jsonb NOT NULL,
 status text NOT NULL CHECK(status='installed')
);

ALTER TABLE cms_private.workspaces ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON cms_private.workspaces FROM PUBLIC,anon,authenticated,service_role;

ALTER TABLE cms_private.lineage ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON cms_private.lineage FROM PUBLIC,anon,authenticated,service_role;

ALTER TABLE cms_private.receipts ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON cms_private.receipts FROM PUBLIC,anon,authenticated,service_role;

ALTER TABLE cms_private.choice_order ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON cms_private.choice_order FROM PUBLIC,anon,authenticated,service_role;

ALTER TABLE cms_private.deleting ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON cms_private.deleting FROM PUBLIC,anon,authenticated,service_role;

ALTER TABLE cms_private.publications ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON cms_private.publications FROM PUBLIC,anon,authenticated,service_role;

ALTER TABLE cms_private.publication_permits ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON cms_private.publication_permits FROM PUBLIC,anon,authenticated,service_role;

ALTER TABLE cms_private.publication_runtime_contract ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON cms_private.publication_runtime_contract FROM PUBLIC,anon,authenticated,service_role;

ALTER TABLE cms_private.installations ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON cms_private.installations FROM PUBLIC,anon,authenticated,service_role;


-- 5. Final RPCs and helpers, including the committed routing trigger replacement.


-- Reference: docs/sql/fix_individual_cms_publication_routing.sql; final definition (see adaptation audit).

CREATE FUNCTION public.individual_scenario_candidates(v uuid,p uuid,d integer,employed boolean)
RETURNS TABLE(scenario_id uuid,scheduled boolean)
LANGUAGE sql STABLE SET search_path='' AS $eligibility$
 SELECT s.scenario_id,s.schedule_type='scheduled'
 FROM public.scenarios s
 LEFT JOIN public.scenario_library_metadata m USING(scenario_id,version_id)
 WHERE s.version_id=v AND s.persona_intent=p
 AND (m.scenario_id IS NULL OR (m.enabled AND m.engine='ordinary'
      AND (NOT m.requires_employment OR employed)))
 AND ((s.schedule_type='scheduled' AND s.default_day=d)
   OR (s.schedule_type='non_scheduled' AND m.library_key<>'D005'))
$eligibility$;

REVOKE ALL ON FUNCTION public.individual_scenario_candidates(uuid,uuid,integer,boolean) FROM PUBLIC,anon,authenticated,service_role;

-- Reference: docs/sql/fix_individual_cms_publication_routing.sql; final definition (see adaptation audit).

CREATE OR REPLACE FUNCTION public.manage_scheduled_scenario_progression() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE selected_id uuid;
BEGIN
 IF OLD.current_scenario_id IS NOT NULL
 AND (NEW.current_day IS DISTINCT FROM OLD.current_day OR NEW.employment_state->>'stage'='complete')
 AND NOT EXISTS(SELECT 1 FROM public.player_responses pr JOIN public.choices c ON c.choice_id=pr.choice_id
 WHERE pr.playthrough_id=OLD.playthrough_id AND c.scenario_id=OLD.current_scenario_id AND pr.version_id=OLD.version_id)
 THEN RAISE EXCEPTION 'Complete the current scenario before continuing'; END IF;
 IF NEW.current_day IS DISTINCT FROM OLD.current_day THEN NEW.current_scenario_id:=NULL; END IF;
 IF NEW.current_scenario_id IS NULL AND NEW.employment_state->>'stage'='day' AND NEW.status='active'
 AND NEW.current_day BETWEEN 1 AND 30 AND NEW.current_day<>2
 AND (NEW.current_day<>3 OR NEW.employment_state->>'hiredDay'='2') THEN
   IF EXISTS(SELECT 1 FROM public.playthrough_expenses e WHERE e.playthrough_id=NEW.playthrough_id AND e.due_day=NEW.current_day)
   THEN RETURN NEW; END IF;
   SELECT c.scenario_id INTO selected_id
   FROM public.individual_scenario_candidates(NEW.version_id,NEW.persona_id,
      NEW.current_day::integer,NEW.current_job_id IS NOT NULL) c
   JOIN public.content_versions v ON v.version_id=NEW.version_id
   WHERE v.status='published' AND v.published_at IS NOT NULL
     AND NOT EXISTS(SELECT 1 FROM public.player_responses pr JOIN public.choices ch ON ch.choice_id=pr.choice_id
       WHERE pr.playthrough_id=NEW.playthrough_id AND ch.scenario_id=c.scenario_id AND pr.version_id=NEW.version_id)
   ORDER BY c.scheduled DESC,md5(NEW.playthrough_id::text||NEW.current_day::text||c.scenario_id::text)
   LIMIT 1;
   -- NULL is the existing frontend placeholder, not a fabricated answer.
   NEW.current_scenario_id:=selected_id;
 END IF;
 RETURN NEW;
END $$;

REVOKE ALL ON FUNCTION public.manage_scheduled_scenario_progression() FROM PUBLIC,anon,authenticated,service_role;

-- Reference: 20261117020650_cms_scenario_workspace.sql; final definition (see adaptation audit).

CREATE FUNCTION cms_private.require_staff() RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF public.is_cac_staff() IS NOT TRUE OR auth.role() IS DISTINCT FROM 'authenticated' THEN
 RAISE EXCEPTION 'Active staff access required' USING ERRCODE='42501'; END IF;
END $$;

REVOKE ALL ON FUNCTION cms_private.require_staff() FROM PUBLIC,anon,authenticated,service_role;

-- Reference: 20261118131554_cms_atomic_publication.sql; final definition (see adaptation audit).

CREATE FUNCTION cms_private.version_guard() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF TG_OP='INSERT' THEN
  PERFORM pg_advisory_xact_lock(6310,1115);
  SELECT coalesce(max(version_number),0)+1 INTO NEW.version_number FROM public.content_versions;
  IF NEW.cms_managed THEN
   PERFORM cms_private.require_staff();
   IF NEW.status IS DISTINCT FROM 'draft' OR NEW.published_at IS NOT NULL THEN
    RAISE EXCEPTION 'CMS editions must be created as unpublished drafts'; END IF;
  END IF;
  RETURN NEW;
 END IF;
 IF TG_OP='UPDATE' AND NEW.status='published' THEN PERFORM pg_advisory_xact_lock(6310,1115); END IF;
 IF TG_OP='DELETE' AND OLD.status='draft' AND OLD.published_at IS NULL
  AND EXISTS(SELECT 1 FROM cms_private.deleting WHERE version_id=OLD.version_id) THEN
   PERFORM cms_private.require_staff(); RETURN OLD;
 END IF;
 IF OLD.cms_managed OR (TG_OP='UPDATE' AND NEW.cms_managed) THEN
  PERFORM cms_private.require_staff();
  IF TG_OP='UPDATE' AND OLD.cms_managed AND NEW.cms_managed AND OLD.status='draft' AND OLD.published_at IS NULL
   AND NEW.status='published' AND NEW.published_at IS NOT NULL
   AND (to_jsonb(NEW)-ARRAY['status','published_at'])=(to_jsonb(OLD)-ARRAY['status','published_at'])
   AND EXISTS(SELECT 1 FROM cms_private.publication_permits permit JOIN cms_private.workspaces w USING(version_id)
     WHERE permit.version_id=OLD.version_id AND permit.transaction_id=pg_current_xact_id()
     AND permit.actor=auth.uid() AND permit.revision=w.revision AND permit.request_id IS NOT NULL)
  THEN RETURN NEW; END IF;
  RAISE EXCEPTION 'CMS editions cannot be published, reassigned or deleted';
 END IF;
 IF TG_OP='UPDATE' AND NEW.version_number IS DISTINCT FROM OLD.version_number THEN
  RAISE EXCEPTION 'Edition numbers are immutable'; END IF;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF;
 RETURN NEW;
END $$;

REVOKE ALL ON FUNCTION cms_private.version_guard() FROM PUBLIC,anon,authenticated,service_role;

-- Reference: 20261117020650_cms_scenario_workspace.sql; final definition (see adaptation audit).

CREATE FUNCTION cms_private.content_guard() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v uuid;
BEGIN
 FOR v IN SELECT DISTINCT x FROM unnest(ARRAY[
 CASE WHEN TG_OP<>'INSERT' THEN OLD.version_id END,
 CASE WHEN TG_OP<>'DELETE' THEN NEW.version_id END]) x WHERE x IS NOT NULL LOOP
  IF EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=v AND status='published' AND published_at IS NOT NULL) THEN
   RAISE EXCEPTION 'Published edition content is immutable'; END IF;
  IF EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=v AND cms_managed) THEN
   PERFORM cms_private.require_staff();
   IF NOT EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=v AND status='draft' AND published_at IS NULL)
   THEN RAISE EXCEPTION 'Editable CMS draft required'; END IF;
  END IF;
 END LOOP;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF; RETURN NEW;
END $$;

REVOKE ALL ON FUNCTION cms_private.content_guard() FROM PUBLIC,anon,authenticated,service_role;

-- Reference: 20261118003605_cms_persona_persistence.sql; final definition (see adaptation audit).

CREATE FUNCTION cms_private.persona_money(p_value jsonb) RETURNS numeric
LANGUAGE plpgsql IMMUTABLE SET search_path = '' AS $$
DECLARE value numeric; text_value text := p_value #>> '{}';
BEGIN
  IF jsonb_typeof(p_value) NOT IN ('number', 'string') OR p_value IS NULL
    OR length(text_value) > 32 OR text_value !~ '^[0-9]+(\.[0-9]{1,2})?$' THEN
    RAISE EXCEPTION 'A nonnegative exact USD amount is required';
  END IF;
  value := text_value::numeric;
  IF value >= 10000000000 THEN RAISE EXCEPTION 'USD amount out of range'; END IF;
  RETURN value;
END $$;

REVOKE ALL ON FUNCTION cms_private.persona_money(jsonb) FROM PUBLIC,anon,authenticated,service_role;

-- Reference: 20261118074410_cms_job_workspace.sql; final definition (see adaptation audit).

CREATE FUNCTION cms_private.job_history(p_version uuid,p_job uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT EXISTS(SELECT 1 FROM public.playthroughs r WHERE r.version_id=p_version OR r.current_job_id=p_job
    OR position(p_job::text IN lower(r.employment_state::text))>0)
 OR EXISTS(SELECT 1 FROM public.group_sessions g WHERE g.version_id=p_version OR g.selected_job_id=p_job
    OR position(p_job::text IN lower(to_jsonb(g)::text))>0)
 OR EXISTS(SELECT 1 FROM public.group_job_votes WHERE job_id=p_job)
$$;

REVOKE ALL ON FUNCTION cms_private.job_history(uuid,uuid) FROM PUBLIC,anon,authenticated,service_role;

-- Reference: 20261118130044_cms_publication_contract.sql; final definition (see adaptation audit).

CREATE FUNCTION cms_private.immutable_publication() RETURNS trigger
LANGUAGE plpgsql SET search_path='' AS $$
BEGIN RAISE EXCEPTION 'Publication audit records are immutable'; END $$;

REVOKE ALL ON FUNCTION cms_private.immutable_publication() FROM PUBLIC,anon,authenticated,service_role;

-- Reference: docs/sql/fix_individual_cms_publication_routing.sql; final definition (see adaptation audit).

CREATE FUNCTION cms_private.publication_rule(p_code text) RETURNS jsonb
LANGUAGE sql IMMUTABLE SET search_path='' AS $$
SELECT jsonb_build_object('code',code,'severity',severity,'description',description,'basis',basis)
FROM (VALUES
('PUB-STATE','blocker','Target must be the selected CMS-owned workspace and unpublished draft, with valid status/timestamp/ownership. Prevent publication of arbitrary editions or reuse as lifecycle reassignment.','P; V, E: draft isolation.'),
('PUB-ACCESS','blocker','Recheck authenticated active staff inside protected operations, including retries; no browser DML or maintenance bypass.','P; V, E: authorization.'),
('PUB-STALE-REVIEW','blocker','Expected saved revision, validator version or either observed publication head changed. Review again; a changed head does not automatically prove permanent draft obsolescence.','P, H, G; V, R: concurrent-review binding.'),
('PUB-ORDER','blocker','Draft number is not strictly greater than the highest published number, or final server timestamp would leave either default selector pointing elsewhere. No renumbering or selector workaround.','P, H, G; V; E: current task''s overtaken-draft protection.'),
('PUB-HISTORY','blocker','Draft already has gameplay/historical dependencies, including inbound run/session/response/financial references. It must remain an isolated authoring workspace, not alter already-used content.','P and protected deletion/save dependencies; V, E: historical isolation.'),
('REL-EDITION','blocker','Across all twelve copied tables, reject orphaned or cross-edition owned links and incorrect owner versions, including choice destination metadata, fact/statistic/support/bill links and persona job references. Shared category/CAC registries are shared, not mismatches.','P, B, F, J; V, E. Single-column historical FKs do not enforce every version pairing.'),
('REL-CONSTRAINT','blocker','Stored content must satisfy actual required schema constraints and a valid transition must not fail existing guards. Apply real null/legacy allowances, not invented stricter rules.','P, B, F, J; V.'),
('PER-CATALOG','blocker','At least one persona can be offered; every offered persona must be valid. No enabled flag exists to hide an incomplete persona, and one bad row breaks the setup loader.','H; V.'),
('PER-DETAILS','blocker','Offered personas need nonblank name/description and usable finite exact starting balance compatible with the existing authoring/financial contract. Missing description or money fails loading; negative balance is outside the approved CMS monetary contract.','H, E; V, E.'),
('PER-EMPLOYMENT','blocker','Explicit English/computer booleans, null starting job and zero coalesced starting weekly income. Null weekly income is accepted as zero, as the current loader does. Do not edit these values automatically.','H, E; V, E: all households start unemployed.'),
('JOB-STARTABLE-CATALOG','blocker','At least two active, approved jobs explicitly require neither English nor computer skills, permitting initialization and fallback. This count comes from the actual initialize RPC.','E; V.'),
('JOB-VISIBLE-VALID','blocker','All active/approved jobs must pass current job loaders and application checks: required text/year, finite usable wage/generated gross/hours and explicit skill flags; retain real DB active prerequisites. Inactive/unapproved incomplete jobs do not fail this rule.','H, E, J; V. No generated-income input or new qualifications.'),
('SCN-PLAYABLE-CONTENT','blocker','Selected scenario has incomplete narrative or choices. Optional scenario completeness is not a minimum-publication requirement; review before using this content.','November 18 minimum viable content policy; verified runtime and database contract.'),
('SCN-ANSWER-AVAILABLE','blocker','Selected scenario has no answer available without support. Review its choices before testing that scenario.','November 18 minimum viable content policy; verified runtime and database contract.'),
('SCN-UNSUPPORTED-EFFECT','blocker','A selectable ordinary answer must not have a `cac_support_effects` record that individual submission explicitly rejects. Preserve/report it; never convert or remove it.','S; V.'),
('SCN-ROUTE-COVERAGE','warning','Optional scenario scheduling may exhaust its candidate pool or contain competing legacy slots. Review scheduling before testing this route; no filler scenarios are required.','November 18 minimum viable content policy; verified runtime and database contract.'),
('EXP-DEFINITION','blocker','All persona expense definitions must have matching edition/persona and existing valid name, exact amount/fixed fee and first-day/interval semantics. Calculated occurrences and run state are never authored.','B; V, E.'),
('EXP-SCENARIO-COLLISION','blocker','Any scenario/expense pairing rejected by the existing publication guard blocks publication, even if metadata marks the scenario disabled. The guard ignores those flags; pretending otherwise would fail the transaction.','B; V. This is an actual database restriction, not proof that dormant content is playable.'),
('FACT-STORED-VALID','blocker','Existing fact rows must preserve valid schema identity/role/key/text/source and owner relationships. HTTPS source and no unresolved braces are real constraints. Evidence must remain present as stored; no invented evidence schema or attestation.','F, P; V.'),
('FACT-ACTIVE-ROLES','warning','Scenario has no authored fact for this role. Facts are optional; gameplay displays no fact when none is eligible.','November 18 minimum viable content policy; verified runtime and database contract.'),
('FACT-GENERAL-CONFLICT','warning','The same eligible general fact may appear on multiple events. Repetition is allowed for minimum publication; review only if variety is desired.','November 18 minimum viable content policy; verified runtime and database contract.'),
('TAX-CONFIGURATION','warning','An authored tax scenario is not reachable in a scheduled ordinary slot. Tax scenarios are optional and no exact day is required.','November 18 minimum viable content policy; verified runtime and database contract.'),
('TAX-EXACTLY-ONCE','warning','An authored tax scenario may be skipped or displaced on this route. Optional tax content does not prevent minimum publication.','November 18 minimum viable content policy; verified runtime and database contract.'),
('PUB-MANDATORY-UNPROVEN','blocker','Individual gameplay or database safety functions changed since this validator was reviewed. Revalidate their structural contract before publication; optional content guarantees are not required.','November 18 minimum viable content policy; verified runtime and database contract.'),
('PUB-SUPPORTED-MODE-FAILURE','information','Retired publication gate: group implementation failures are documented separately and never impose canonical content requirements.','November 18 minimum viable content policy; verified runtime and database contract.'),
('SCN-DORMANT-INCOMPLETE','warning','Explicitly disabled ordinary catalog content, proven outside canonical decisions and recap lookup, lacks text/choices/fact roles. Retain it without a completeness blocker. Structural constraints still apply.','Current task, S, F; E clarification, R diagnostic.'),
('SCN-UNEXPECTED-EXCLUSION','warning','General/unassigned scenarios, missing library metadata or employment gating exclude optional content. Review intended availability; absence does not impose coverage or tax requirements.','S; V, R.'),
('SCN-SCHEDULE-ALTERNATIVES','warning','Multiple library scenarios can compete for a day; each is not guaranteed to appear. Review optional scheduling without imposing filler content requirements.','S; V, R.'),
('SCN-CONDITIONAL-DAY','warning','An ordinary Day-2 slot is excluded, and Day 3 depends on hiring. Slots beyond the calendar or on skipped paths do not imply guaranteed content.','S, E; V, R.'),
('SCN-DORMANCY-UNCERTAIN','warning','Availability of optional content cannot be established confidently. Report the uncertainty without imposing scenario completeness requirements.','S, F; R.'),
('FACT-DISPLAY-INELIGIBLE','information','Eligibility is an ordinary authoring setting, not a publication problem. Empty eligible results are supported.','November 18 minimum viable content policy; verified runtime and database contract.'),
('FACT-PROVENANCE-LIMITED','warning','Reporting period absent, evidence empty/unstructured, or structured source/text linkage cannot be verified mechanically. This is not attestation or a reason to edit read-only statistics.','F, CMS fact contract; V, R.'),
('FACT-VARIETY-UNCERTAIN','warning','Semantic equivalence or co-reachability cannot reliably be inferred from text or evidence. Variety is optional and no automatic equivalence decision or text-to-statistic binding is introduced.','A, F; V, R.'),
('FACT-CAC-REUSE','warning','Multiple events reuse CAC copy. Repetition is allowed; variety is an optional content concern, not a pool-exhaustion guarantee.','A; E, R diagnostic.'),
('EXP-OUTSIDE-CALENDAR','warning','First due day is after 30, so no bill occurrence is produced in the simulation. It is valid under existing expense constraints.','B; V, R.'),
('EXP-RECAP-MISSING','warning','Expense has no context link or event copy. Bills still work financially; do not create links or facts.','B, F; V, R.'),
('SCN-DORMANT-EFFECT','warning','Unsupported support-effect data exists only on proven dormant ordinary content. Report preserved legacy data; do not activate or rewrite it.','S; V, R.'),
('PUB-SOURCE-BEHIND','warning','Draft was copied from an older source than the current canonical default. Show source/current edition and changes, without automatic rebasing. Source age alone is not the previously defined numeric-order prohibition.','P, H; V, R.'),
('PLATFORM-GROUP-DIVERGENCE','information','Group interaction incompatibilities are documented separately from canonical publication validation.','November 18 minimum viable content policy; verified runtime and database contract.'),
('PLATFORM-FACT-HISTORY','information','Fact display history and variety are not required for minimum publication.','November 18 minimum viable content policy; verified runtime and database contract.'),
('INFO-EDITION-SNAPSHOT','information','Saved revision, source, authoring counts and both current selection heads. Confirms what is being reviewed.','P, H, G; V, R.'),
('INFO-CONTENT-REACHABILITY','information','Counts/lists by canonical decision, employment recap, bill recap and dormant/unexpectedly excluded content. Prevent mistaken catalog-size assumptions.','S, F; V, R.'),
('INFO-FACT-DISPLAY','information','Eligible general copy is returned for the event; CAC copy additionally needs support mode. No eligible result means an empty area. Existing `fact`/`context` headings differ.','F; V.'),
('JOB-OPTIONAL-METADATA','information','Entry education, related experience, on-the-job training or requirements note is absent/non-text legacy metadata. No loader/eligibility requirement is inferred.','H, J; V; E: deferred fields.'),
('INFO-INACTIVE-JOBS','information','Inactive/unapproved incomplete jobs are retained, not exposed as currently playable jobs.','H, J; V.'),
('INFO-GENERATED-INCOME','information','PostgreSQL generates weekly gross; no publication recalculation or editing of persona starting income/job assignment.','J, E; V, E.'),
('INFO-NEXT-METADATA','information','`next_scenario_id` is stored, edition-validated metadata; no routing, required outgoing edge or acyclic-graph rule exists.','S, P; V.'),
('INFO-SHARED-REFERENCES','information','Categories/CAC registries remain shared; statistics are read-only; evidence does not automatically bind copy to statistics.','P, F; V, E.'),
('INFO-PRESERVATION','information','Published/source content and historical runs stay pinned; new drafts remap identities. No silent repairs or historical edits.','P, B; V, E.'),
('INFO-NUMBER-CAPACITY','information','Edition numbers are smallint and draft creation uses max+1. Near/exhausted capacity affects **new draft creation**, not in-place publication of an already allocated valid number.','P; V, R.'),
('INFO-LEGACY-PRICE-DATA','information','Edition prices are copied without changing the source snapshot. Individual clothing uses the pinned edition price; hosted group clothing still uses its existing $60 behavior. No gameplay change is installed.','E, `tools/local_sql/cms_price_compatibility.sql`; V limited to inspected code.')) rules(code,severity,description,basis) WHERE code=p_code
$$;

REVOKE ALL ON FUNCTION cms_private.publication_rule(text) FROM PUBLIC,anon,authenticated,service_role;

-- Reference: 20261118130349_cms_publication_preflight.sql; final definition (see adaptation audit).

CREATE FUNCTION cms_private.publication_finding(p_code text,p_affected jsonb,p_message text DEFAULT NULL,p_origin text DEFAULT 'content') RETURNS jsonb
LANGUAGE plpgsql IMMUTABLE SET search_path='' AS $$
DECLARE rule jsonb:=cms_private.publication_rule(p_code); BEGIN
 IF rule IS NULL THEN RAISE EXCEPTION 'Unknown publication rule %',p_code; END IF;
 RETURN rule||jsonb_build_object('affected',p_affected,'message',coalesce(p_message,rule->>'description'),'origin',p_origin);
END $$;

REVOKE ALL ON FUNCTION cms_private.publication_finding(text,jsonb,text,text) FROM PUBLIC,anon,authenticated,service_role;

-- Reference: 20261118130349_cms_publication_preflight.sql; final definition (see adaptation audit).

CREATE FUNCTION cms_private.publication_heads() RETURNS jsonb
LANGUAGE sql STABLE SET search_path='' AS $$
SELECT jsonb_build_object('individual',(SELECT version_id FROM public.content_versions WHERE status='published' AND published_at IS NOT NULL ORDER BY version_number DESC LIMIT 1),
 'group',(SELECT version_id FROM public.content_versions WHERE status='published' AND published_at IS NOT NULL ORDER BY published_at DESC,version_id LIMIT 1))
$$;

REVOKE ALL ON FUNCTION cms_private.publication_heads() FROM PUBLIC,anon,authenticated,service_role;

-- Reference: 20261118130349_cms_publication_preflight.sql; final definition (see adaptation audit).

CREATE FUNCTION cms_private.publication_money(n numeric) RETURNS boolean
LANGUAGE sql IMMUTABLE SET search_path='' AS $$
 SELECT coalesce(n::text NOT IN ('NaN','Infinity','-Infinity') AND n=round(n,2) AND abs(n)*100<=9007199254740991,false)
$$;

REVOKE ALL ON FUNCTION cms_private.publication_money(numeric) FROM PUBLIC,anon,authenticated,service_role;

-- Reference: docs/sql/fix_individual_cms_publication_routing.sql; final definition (see adaptation audit).

CREATE FUNCTION cms_private.publication_route(v uuid,p uuid,h integer)
RETURNS TABLE(day integer,candidates uuid[],scheduled boolean)
LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT d,coalesce(array_agg(c.scenario_id ORDER BY c.scenario_id)
   FILTER(WHERE c.scenario_id IS NOT NULL),'{}'::uuid[]),coalesce(bool_or(c.scheduled),false)
 FROM generate_series(1,30) d
 LEFT JOIN LATERAL (
   SELECT x.* FROM public.individual_scenario_candidates(v,p,d,d>=h) x
   WHERE x.scheduled OR NOT EXISTS(
     SELECT 1 FROM public.individual_scenario_candidates(v,p,d,d>=h) y WHERE y.scheduled)
 ) c ON true
 WHERE d<>2 AND (d<>3 OR h=2)
 AND NOT EXISTS(SELECT 1 FROM public.capped_bill_schedule(p,v) e WHERE e.due_day=d)
 GROUP BY d ORDER BY d
$$;

REVOKE ALL ON FUNCTION cms_private.publication_route(uuid,uuid,integer) FROM PUBLIC,anon,authenticated,service_role;

-- Reference: 20261118130349_cms_publication_preflight.sql; final definition (see adaptation audit).

CREATE FUNCTION cms_private.publication_events(v uuid)
RETURNS TABLE(scenario_id uuid,persona_id uuid,day integer,hired_day integer,context text)
LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT sid,p.persona_id,r.day,h,'ordinary' FROM public.personas p CROSS JOIN (VALUES(2),(3)) branches(h)
 CROSS JOIN LATERAL cms_private.publication_route(v,p.persona_id,h) r CROSS JOIN LATERAL unnest(r.candidates) sid WHERE p.version_id=v
 UNION ALL
 SELECT s.scenario_id,p.persona_id,CASE m.library_key WHEN 'D001' THEN 0 WHEN 'D002' THEN 2 WHEN 'D003' THEN 2 ELSE 3 END,h,'employment:'||m.library_key
 FROM public.personas p JOIN public.scenarios s ON s.persona_intent=p.persona_id AND s.version_id=v
 JOIN public.scenario_library_metadata m ON m.scenario_id=s.scenario_id AND m.version_id=v
 CROSS JOIN (VALUES(2),(3)) branches(h) WHERE p.version_id=v AND m.library_key IN ('D001','D002','D003','D004')
 AND (h=3 OR m.library_key IN ('D001','D002'))
 UNION ALL
 SELECT l.scenario_id,p.persona_id,e.due_day,h,'bill:'||e.expense_id::text FROM public.personas p
 CROSS JOIN LATERAL public.capped_bill_schedule(p.persona_id,v) e
 JOIN public.scenario_bill_links l ON l.expense_id=e.expense_id AND l.version_id=v
 CROSS JOIN (VALUES(2),(3)) branches(h) WHERE p.version_id=v
$$;

REVOKE ALL ON FUNCTION cms_private.publication_events(uuid) FROM PUBLIC,anon,authenticated,service_role;

-- Reference: 20261118130349_cms_publication_preflight.sql; final definition (see adaptation audit).

CREATE FUNCTION cms_private.publication_group_questions(v uuid,p uuid) RETURNS SETOF public.scenarios
LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT d.* FROM (SELECT DISTINCT ON(lower(q.title),coalesce(q.description,'')) q.* FROM public.scenarios q
 WHERE q.version_id=v AND (q.persona_intent=p OR q.persona_intent IS NULL)
 AND EXISTS(SELECT 1 FROM public.choices c WHERE c.scenario_id=q.scenario_id AND c.version_id=v)
 ORDER BY lower(q.title),coalesce(q.description,''),q.scenario_id) d
 ORDER BY d.default_day NULLS LAST,lower(d.title),d.scenario_id LIMIT 30
$$;

REVOKE ALL ON FUNCTION cms_private.publication_group_questions(uuid,uuid) FROM PUBLIC,anon,authenticated,service_role;

-- Reference: 20261118131554_cms_atomic_publication.sql; final definition (see adaptation audit).

CREATE FUNCTION public.cms_list_drafts() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM cms_private.require_staff();
 RETURN coalesce((SELECT jsonb_agg(to_jsonb(w) ORDER BY w.updated_at DESC,w.version_id)
 FROM cms_private.workspaces w JOIN public.content_versions v USING(version_id)
 WHERE v.cms_managed AND v.status='draft' AND v.published_at IS NULL),'[]');
END $$;

REVOKE ALL ON FUNCTION public.cms_list_drafts() FROM PUBLIC,anon,authenticated,service_role;

GRANT EXECUTE ON FUNCTION public.cms_list_drafts() TO authenticated;

-- Reference: 20261118131554_cms_atomic_publication.sql; final definition (see adaptation audit).

CREATE FUNCTION public.cms_read_draft(p_version uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE w cms_private.workspaces;
BEGIN
 PERFORM cms_private.require_staff();
 SELECT * INTO STRICT w FROM cms_private.workspaces WHERE version_id=p_version;
 RETURN jsonb_build_object(
 'workspace',to_jsonb(w),
 'edition',(SELECT to_jsonb(v) FROM public.content_versions v WHERE version_id=p_version),
 'publication',(SELECT result FROM cms_private.publications WHERE version_id=p_version),
 'scenarios',coalesce((SELECT jsonb_agg(to_jsonb(s) ORDER BY s.title,s.scenario_id) FROM public.scenarios s WHERE version_id=p_version),'[]'::jsonb),
 'categories',coalesce((SELECT jsonb_agg(jsonb_build_object('category_id',category_id,'name',name) ORDER BY name) FROM public.categories),'[]'::jsonb),
 'choices',coalesce((SELECT jsonb_agg(to_jsonb(c) ORDER BY coalesce(o.position,0),c.choice_id) FROM public.choices c LEFT JOIN cms_private.choice_order o USING(choice_id) WHERE c.version_id=p_version),'[]'::jsonb),
 'facts',coalesce((SELECT jsonb_agg(to_jsonb(f) ORDER BY scenario_id,fact_role) FROM public.scenario_fact_copy f WHERE version_id=p_version),'[]'::jsonb),
 'personas',coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY p.name,p.persona_id) FROM public.personas p WHERE version_id=p_version),'[]'::jsonb),
 'expenses',coalesce((SELECT jsonb_agg(to_jsonb(e) ORDER BY e.first_due_day,e.name,e.expense_id) FROM public.persona_expenses e WHERE version_id=p_version),'[]'::jsonb),
 'bill_links',coalesce((SELECT jsonb_agg(to_jsonb(l) ORDER BY l.expense_id) FROM public.scenario_bill_links l WHERE version_id=p_version),'[]'::jsonb),
 'jobs',coalesce((SELECT jsonb_agg(to_jsonb(j) ORDER BY title,job_id) FROM public.jobs j WHERE version_id=p_version),'[]'::jsonb));
END $$;

REVOKE ALL ON FUNCTION public.cms_read_draft(uuid) FROM PUBLIC,anon,authenticated,service_role;

GRANT EXECUTE ON FUNCTION public.cms_read_draft(uuid) TO authenticated;

-- Reference: 20261117020650_cms_scenario_workspace.sql; final definition (see adaptation audit).

CREATE FUNCTION public.cms_create_draft(p_source uuid,p_name text,p_request uuid) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v uuid; prior cms_private.workspaces; tables text[]:=ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects','scenario_statistics','scenario_library_metadata','scenario_fact_copy','scenario_bill_links','scenario_edition_prices'];
 t text; key text; snapshot jsonb; item jsonb; field record; mapped uuid; cols text; q text;
BEGIN
 PERFORM cms_private.require_staff();
 IF p_request IS NULL OR p_name IS NULL OR length(btrim(p_name)) NOT BETWEEN 1 AND 120 THEN RAISE EXCEPTION 'Draft name and request required'; END IF;
 PERFORM pg_advisory_xact_lock(6310,1115);
 SELECT * INTO prior FROM cms_private.workspaces WHERE created_by=auth.uid() AND request_id=p_request;
 IF FOUND THEN
  IF prior.source_version<>p_source OR prior.name<>btrim(p_name) THEN RAISE EXCEPTION 'Request reused with different input'; END IF;
  RETURN prior.version_id;
 END IF;
 IF NOT EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=p_source AND status='published' AND published_at IS NOT NULL)
 THEN RAISE EXCEPTION 'Published source edition required'; END IF;
 -- One statement captures all source content in one MVCC snapshot.
 SELECT string_agg(format('SELECT %L AS name, coalesce(jsonb_agg(to_jsonb(r)),''[]''::jsonb) AS rows FROM public.%I r WHERE version_id=$1',x,x),' UNION ALL ') INTO q FROM unnest(tables) x;
 EXECUTE 'SELECT jsonb_object_agg(name,rows) FROM ('||q||') captured' INTO snapshot USING p_source;
 INSERT INTO public.content_versions(version_id,version_number,status,created_by,created_at,published_at,change_summary,cms_managed)
 VALUES(gen_random_uuid(),1,'draft',auth.uid(),now(),NULL,btrim(p_name),true) RETURNING version_id INTO v;
 INSERT INTO cms_private.workspaces(version_id,source_version,name,created_by,request_id) VALUES(v,p_source,btrim(p_name),auth.uid(),p_request);
 FOREACH t IN ARRAY ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects'] LOOP
  key:=CASE t WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'scenarios' THEN 'scenario_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'statistics' THEN 'statistic_id' ELSE 'support_effect_id' END;
  INSERT INTO cms_private.lineage SELECT v,t,(r->>key)::uuid,gen_random_uuid() FROM jsonb_array_elements(snapshot->t) r;
 END LOOP;
 FOREACH t IN ARRAY tables LOOP
  SELECT string_agg(quote_ident(attname),',' ORDER BY attnum) INTO cols FROM pg_attribute WHERE attrelid=('public.'||t)::regclass AND attnum>0 AND NOT attisdropped AND attgenerated='';
  FOR item IN SELECT value FROM jsonb_array_elements(snapshot->t) LOOP
   item:=jsonb_set(item,'{version_id}',to_jsonb(v));
   -- Remap owned primary IDs and every FK into copied content, retaining shared references.
   FOR field IN SELECT a.attname AS column_name, rt.relname AS target
    FROM pg_constraint c JOIN pg_class rt ON rt.oid=c.confrelid
    JOIN pg_attribute a ON a.attrelid=c.conrelid AND a.attnum=c.conkey[1]
    WHERE c.conrelid=('public.'||t)::regclass AND c.contype='f' AND cardinality(c.conkey)=1
      AND rt.relname=ANY(ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects'])
    UNION SELECT CASE t WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'scenarios' THEN 'scenario_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'statistics' THEN 'statistic_id' WHEN 'cac_support_effects' THEN 'support_effect_id' END,t
    WHERE t=ANY(ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects']) LOOP
     IF item->>field.column_name IS NOT NULL THEN
      SELECT draft_id INTO mapped FROM cms_private.lineage WHERE version_id=v AND table_name=field.target AND source_id=(item->>field.column_name)::uuid;
      IF NOT FOUND THEN RAISE EXCEPTION 'Cross-edition dependency in %.%',t,field.column_name; END IF;
      item:=jsonb_set(item,ARRAY[field.column_name],to_jsonb(mapped));
     END IF;
   END LOOP;
   EXECUTE format('INSERT INTO public.%I (%s) SELECT %s FROM jsonb_populate_record(NULL::public.%I,$1)',t,cols,cols,t) USING item;
  END LOOP;
 END LOOP;
 INSERT INTO cms_private.choice_order(version_id,choice_id,position)
 SELECT v,l.draft_id,o.position FROM source_refresh_private.choice_positions(p_source) o
 JOIN cms_private.lineage l ON l.version_id=v AND l.table_name='choices' AND l.source_id=o.choice_id
 ;
 PERFORM source_refresh_private.ensure_snapshot(v,p_source);
 RETURN v;
END $$;

REVOKE ALL ON FUNCTION public.cms_create_draft(uuid,text,uuid) FROM PUBLIC,anon,authenticated,service_role;

GRANT EXECUTE ON FUNCTION public.cms_create_draft(uuid,text,uuid) TO authenticated;

-- Reference: 20261117020650_cms_scenario_workspace.sql; final definition (see adaptation audit).

CREATE FUNCTION public.cms_save_scenario(p_version uuid,p_revision integer,p_request uuid,p_scenario uuid,p_title text,p_description text,p_category uuid,p_persona uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE w cms_private.workspaces; receipt cms_private.receipts; payload jsonb:=jsonb_build_array(p_revision,p_scenario,p_title,p_description,p_category,p_persona); sid uuid:=p_scenario; result jsonb; k integer;
BEGIN
 PERFORM cms_private.require_staff();
 SELECT * INTO STRICT w FROM cms_private.workspaces WHERE version_id=p_version FOR UPDATE;
 SELECT * INTO receipt FROM cms_private.receipts WHERE version_id=p_version AND request_id=p_request;
 IF FOUND THEN
  IF receipt.actor<>auth.uid() OR receipt.payload<>payload THEN RAISE EXCEPTION 'Request reused with different input'; END IF;
  RETURN receipt.result;
 END IF;
 IF p_request IS NULL OR p_revision IS DISTINCT FROM w.revision THEN RAISE EXCEPTION 'Draft changed. Reload before saving.' USING ERRCODE='40001'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=p_version AND cms_managed AND status='draft' AND published_at IS NULL) THEN RAISE EXCEPTION 'Editable draft required'; END IF;
 IF p_title IS NULL OR length(btrim(p_title)) NOT BETWEEN 1 AND 200 OR p_description IS NULL OR length(btrim(p_description)) NOT BETWEEN 1 AND 20000 THEN RAISE EXCEPTION 'Title and description required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.categories WHERE category_id=p_category) THEN RAISE EXCEPTION 'Valid category required'; END IF;
 IF p_persona IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.personas WHERE persona_id=p_persona AND version_id=p_version) THEN RAISE EXCEPTION 'Persona must belong to this draft'; END IF;
 IF sid IS NULL THEN
  sid:=gen_random_uuid();
  INSERT INTO public.scenarios(scenario_id,version_id,title,description,category_id,persona_intent,schedule_type,default_day)
  VALUES(sid,p_version,btrim(p_title),p_description,p_category,p_persona,'non_scheduled',NULL);
  SELECT greatest(coalesce(max(substring(library_key from 2)::integer),0),60)+1 INTO k FROM public.scenario_library_metadata WHERE version_id=p_version;
  IF k>999 THEN RAISE EXCEPTION 'Library key capacity reached'; END IF;
  INSERT INTO public.scenario_library_metadata(scenario_id,version_id,library_key,engine) VALUES(sid,p_version,'D'||lpad(k::text,3,'0'),'ordinary');
 ELSE
  UPDATE public.scenarios SET title=btrim(p_title),description=p_description,category_id=p_category,persona_intent=p_persona WHERE scenario_id=sid AND version_id=p_version;
  IF NOT FOUND THEN RAISE EXCEPTION 'Scenario does not belong to this draft'; END IF;
 END IF;
 UPDATE cms_private.workspaces SET revision=revision+1,updated_at=now() WHERE version_id=p_version;
 result:=jsonb_build_object('scenario_id',sid,'revision',w.revision+1);
 INSERT INTO cms_private.receipts VALUES(p_version,p_request,auth.uid(),payload,result,now());
 RETURN result;
END $$;

REVOKE ALL ON FUNCTION public.cms_save_scenario(uuid,integer,uuid,uuid,text,text,uuid,uuid) FROM PUBLIC,anon,authenticated,service_role;

GRANT EXECUTE ON FUNCTION public.cms_save_scenario(uuid,integer,uuid,uuid,text,text,uuid,uuid) TO authenticated;

-- Reference: 20261117152243_cms_scenario_choices.sql; final definition (see adaptation audit).

CREATE FUNCTION public.cms_save_scenario_bundle(p_version uuid,p_revision integer,p_request uuid,p_scenario uuid,p_title text,p_description text,p_category uuid,p_persona uuid,p_schedule text,p_day integer,p_choices jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE bundle_payload jsonb:=jsonb_build_array(p_revision,p_scenario,p_title,p_description,p_category,p_persona,p_schedule,p_day,p_choices); receipt cms_private.receipts; result jsonb; sid uuid; ch jsonb; cid uuid; seen uuid[]:='{}'; pos integer:=0; amount numeric; upfront numeric;
BEGIN
 PERFORM cms_private.require_staff();
 PERFORM 1 FROM cms_private.workspaces WHERE version_id=p_version FOR UPDATE;
 SELECT * INTO receipt FROM cms_private.receipts WHERE version_id=p_version AND request_id=p_request;
 IF FOUND THEN
 IF receipt.actor<>auth.uid() OR receipt.payload<>bundle_payload THEN RAISE EXCEPTION 'Request reused with different input'; END IF;
 RETURN receipt.result; END IF;
 IF p_schedule IS NULL OR p_schedule NOT IN ('scheduled','non_scheduled') OR (p_schedule='scheduled' AND (p_day IS NULL OR p_day NOT BETWEEN 1 AND 30)) OR (p_schedule='non_scheduled' AND p_day IS NOT NULL) THEN RAISE EXCEPTION 'Invalid schedule'; END IF;
 IF jsonb_typeof(p_choices) IS DISTINCT FROM 'array' OR jsonb_array_length(p_choices)>50 THEN RAISE EXCEPTION 'Invalid choices'; END IF;
 UPDATE public.scenarios SET schedule_type=p_schedule,default_day=p_day,persona_intent=p_persona WHERE scenario_id=p_scenario AND version_id=p_version;
 result:=public.cms_save_scenario(p_version,p_revision,p_request,p_scenario,p_title,p_description,p_category,p_persona);
 sid:=(result->>'scenario_id')::uuid;
 UPDATE public.scenarios SET schedule_type=p_schedule,default_day=p_day WHERE scenario_id=sid AND version_id=p_version;
 FOR ch IN SELECT value FROM jsonb_array_elements(p_choices) LOOP
 cid:=nullif(ch->>'choice_id','')::uuid;
 IF cid IS NOT NULL AND (cid=ANY(seen) OR NOT EXISTS(SELECT 1 FROM public.choices WHERE choice_id=cid AND scenario_id=sid AND version_id=p_version)) THEN RAISE EXCEPTION 'Invalid choice ownership'; END IF;
 IF length(btrim(coalesce(ch->>'choice_text',''))) NOT BETWEEN 1 AND 2000 OR length(btrim(coalesce(ch->>'response_text',''))) NOT BETWEEN 1 AND 10000 OR jsonb_typeof(ch->'requires_cac') IS DISTINCT FROM 'boolean' THEN RAISE EXCEPTION 'Complete choice text and response required'; END IF;
 amount:=(ch->>'balance_change')::numeric; upfront:=(ch->>'upfront_cost')::numeric;
 IF amount IS NULL OR upfront IS NULL OR amount::text IN ('NaN','Infinity','-Infinity') OR upfront::text IN ('NaN','Infinity','-Infinity') OR abs(amount)>=10000000000 OR upfront<0 OR upfront>=10000000000 OR amount<>round(amount,2) OR upfront<>round(upfront,2) THEN RAISE EXCEPTION 'Invalid choice money'; END IF;
 IF nullif(ch->>'next_scenario_id','') IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.scenarios WHERE scenario_id=(ch->>'next_scenario_id')::uuid AND version_id=p_version) THEN RAISE EXCEPTION 'Destination must belong to draft'; END IF;
 IF cid IS NULL THEN cid:=gen_random_uuid(); INSERT INTO public.choices(choice_id,scenario_id,version_id,next_scenario_id) VALUES(cid,sid,p_version,NULL); END IF;
 UPDATE public.choices SET choice_text=ch->>'choice_text',response_text=ch->>'response_text',balance_change=amount,upfront_cost=upfront,requires_cac=(ch->>'requires_cac')::boolean,next_scenario_id=nullif(ch->>'next_scenario_id','')::uuid WHERE choice_id=cid;
 INSERT INTO cms_private.choice_order VALUES(p_version,cid,pos) ON CONFLICT(choice_id) DO UPDATE SET position=excluded.position;
 seen:=array_append(seen,cid); pos:=pos+1;
 END LOOP;
 DELETE FROM public.choices WHERE scenario_id=sid AND version_id=p_version AND NOT(choice_id=ANY(seen));
 UPDATE cms_private.receipts r SET payload=bundle_payload WHERE r.version_id=p_version AND r.request_id=p_request;
 RETURN result;
END $$;

REVOKE ALL ON FUNCTION public.cms_save_scenario_bundle(uuid,integer,uuid,uuid,text,text,uuid,uuid,text,integer,jsonb) FROM PUBLIC,anon,authenticated,service_role;

GRANT EXECUTE ON FUNCTION public.cms_save_scenario_bundle(uuid,integer,uuid,uuid,text,text,uuid,uuid,text,integer,jsonb) TO authenticated;

-- Reference: 20261117155926_cms_draft_deletion.sql; final definition (see adaptation audit).

CREATE FUNCTION public.cms_delete_draft(p_version uuid,p_revision integer) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE w cms_private.workspaces; x record; join_sql text; found_ref boolean; t text;
 owned oid[]:=ARRAY['public.content_versions'::regclass,'public.jobs'::regclass,'public.personas'::regclass,'public.scenarios'::regclass,'public.choices'::regclass,'public.persona_expenses'::regclass,'public.statistics'::regclass,'public.scenario_statistics'::regclass,'public.cac_support_effects'::regclass,'public.scenario_library_metadata'::regclass,'public.scenario_fact_copy'::regclass,'public.scenario_bill_links'::regclass,'public.scenario_edition_prices'::regclass,'cms_private.workspaces'::regclass,'cms_private.lineage'::regclass,'cms_private.receipts'::regclass,'cms_private.choice_order'::regclass,to_regclass('source_refresh_private.bindings')];
BEGIN
 PERFORM cms_private.require_staff();
 -- Serialize with edition creation and workspace saves. Fail rather than wait indefinitely.
 PERFORM set_config('lock_timeout','5s',true);
 PERFORM pg_advisory_xact_lock(6310,1115);
 SELECT * INTO w FROM cms_private.workspaces WHERE version_id=p_version FOR UPDATE;
 IF NOT FOUND THEN
  IF NOT EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=p_version) THEN RETURN; END IF;
  RAISE EXCEPTION 'CMS draft required';
 END IF;
 IF w.revision IS DISTINCT FROM p_revision THEN RAISE EXCEPTION 'Draft changed. Reload before deleting.' USING ERRCODE='40001'; END IF;
 PERFORM 1 FROM public.content_versions WHERE version_id=p_version AND cms_managed AND status='draft' AND published_at IS NULL FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Unpublished CMS draft required'; END IF;
 -- Include every referencing table: block concurrent dependency insertion during inspection/deletion.
 FOR x IN SELECT DISTINCT rel FROM (SELECT unnest(owned) rel UNION SELECT conrelid FROM pg_constraint WHERE contype='f' AND confrelid=ANY(owned)) q ORDER BY rel LOOP
  EXECUTE format('LOCK TABLE %s IN SHARE ROW EXCLUSIVE MODE',x.rel::regclass);
 END LOOP;
 FOR x IN SELECT * FROM pg_constraint WHERE contype='f' AND confrelid=ANY(owned) LOOP
  SELECT string_agg(format('c.%I=p.%I',ca.attname,pa.attname),' AND ') INTO join_sql
  FROM unnest(x.conkey,x.confkey) k(ca,pa)
  JOIN pg_attribute ca ON ca.attrelid=x.conrelid AND ca.attnum=k.ca
  JOIN pg_attribute pa ON pa.attrelid=x.confrelid AND pa.attnum=k.pa;
  EXECUTE format('SELECT EXISTS(SELECT 1 FROM %s c JOIN %s p ON %s WHERE p.version_id=$1 %s)',x.conrelid::regclass,x.confrelid::regclass,join_sql,
    CASE WHEN x.conrelid=ANY(owned) THEN 'AND c.version_id IS DISTINCT FROM $1' ELSE '' END) INTO found_ref USING p_version;
  IF found_ref THEN RAISE EXCEPTION 'Draft has external dependencies; nothing was deleted'; END IF;
 END LOOP;
 -- Explicit reverse dependency order; no gameplay cascades are relied on.
 FOREACH t IN ARRAY ARRAY['source_refresh_private.bindings','cms_private.choice_order','cms_private.receipts','cms_private.lineage','public.scenario_bill_links','public.scenario_fact_copy','public.scenario_library_metadata','public.scenario_statistics','public.cac_support_effects','public.choices','public.persona_expenses','public.scenarios','public.personas','public.jobs','public.statistics','public.scenario_edition_prices'] LOOP
  EXECUTE format('DELETE FROM %s WHERE version_id=$1',t) USING p_version;
 END LOOP;
 DELETE FROM cms_private.workspaces WHERE version_id=p_version;
 INSERT INTO cms_private.deleting VALUES(p_version);
 DELETE FROM public.content_versions WHERE version_id=p_version;
 DELETE FROM cms_private.deleting WHERE version_id=p_version;
END $$;

REVOKE ALL ON FUNCTION public.cms_delete_draft(uuid,integer) FROM PUBLIC,anon,authenticated,service_role;

GRANT EXECUTE ON FUNCTION public.cms_delete_draft(uuid,integer) TO authenticated;

-- Reference: 20261117163821_cms_scenario_deletion.sql; final definition (see adaptation audit).

CREATE FUNCTION public.cms_delete_scenario(p_version uuid,p_revision integer,p_request uuid,p_scenario uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE w cms_private.workspaces; receipt cms_private.receipts; payload jsonb:=jsonb_build_array('delete_scenario',p_revision,p_scenario); result jsonb; x record; t oid; predicate text; joins text; blocked boolean; doomed jsonb:='{}'; rows jsonb;
 owned oid[]:=ARRAY['public.scenarios'::regclass,'public.choices'::regclass,'public.scenario_fact_copy'::regclass,'public.scenario_statistics'::regclass,'public.scenario_library_metadata'::regclass,'public.scenario_bill_links'::regclass,'public.cac_support_effects'::regclass,'cms_private.choice_order'::regclass];
BEGIN
 PERFORM cms_private.require_staff();
 PERFORM set_config('lock_timeout','5s',true);
 SELECT * INTO STRICT w FROM cms_private.workspaces WHERE version_id=p_version FOR UPDATE;
 SELECT * INTO receipt FROM cms_private.receipts WHERE version_id=p_version AND request_id=p_request;
 IF FOUND THEN
 IF receipt.actor<>auth.uid() OR receipt.payload<>payload THEN RAISE EXCEPTION 'Request reused with different input'; END IF;
 RETURN receipt.result; END IF;
 IF p_request IS NULL OR p_revision IS DISTINCT FROM w.revision THEN RAISE EXCEPTION 'Draft changed. Reload before deleting.' USING ERRCODE='40001'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=p_version AND cms_managed AND status='draft' AND published_at IS NULL) THEN RAISE EXCEPTION 'Unpublished CMS draft required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.scenarios WHERE scenario_id=p_scenario AND version_id=p_version) THEN RAISE EXCEPTION 'Scenario must belong to draft'; END IF;
 FOR x IN SELECT DISTINCT rel FROM (SELECT unnest(owned) rel UNION SELECT conrelid FROM pg_constraint WHERE contype='f' AND confrelid=ANY(owned)) q ORDER BY rel LOOP
 EXECUTE format('LOCK TABLE %s IN SHARE ROW EXCLUSIVE MODE',x.rel::regclass); END LOOP;
 FOREACH t IN ARRAY owned LOOP
 predicate:=CASE WHEN t=ANY(ARRAY['public.cac_support_effects'::regclass,'cms_private.choice_order'::regclass]) THEN 'r.choice_id IN (SELECT choice_id FROM public.choices WHERE scenario_id=$1 AND version_id=$2)' ELSE 'r.scenario_id=$1' END;
 EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(r)),''[]'') FROM %s r WHERE %s AND r.version_id=$2',t::regclass,predicate) INTO rows USING p_scenario,p_version;
 doomed:=jsonb_set(doomed,ARRAY[t::text],rows);
 END LOOP;
 FOR x IN SELECT * FROM pg_constraint WHERE contype='f' AND confrelid=ANY(owned) LOOP
 SELECT string_agg(format('c.%I=p.%I',ca.attname,pa.attname),' AND ') INTO joins
 FROM unnest(x.conkey,x.confkey) k(ca,pa) JOIN pg_attribute ca ON ca.attrelid=x.conrelid AND ca.attnum=k.ca JOIN pg_attribute pa ON pa.attrelid=x.confrelid AND pa.attnum=k.pa;
 EXECUTE format('SELECT EXISTS(SELECT 1 FROM %s c JOIN %s p ON %s WHERE $1 @> jsonb_build_array(to_jsonb(p)) AND NOT ($2 @> jsonb_build_array(to_jsonb(c))))',x.conrelid::regclass,x.confrelid::regclass,joins)
 INTO blocked USING doomed->x.confrelid::text,coalesce(doomed->x.conrelid::text,'[]');
 IF blocked THEN RAISE EXCEPTION 'Scenario has external dependencies; nothing was deleted'; END IF;
 END LOOP;
 DELETE FROM cms_private.lineage l WHERE version_id=p_version AND ((table_name='scenarios' AND draft_id=p_scenario) OR (table_name='choices' AND draft_id IN(SELECT choice_id FROM public.choices WHERE scenario_id=p_scenario AND version_id=p_version)) OR (table_name='cac_support_effects' AND draft_id IN(SELECT e.support_effect_id FROM public.cac_support_effects e JOIN public.choices c USING(choice_id) WHERE c.scenario_id=p_scenario AND c.version_id=p_version)));
 FOREACH t IN ARRAY ARRAY['cms_private.choice_order'::regclass,'public.cac_support_effects'::regclass,'public.scenario_bill_links'::regclass,'public.scenario_fact_copy'::regclass,'public.scenario_statistics'::regclass,'public.scenario_library_metadata'::regclass,'public.choices'::regclass,'public.scenarios'::regclass] LOOP
 EXECUTE format('DELETE FROM %s r WHERE $1 @> jsonb_build_array(to_jsonb(r))',t::regclass) USING doomed->t::text;
 END LOOP;
 UPDATE cms_private.workspaces SET revision=revision+1,updated_at=now() WHERE version_id=p_version;
 result:=jsonb_build_object('scenario_id',p_scenario,'revision',w.revision+1);
 INSERT INTO cms_private.receipts VALUES(p_version,p_request,auth.uid(),payload,result,now());
 RETURN result;
END $$;

REVOKE ALL ON FUNCTION public.cms_delete_scenario(uuid,integer,uuid,uuid) FROM PUBLIC,anon,authenticated,service_role;

GRANT EXECUTE ON FUNCTION public.cms_delete_scenario(uuid,integer,uuid,uuid) TO authenticated;

-- Reference: 20261117203330_cms_scenario_facts.sql; final definition (see adaptation audit).

CREATE FUNCTION public.cms_save_scenario_content(p_version uuid,p_revision integer,p_request uuid,p_scenario uuid,p_title text,p_description text,p_category uuid,p_persona uuid,p_schedule text,p_day integer,p_choices jsonb,p_facts jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE bundle_payload jsonb:=jsonb_build_array('scenario_content',p_revision,p_scenario,p_title,p_description,p_category,p_persona,p_schedule,p_day,p_choices,p_facts); receipt cms_private.receipts; result jsonb; sid uuid; f jsonb; roles text[]:='{}'; originals text[]:='{}'; role text; original text;
BEGIN
 PERFORM cms_private.require_staff();
 PERFORM 1 FROM cms_private.workspaces WHERE version_id=p_version FOR UPDATE;
 SELECT * INTO receipt FROM cms_private.receipts WHERE version_id=p_version AND request_id=p_request;
 IF FOUND THEN
 IF receipt.actor<>auth.uid() OR receipt.payload<>bundle_payload THEN RAISE EXCEPTION 'Request reused with different input'; END IF;
 RETURN receipt.result; END IF;
 IF jsonb_typeof(p_facts) IS DISTINCT FROM 'array' OR jsonb_array_length(p_facts)>2 THEN RAISE EXCEPTION 'At most one scenario fact per role'; END IF;
 -- Validate identities/allowed fields before any mutation. Evidence and semantic keys
 -- are immutable through this editor; omitted eligibility preserves existing values.
 FOR f IN SELECT value FROM jsonb_array_elements(p_facts) LOOP
 IF jsonb_typeof(f) IS DISTINCT FROM 'object' THEN RAISE EXCEPTION 'Invalid fact'; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_object_keys(f) k WHERE k NOT IN ('original_role','fact_role','display_text','source_url','reporting_period','copy_kind','verified')) THEN RAISE EXCEPTION 'Unsupported fact field or relationship'; END IF;
 role:=f->>'fact_role'; original:=f->>'original_role';
 IF role IS NULL OR role NOT IN ('general','cac') OR role=ANY(roles) THEN RAISE EXCEPTION 'Invalid or duplicate fact role'; END IF;
 roles:=array_append(roles,role);
 IF original IS NOT NULL THEN
 IF original<>role OR NOT EXISTS(SELECT 1 FROM public.scenario_fact_copy WHERE scenario_id=p_scenario AND version_id=p_version AND fact_role=original) THEN RAISE EXCEPTION 'Fact must belong to selected scenario and edition'; END IF;
 originals:=array_append(originals,original);
 END IF;
 IF length(btrim(coalesce(f->>'display_text',''))) NOT BETWEEN 1 AND 20000 OR (f->>'display_text') ~ '[{}]' OR coalesce(f->>'source_url','') !~ '^https://[^[:space:]]+$' OR coalesce(f->>'copy_kind','') NOT IN ('fact','context') THEN RAISE EXCEPTION 'Invalid scenario fact content'; END IF;
 IF f ? 'verified' AND jsonb_typeof(f->'verified') IS DISTINCT FROM 'boolean' THEN RAISE EXCEPTION 'Invalid display eligibility'; END IF;
 IF f ? 'reporting_period' AND jsonb_typeof(f->'reporting_period') NOT IN ('string','null') THEN RAISE EXCEPTION 'Invalid reporting period'; END IF;
 END LOOP;
 result:=public.cms_save_scenario_bundle(p_version,p_revision,p_request,p_scenario,p_title,p_description,p_category,p_persona,p_schedule,p_day,p_choices);
 sid:=(result->>'scenario_id')::uuid;
 DELETE FROM public.scenario_fact_copy WHERE scenario_id=sid AND version_id=p_version AND NOT(fact_role=ANY(originals));
 FOR f IN SELECT value FROM jsonb_array_elements(p_facts) LOOP
 role:=f->>'fact_role'; original:=f->>'original_role';
 IF original IS NULL THEN
 INSERT INTO public.scenario_fact_copy(scenario_id,version_id,fact_role,semantic_key,display_text,source_url,reporting_period,copy_kind,verified)
 VALUES(sid,p_version,role,'cms:'||gen_random_uuid()::text,f->>'display_text',f->>'source_url',f->>'reporting_period',f->>'copy_kind',coalesce((f->>'verified')::boolean,false));
 ELSE
 UPDATE public.scenario_fact_copy SET display_text=f->>'display_text',source_url=f->>'source_url',reporting_period=CASE WHEN f ? 'reporting_period' THEN f->>'reporting_period' ELSE reporting_period END,copy_kind=f->>'copy_kind',verified=CASE WHEN f ? 'verified' THEN (f->>'verified')::boolean ELSE verified END
 WHERE scenario_id=sid AND version_id=p_version AND fact_role=original;
 END IF;
 END LOOP;
 UPDATE cms_private.receipts r SET payload=bundle_payload WHERE r.version_id=p_version AND r.request_id=p_request;
 RETURN result;
END $$;

REVOKE ALL ON FUNCTION public.cms_save_scenario_content(uuid,integer,uuid,uuid,text,text,uuid,uuid,text,integer,jsonb,jsonb) FROM PUBLIC,anon,authenticated,service_role;

GRANT EXECUTE ON FUNCTION public.cms_save_scenario_content(uuid,integer,uuid,uuid,text,text,uuid,uuid,text,integer,jsonb,jsonb) TO authenticated;

-- Reference: 20261118003605_cms_persona_persistence.sql; final definition (see adaptation audit).

CREATE FUNCTION public.cms_save_persona_bundle(
  p_version uuid, p_revision integer, p_request uuid, p_persona uuid,
  p_fields jsonb, p_expenses jsonb
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  w cms_private.workspaces; receipt cms_private.receipts;
  prior public.personas; updated public.personas;
  payload jsonb := jsonb_build_array('persona_bundle', p_revision, p_persona, p_fields, p_expenses);
  pid uuid := p_persona; expense uuid; entry jsonb; field text; dependency record;
  retained uuid[] := '{}'; removed uuid[]; client_keys text[] := '{}';
  mapped jsonb := '[]'; result jsonb; old_expenses jsonb;
  blocked boolean; join_sql text;
BEGIN
  PERFORM cms_private.require_staff();
  PERFORM set_config('lock_timeout', '5s', true);
  SELECT * INTO STRICT w FROM cms_private.workspaces WHERE version_id = p_version FOR UPDATE;
  SELECT * INTO receipt FROM cms_private.receipts WHERE version_id = p_version AND request_id = p_request;
  IF FOUND THEN
    IF receipt.actor <> auth.uid() OR receipt.payload <> payload THEN
      RAISE EXCEPTION 'Request reused with different input';
    END IF;
    RETURN receipt.result;
  END IF;
  IF p_request IS NULL OR p_revision IS DISTINCT FROM w.revision THEN
    RAISE EXCEPTION 'Draft changed. Reload before saving.' USING ERRCODE = '40001';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.content_versions WHERE version_id = p_version
    AND cms_managed AND status = 'draft' AND published_at IS NULL) THEN
    RAISE EXCEPTION 'Editable CMS draft required';
  END IF;
  IF jsonb_typeof(p_fields) IS DISTINCT FROM 'object' THEN RAISE EXCEPTION 'Persona fields required'; END IF;
  IF EXISTS (SELECT 1 FROM jsonb_object_keys(p_fields) k WHERE k NOT IN
    ('name','description','general_starting_balance','has_english_skills','has_computer_skills')) THEN
    RAISE EXCEPTION 'Unsupported persona field';
  END IF;
  IF jsonb_typeof(p_expenses) IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'Explicit expense array required'; END IF;
  IF pid IS NOT NULL THEN
    SELECT * INTO prior FROM public.personas WHERE persona_id = pid AND version_id = p_version FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Persona must belong to this draft'; END IF;
    -- Never edit content which has unexpectedly acquired gameplay references.
    IF EXISTS (SELECT 1 FROM public.playthroughs WHERE persona_id = pid)
      OR EXISTS (SELECT 1 FROM public.group_sessions WHERE selected_persona_id = pid)
      OR EXISTS (SELECT 1 FROM public.group_participants WHERE persona_id = pid)
      OR EXISTS (SELECT 1 FROM public.playthrough_expenses b JOIN public.persona_expenses e USING (expense_id)
        WHERE e.persona_id = pid) THEN RAISE EXCEPTION 'Persona has historical gameplay dependencies'; END IF;
  ELSE
    IF NOT (p_fields ?& ARRAY['name','description','general_starting_balance','has_english_skills','has_computer_skills']) THEN
      RAISE EXCEPTION 'New persona requires details, starting balance and explicit skills';
    END IF;
    prior.weekly_income := 0;
    prior.starting_job_id := NULL;
  END IF;
  FOREACH field IN ARRAY ARRAY['name','description'] LOOP
    IF p_fields ? field THEN
      IF NOT (p_persona IS NOT NULL AND p_fields->field = 'null'::jsonb
        AND to_jsonb(prior)->field = 'null'::jsonb AND field = 'description') THEN
        IF jsonb_typeof(p_fields->field) IS DISTINCT FROM 'string'
          OR length(btrim(p_fields->>field)) = 0 THEN RAISE EXCEPTION 'Persona name and description must be nonblank text'; END IF;
      END IF;
    END IF;
  END LOOP;
  FOREACH field IN ARRAY ARRAY['has_english_skills','has_computer_skills'] LOOP
    IF p_fields ? field AND jsonb_typeof(p_fields->field) IS DISTINCT FROM 'boolean'
      AND NOT (p_persona IS NOT NULL AND p_fields->field = 'null'::jsonb AND to_jsonb(prior)->field = 'null'::jsonb) THEN
      RAISE EXCEPTION 'Explicit boolean skills required';
    END IF;
  END LOOP;
  IF p_fields ? 'general_starting_balance' AND NOT
    (p_persona IS NOT NULL AND p_fields->'general_starting_balance' = 'null'::jsonb AND prior.general_starting_balance IS NULL) THEN
    PERFORM cms_private.persona_money(p_fields->'general_starting_balance');
  END IF;
  updated := jsonb_populate_record(prior, p_fields);
  IF p_fields ? 'name' THEN updated.name := btrim(updated.name); END IF;
  SELECT coalesce(jsonb_agg(to_jsonb(e)), '[]') INTO old_expenses
    FROM public.persona_expenses e WHERE e.persona_id = pid AND e.version_id = p_version;

  -- Validate the full owned list before any mutation. No reparenting or client IDs.
  FOR entry IN SELECT value FROM jsonb_array_elements(p_expenses) LOOP
    IF jsonb_typeof(entry) IS DISTINCT FROM 'object' THEN RAISE EXCEPTION 'Invalid expense'; END IF;
    IF EXISTS (SELECT 1 FROM jsonb_object_keys(entry) k WHERE k NOT IN
      ('expense_id','client_key','name','amount','first_due_day','repeat_interval_days','late_fee_amount')) THEN
      RAISE EXCEPTION 'Unsupported expense field or relationship';
    END IF;
    IF NOT (entry ?& ARRAY['expense_id','name','amount','first_due_day','repeat_interval_days','late_fee_amount']) THEN
      RAISE EXCEPTION 'Complete expense fields required';
    END IF;
    expense := (entry->>'expense_id')::uuid;
    IF expense IS NOT NULL THEN
      IF expense = ANY(retained) OR NOT EXISTS (SELECT 1 FROM public.persona_expenses
        WHERE expense_id = expense AND persona_id = pid AND version_id = p_version) THEN
        RAISE EXCEPTION 'Duplicate expense or expense outside selected persona and edition';
      END IF;
      IF entry ? 'client_key' THEN RAISE EXCEPTION 'Existing expense cannot have a client key'; END IF;
      retained := array_append(retained, expense);
    ELSE
      IF jsonb_typeof(entry->'client_key') IS DISTINCT FROM 'string'
        OR length(btrim(entry->>'client_key')) NOT BETWEEN 1 AND 120
        OR entry->>'client_key' = ANY(client_keys) THEN RAISE EXCEPTION 'Unique new expense client key required'; END IF;
      client_keys := array_append(client_keys, entry->>'client_key');
    END IF;
    IF jsonb_typeof(entry->'name') IS DISTINCT FROM 'string' OR length(btrim(entry->>'name')) = 0 THEN
      RAISE EXCEPTION 'Expense name required'; END IF;
    PERFORM cms_private.persona_money(entry->'amount');
    PERFORM cms_private.persona_money(entry->'late_fee_amount');
    IF jsonb_typeof(entry->'first_due_day') IS DISTINCT FROM 'number'
      OR entry->>'first_due_day' !~ '^[0-9]+$' THEN RAISE EXCEPTION 'Invalid first due day'; END IF;
    IF (entry->>'first_due_day')::numeric NOT BETWEEN 1 AND 32767 THEN RAISE EXCEPTION 'Invalid first due day'; END IF;
    IF entry->'repeat_interval_days' <> 'null'::jsonb THEN
      IF jsonb_typeof(entry->'repeat_interval_days') IS DISTINCT FROM 'number'
        OR entry->>'repeat_interval_days' !~ '^[0-9]+$' THEN RAISE EXCEPTION 'Invalid repeat interval'; END IF;
      IF (entry->>'repeat_interval_days')::numeric NOT BETWEEN 1 AND 32767 THEN RAISE EXCEPTION 'Invalid repeat interval'; END IF;
    END IF;
  END LOOP;

  SELECT coalesce(array_agg(expense_id), '{}') INTO removed FROM public.persona_expenses
    WHERE persona_id = pid AND version_id = p_version AND NOT (expense_id = ANY(retained));
  IF cardinality(removed) > 0 THEN
    -- Freeze all inbound FK writers, including future/unexpected dependencies.
    FOR dependency IN SELECT rel FROM (SELECT 'public.persona_expenses'::regclass::oid rel
      UNION SELECT conrelid FROM pg_constraint WHERE contype = 'f' AND confrelid = 'public.persona_expenses'::regclass) q ORDER BY rel LOOP
      EXECUTE format('LOCK TABLE %s IN SHARE ROW EXCLUSIVE MODE', dependency.rel::regclass);
    END LOOP;
    FOR dependency IN SELECT * FROM pg_constraint WHERE contype = 'f' AND confrelid = 'public.persona_expenses'::regclass LOOP
      SELECT string_agg(format('c.%I = p.%I', ca.attname, pa.attname), ' AND ') INTO join_sql
        FROM unnest(dependency.conkey, dependency.confkey) k(ca,pa)
        JOIN pg_attribute ca ON ca.attrelid = dependency.conrelid AND ca.attnum = k.ca
        JOIN pg_attribute pa ON pa.attrelid = dependency.confrelid AND pa.attnum = k.pa;
      EXECUTE format('SELECT EXISTS (SELECT 1 FROM %s c JOIN public.persona_expenses p ON %s WHERE p.expense_id = ANY($1))', dependency.conrelid::regclass, join_sql)
        INTO blocked USING removed;
      IF blocked THEN RAISE EXCEPTION 'Expense has external dependencies, including possible bill recap links; nothing was removed'; END IF;
    END LOOP;
  END IF;

  IF pid IS NULL THEN
    pid := gen_random_uuid();
    INSERT INTO public.personas(persona_id,version_id,name,description,general_starting_balance,
      weekly_income,starting_job_id,has_english_skills,has_computer_skills)
    VALUES (pid,p_version,updated.name,updated.description,updated.general_starting_balance,
      0,NULL,updated.has_english_skills,updated.has_computer_skills);
  ELSE
    UPDATE public.personas SET name = updated.name, description = updated.description,
      general_starting_balance = updated.general_starting_balance,
      has_english_skills = updated.has_english_skills, has_computer_skills = updated.has_computer_skills
      WHERE persona_id = pid AND version_id = p_version;
  END IF;
  DELETE FROM cms_private.lineage WHERE version_id = p_version AND table_name = 'persona_expenses' AND draft_id = ANY(removed);
  DELETE FROM public.persona_expenses WHERE expense_id = ANY(removed) AND version_id = p_version;
  FOR entry IN SELECT value FROM jsonb_array_elements(p_expenses) LOOP
    expense := (entry->>'expense_id')::uuid;
    IF expense IS NULL THEN
      expense := gen_random_uuid();
      INSERT INTO public.persona_expenses(expense_id,persona_id,version_id,name,amount,first_due_day,repeat_interval_days,late_fee_amount)
      VALUES (expense,pid,p_version,btrim(entry->>'name'),cms_private.persona_money(entry->'amount'),
        (entry->>'first_due_day')::smallint,(entry->>'repeat_interval_days')::smallint,cms_private.persona_money(entry->'late_fee_amount'));
      mapped := mapped || jsonb_build_array(jsonb_build_object('client_key',entry->>'client_key','expense_id',expense));
    ELSE
      UPDATE public.persona_expenses SET name = btrim(entry->>'name'), amount = cms_private.persona_money(entry->'amount'),
        first_due_day = (entry->>'first_due_day')::smallint, repeat_interval_days = (entry->>'repeat_interval_days')::smallint,
        late_fee_amount = cms_private.persona_money(entry->'late_fee_amount') WHERE expense_id = expense AND persona_id = pid AND version_id = p_version
      AND ROW(name,amount,first_due_day,repeat_interval_days,late_fee_amount)
        IS DISTINCT FROM ROW(entry->>'name',cms_private.persona_money(entry->'amount'),
          (entry->>'first_due_day')::smallint,(entry->>'repeat_interval_days')::smallint,
          cms_private.persona_money(entry->'late_fee_amount'));
    END IF;
  END LOOP;
  -- Existing copied collisions may survive an unrelated edit, never a new or
  -- changed schedule. No new days or gameplay selection rules are introduced.
  IF EXISTS (SELECT 1 FROM public.persona_expenses e JOIN public.scenarios s
    ON s.version_id = e.version_id AND s.persona_intent = e.persona_id
    WHERE e.persona_id = pid AND e.version_id = p_version AND s.schedule_type = 'scheduled'
      AND s.default_day BETWEEN 1 AND 30 AND e.first_due_day <= s.default_day
      AND ((e.repeat_interval_days IS NULL AND e.first_due_day = s.default_day)
        OR (e.repeat_interval_days IS NOT NULL AND (s.default_day - e.first_due_day) % e.repeat_interval_days = 0))
      AND NOT EXISTS (SELECT 1 FROM jsonb_populate_recordset(NULL::public.persona_expenses,old_expenses) old
        WHERE old.expense_id = e.expense_id AND old.first_due_day = e.first_due_day
          AND old.repeat_interval_days IS NOT DISTINCT FROM e.repeat_interval_days)) THEN
    RAISE EXCEPTION 'Bill and ordinary scenario schedule collision';
  END IF;
  UPDATE cms_private.workspaces SET revision = revision + 1, updated_at = now() WHERE version_id = p_version;
  result := jsonb_build_object('persona_id',pid,'revision',w.revision + 1,'new_expenses',mapped);
  INSERT INTO cms_private.receipts VALUES (p_version,p_request,auth.uid(),payload,result,now());
  RETURN result;
END $$;

REVOKE ALL ON FUNCTION public.cms_save_persona_bundle(uuid,integer,uuid,uuid,jsonb,jsonb) FROM PUBLIC,anon,authenticated,service_role;

GRANT EXECUTE ON FUNCTION public.cms_save_persona_bundle(uuid,integer,uuid,uuid,jsonb,jsonb) TO authenticated;

-- Reference: 20261118043202_cms_persona_deletion.sql; final definition (see adaptation audit).

CREATE FUNCTION public.cms_delete_persona(p_version uuid,p_revision integer,p_request uuid,p_persona uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  w cms_private.workspaces; receipt cms_private.receipts;
  payload jsonb := jsonb_build_array('delete_persona',p_revision,p_persona);
  owned oid[] := ARRAY['public.personas'::regclass,'public.persona_expenses'::regclass];
  doomed jsonb := '{}'; rows jsonb; x record; t oid; joins text; blocked boolean; result jsonb;
BEGIN
  PERFORM cms_private.require_staff();
  PERFORM set_config('lock_timeout','5s',true);
  SELECT * INTO STRICT w FROM cms_private.workspaces WHERE version_id=p_version FOR UPDATE;
  SELECT * INTO receipt FROM cms_private.receipts WHERE version_id=p_version AND request_id=p_request;
  IF FOUND THEN
    IF receipt.actor<>auth.uid() OR receipt.payload<>payload THEN RAISE EXCEPTION 'Request reused with different input'; END IF;
    RETURN receipt.result;
  END IF;
  IF p_request IS NULL OR p_revision IS DISTINCT FROM w.revision THEN
    RAISE EXCEPTION 'Draft changed. Reload before deleting.' USING ERRCODE='40001';
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=p_version AND cms_managed
    AND status='draft' AND published_at IS NULL) THEN RAISE EXCEPTION 'Unpublished CMS draft required'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.personas WHERE persona_id=p_persona AND version_id=p_version) THEN
    RAISE EXCEPTION 'Persona must belong to this draft'; END IF;
  -- Freeze every inbound FK writer, including newly introduced/cascading dependencies.
  FOR x IN SELECT DISTINCT rel FROM (SELECT unnest(owned) rel UNION SELECT conrelid FROM pg_constraint
    WHERE contype='f' AND confrelid=ANY(owned)) q ORDER BY rel LOOP
    EXECUTE format('LOCK TABLE %s IN SHARE ROW EXCLUSIVE MODE',x.rel::regclass);
  END LOOP;
  IF EXISTS(SELECT 1 FROM public.scenarios WHERE persona_intent=p_persona) THEN
    RAISE EXCEPTION 'Persona still has linked scenarios. Reassign them in Scenario Editor before deleting. Nothing was deleted'; END IF;
  IF EXISTS(SELECT 1 FROM public.scenario_bill_links l JOIN public.persona_expenses e USING(expense_id)
    WHERE e.persona_id=p_persona) THEN
    RAISE EXCEPTION 'Persona has expenses linked to bill recaps. Those references must be resolved before deletion. Nothing was deleted'; END IF;
  FOREACH t IN ARRAY owned LOOP
    EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(r)),''[]'') FROM %s r WHERE persona_id=$1 AND version_id=$2',t::regclass)
      INTO rows USING p_persona,p_version;
    doomed := jsonb_set(doomed,ARRAY[t::text],rows);
  END LOOP;
  FOR x IN SELECT * FROM pg_constraint WHERE contype='f' AND confrelid=ANY(owned) LOOP
    SELECT string_agg(format('c.%I=p.%I',ca.attname,pa.attname),' AND ') INTO joins
      FROM unnest(x.conkey,x.confkey) k(ca,pa)
      JOIN pg_attribute ca ON ca.attrelid=x.conrelid AND ca.attnum=k.ca
      JOIN pg_attribute pa ON pa.attrelid=x.confrelid AND pa.attnum=k.pa;
    EXECUTE format('SELECT EXISTS(SELECT 1 FROM %s c JOIN %s p ON %s WHERE $1 @> jsonb_build_array(to_jsonb(p)) AND NOT($2 @> jsonb_build_array(to_jsonb(c))))',x.conrelid::regclass,x.confrelid::regclass,joins)
      INTO blocked USING doomed->x.confrelid::text,coalesce(doomed->x.conrelid::text,'[]');
    IF blocked THEN RAISE EXCEPTION 'Persona or its expenses have historical or external dependencies. Nothing was deleted'
      USING DETAIL=format('Referencing table: %s',x.conrelid::regclass); END IF;
  END LOOP;
  DELETE FROM cms_private.lineage WHERE version_id=p_version AND
    ((table_name='personas' AND draft_id=p_persona) OR (table_name='persona_expenses' AND draft_id IN
      (SELECT expense_id FROM public.persona_expenses WHERE persona_id=p_persona AND version_id=p_version)));
  DELETE FROM public.persona_expenses WHERE persona_id=p_persona AND version_id=p_version;
  DELETE FROM public.personas WHERE persona_id=p_persona AND version_id=p_version;
  UPDATE cms_private.workspaces SET revision=revision+1,updated_at=now() WHERE version_id=p_version;
  result := jsonb_build_object('persona_id',p_persona,'revision',w.revision+1);
  INSERT INTO cms_private.receipts VALUES(p_version,p_request,auth.uid(),payload,result,now());
  RETURN result;
END $$;

REVOKE ALL ON FUNCTION public.cms_delete_persona(uuid,integer,uuid,uuid) FROM PUBLIC,anon,authenticated,service_role;

GRANT EXECUTE ON FUNCTION public.cms_delete_persona(uuid,integer,uuid,uuid) TO authenticated;

-- Reference: 20261118074410_cms_job_workspace.sql; final definition (see adaptation audit).

CREATE FUNCTION public.cms_save_job(p_version uuid,p_revision integer,p_request uuid,p_job uuid,p_fields jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
 w cms_private.workspaces; receipt cms_private.receipts; previous public.jobs; edited public.jobs;
 jid uuid:=p_job; k text; value jsonb; number_value numeric; result jsonb;
 payload jsonb:=jsonb_build_array('job_save',p_revision,p_job,p_fields);
BEGIN
 PERFORM cms_private.require_staff();
 PERFORM set_config('lock_timeout','5s',true);
 SELECT * INTO STRICT w FROM cms_private.workspaces WHERE version_id=p_version FOR UPDATE;
 SELECT * INTO receipt FROM cms_private.receipts WHERE version_id=p_version AND request_id=p_request;
 IF FOUND THEN
   IF receipt.actor<>auth.uid() OR receipt.payload<>payload THEN RAISE EXCEPTION 'Request reused with different input'; END IF;
   RETURN receipt.result;
 END IF;
 IF p_request IS NULL OR w.revision IS DISTINCT FROM p_revision THEN
   RAISE EXCEPTION 'Draft changed. Reload before saving.' USING ERRCODE='40001'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=p_version AND cms_managed AND status='draft' AND published_at IS NULL)
 THEN RAISE EXCEPTION 'Editable CMS draft required'; END IF;
 IF jsonb_typeof(p_fields) IS DISTINCT FROM 'object' THEN RAISE EXCEPTION 'Job fields required'; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_object_keys(p_fields) key WHERE key NOT IN
 ('soc_code','title','description','area_code','area_name','geography_level','wage_year','median_hourly_wage','hours_per_week',
 'entry_education','related_experience','on_job_training','wage_source_url','requirements_source_url','reviewed_at',
 'is_approved','is_active','needs_english_skills','needs_computer_skills','requirements_notes')) THEN RAISE EXCEPTION 'Unsupported or read-only job field'; END IF;
 IF jid IS NULL THEN
   IF NOT(p_fields ?& ARRAY['soc_code','title','area_code','area_name','geography_level','hours_per_week','wage_source_url']) THEN
     RAISE EXCEPTION 'New jobs require SOC, title, area, geography, hours and wage source'; END IF;
   previous.simulation_requirements:='{}'; previous.is_approved:=false; previous.is_active:=false;
 ELSE
   SELECT * INTO previous FROM public.jobs WHERE job_id=jid AND version_id=p_version FOR UPDATE;
   IF NOT FOUND THEN RAISE EXCEPTION 'Job must belong to this draft'; END IF;
   -- Include non-FK employment receipt/history references in the protection.
   LOCK TABLE public.playthroughs,public.group_sessions,public.group_job_votes IN SHARE ROW EXCLUSIVE MODE;
   IF cms_private.job_history(p_version,jid) THEN RAISE EXCEPTION 'Job has historical gameplay references; no changes were saved'; END IF;
 END IF;
 FOR k,value IN SELECT * FROM jsonb_each(p_fields) LOOP
   IF k IN ('is_approved','is_active','needs_english_skills','needs_computer_skills') THEN
     IF jsonb_typeof(value) IS DISTINCT FROM 'boolean' AND NOT(k IN ('needs_english_skills','needs_computer_skills') AND value='null'::jsonb)
     THEN RAISE EXCEPTION 'Job flags must be boolean, or unconfigured skills'; END IF;
   ELSIF k IN ('median_hourly_wage','hours_per_week') THEN
     IF NOT(k='median_hourly_wage' AND value='null'::jsonb) THEN
       IF jsonb_typeof(value) NOT IN ('number','string') OR (value#>>'{}') !~ '^[0-9]+(\.[0-9]{1,2})?$'
       THEN RAISE EXCEPTION 'Wage and hours must be finite exact nonnegative decimals with at most two places'; END IF;
       number_value:=(value#>>'{}')::numeric;
       IF (k='median_hourly_wage' AND number_value>=100000000) OR (k='hours_per_week' AND (number_value<=0 OR number_value>168))
       THEN RAISE EXCEPTION 'Hourly wage or weekly hours out of range'; END IF;
     END IF;
   ELSIF k='wage_year' THEN
     IF value<>'null'::jsonb AND (jsonb_typeof(value)<>'number' OR (value#>>'{}') !~ '^[0-9]+$') THEN RAISE EXCEPTION 'Wage year must be an integer or empty'; END IF;
   ELSE
     IF jsonb_typeof(value) IS DISTINCT FROM 'string' AND NOT(value='null'::jsonb AND k IN
       ('description','entry_education','related_experience','on_job_training','requirements_source_url','reviewed_at','requirements_notes'))
     THEN RAISE EXCEPTION 'Job text field has invalid type'; END IF;
     IF k IN ('soc_code','title','area_code','area_name','wage_source_url') AND length(btrim(value#>>'{}'))=0
       AND (jid IS NULL OR value IS DISTINCT FROM to_jsonb(previous)->k) THEN RAISE EXCEPTION 'Required job text cannot be blank'; END IF;
   END IF;
 END LOOP;
 edited:=jsonb_populate_record(previous,p_fields-'requirements_notes');
 IF p_fields ? 'requirements_notes' THEN
   edited.simulation_requirements:=CASE WHEN p_fields->'requirements_notes'='null'::jsonb
     THEN previous.simulation_requirements-'notes'
     ELSE jsonb_set(previous.simulation_requirements,'{notes}',p_fields->'requirements_notes') END;
 END IF;
 IF edited.soc_code !~ '^[0-9]{2}-[0-9]{4}$' THEN RAISE EXCEPTION 'SOC must have format NN-NNNN'; END IF;
 IF edited.is_active AND (NOT edited.is_approved OR edited.median_hourly_wage IS NULL OR edited.wage_year IS NULL OR edited.reviewed_at IS NULL)
 THEN RAISE EXCEPTION 'Active jobs require approval, hourly wage, wage year and reviewed date'; END IF;
 -- PostgreSQL owns weekly_gross_income. Never supply or overwrite that column.
 IF jid IS NULL THEN
   jid:=gen_random_uuid();
   INSERT INTO public.jobs(job_id,version_id,soc_code,title,description,area_code,area_name,geography_level,wage_year,median_hourly_wage,hours_per_week,
     entry_education,related_experience,on_job_training,simulation_requirements,wage_source_url,requirements_source_url,reviewed_at,is_approved,is_active,needs_english_skills,needs_computer_skills)
   VALUES(jid,p_version,edited.soc_code,edited.title,edited.description,edited.area_code,edited.area_name,edited.geography_level,edited.wage_year,edited.median_hourly_wage,edited.hours_per_week,
     edited.entry_education,edited.related_experience,edited.on_job_training,edited.simulation_requirements,edited.wage_source_url,edited.requirements_source_url,edited.reviewed_at,edited.is_approved,edited.is_active,edited.needs_english_skills,edited.needs_computer_skills);
 ELSE
   UPDATE public.jobs SET soc_code=edited.soc_code,title=edited.title,description=edited.description,area_code=edited.area_code,area_name=edited.area_name,
     geography_level=edited.geography_level,wage_year=edited.wage_year,median_hourly_wage=edited.median_hourly_wage,hours_per_week=edited.hours_per_week,
     entry_education=edited.entry_education,related_experience=edited.related_experience,on_job_training=edited.on_job_training,
     simulation_requirements=edited.simulation_requirements,wage_source_url=edited.wage_source_url,requirements_source_url=edited.requirements_source_url,
     reviewed_at=edited.reviewed_at,is_approved=edited.is_approved,is_active=edited.is_active,needs_english_skills=edited.needs_english_skills,needs_computer_skills=edited.needs_computer_skills
   WHERE job_id=jid AND version_id=p_version;
 END IF;
 UPDATE cms_private.workspaces SET revision=revision+1,updated_at=now() WHERE version_id=p_version;
 result:=jsonb_build_object('job_id',jid,'revision',w.revision+1);
 INSERT INTO cms_private.receipts VALUES(p_version,p_request,auth.uid(),payload,result,now());
 RETURN result;
END $$;

REVOKE ALL ON FUNCTION public.cms_save_job(uuid,integer,uuid,uuid,jsonb) FROM PUBLIC,anon,authenticated,service_role;

GRANT EXECUTE ON FUNCTION public.cms_save_job(uuid,integer,uuid,uuid,jsonb) TO authenticated;

-- Reference: 20261118074410_cms_job_workspace.sql; final definition (see adaptation audit).

CREATE FUNCTION public.cms_delete_job(p_version uuid,p_revision integer,p_request uuid,p_job uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE w cms_private.workspaces; receipt cms_private.receipts; x record; joins text; blocked boolean; result jsonb;
 payload jsonb:=jsonb_build_array('job_delete',p_revision,p_job);
BEGIN
 PERFORM cms_private.require_staff();
 PERFORM set_config('lock_timeout','5s',true);
 SELECT * INTO STRICT w FROM cms_private.workspaces WHERE version_id=p_version FOR UPDATE;
 SELECT * INTO receipt FROM cms_private.receipts WHERE version_id=p_version AND request_id=p_request;
 IF FOUND THEN
   IF receipt.actor<>auth.uid() OR receipt.payload<>payload THEN RAISE EXCEPTION 'Request reused with different input'; END IF;
   RETURN receipt.result;
 END IF;
 IF p_request IS NULL OR w.revision IS DISTINCT FROM p_revision THEN RAISE EXCEPTION 'Draft changed. Reload before deleting.' USING ERRCODE='40001'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=p_version AND cms_managed AND status='draft' AND published_at IS NULL)
 THEN RAISE EXCEPTION 'Unpublished CMS draft required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.jobs WHERE job_id=p_job AND version_id=p_version) THEN RAISE EXCEPTION 'Job must belong to this draft'; END IF;
 FOR x IN SELECT DISTINCT rel FROM (SELECT 'public.jobs'::regclass::oid rel UNION SELECT conrelid FROM pg_constraint
   WHERE contype='f' AND confrelid='public.jobs'::regclass UNION SELECT 'public.playthroughs'::regclass::oid UNION SELECT 'public.group_sessions'::regclass::oid) q ORDER BY rel LOOP
   EXECUTE format('LOCK TABLE %s IN SHARE ROW EXCLUSIVE MODE',x.rel::regclass);
 END LOOP;
 IF EXISTS(SELECT 1 FROM public.personas WHERE starting_job_id=p_job) THEN
   RAISE EXCEPTION 'A persona references this starting job. Persona assignments are read-only; this job cannot be deleted'; END IF;
 IF cms_private.job_history(p_version,p_job) THEN RAISE EXCEPTION 'Job has historical gameplay references and cannot be deleted'; END IF;
 FOR x IN SELECT * FROM pg_constraint WHERE contype='f' AND confrelid='public.jobs'::regclass LOOP
   SELECT string_agg(format('c.%I=j.%I',ca.attname,pa.attname),' AND ') INTO joins FROM unnest(x.conkey,x.confkey) k(ca,pa)
     JOIN pg_attribute ca ON ca.attrelid=x.conrelid AND ca.attnum=k.ca JOIN pg_attribute pa ON pa.attrelid=x.confrelid AND pa.attnum=k.pa;
   EXECUTE format('SELECT EXISTS(SELECT 1 FROM %s c JOIN public.jobs j ON %s WHERE j.job_id=$1)',x.conrelid::regclass,joins) INTO blocked USING p_job;
   IF blocked THEN RAISE EXCEPTION 'Job has external dependencies; nothing was deleted' USING DETAIL=format('Referencing table: %s',x.conrelid::regclass); END IF;
 END LOOP;
 DELETE FROM cms_private.lineage WHERE version_id=p_version AND table_name='jobs' AND draft_id=p_job;
 DELETE FROM public.jobs WHERE job_id=p_job AND version_id=p_version;
 UPDATE cms_private.workspaces SET revision=revision+1,updated_at=now() WHERE version_id=p_version;
 result:=jsonb_build_object('job_id',p_job,'revision',w.revision+1);
 INSERT INTO cms_private.receipts VALUES(p_version,p_request,auth.uid(),payload,result,now());
 RETURN result;
END $$;

REVOKE ALL ON FUNCTION public.cms_delete_job(uuid,integer,uuid,uuid) FROM PUBLIC,anon,authenticated,service_role;

GRANT EXECUTE ON FUNCTION public.cms_delete_job(uuid,integer,uuid,uuid) TO authenticated;

-- Reference: docs/sql/fix_individual_cms_publication_routing.sql; final definition (see adaptation audit).

CREATE FUNCTION public.cms_publication_preflight(p_version uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE
 w cms_private.workspaces; v public.content_versions; f jsonb:='[]'; heads jsonb; active uuid[]; ordinary uuid[];
 p record; s record; x record; ch record; e record; h integer; route record; lib boolean; pool uuid[]; needed integer; available integer;
 owned text[]:=ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','scenario_statistics','cac_support_effects','scenario_library_metadata','scenario_fact_copy','scenario_bill_links','scenario_edition_prices'];

 t text; pk text; joins text; violations jsonb; rows_count integer; own_pred text; field record; bad boolean;
BEGIN
 PERFORM cms_private.require_staff();
 IF EXISTS(SELECT 1 FROM public.scenario_library_metadata WHERE version_id=p_version AND library_key='D019' AND enabled) THEN
  f:=f||jsonb_build_array(cms_private.publication_finding('REL-CONSTRAINT',jsonb_build_array(jsonb_build_object('version_id',p_version,'library_key','D019')),'D019 is retired. Do not reactivate it in a new publication.','database')); END IF;
 SELECT * INTO STRICT w FROM cms_private.workspaces WHERE version_id=p_version;
 SELECT * INTO STRICT v FROM public.content_versions WHERE version_id=p_version;
 heads:=cms_private.publication_heads();
 FOR x IN SELECT * FROM cms_private.publication_runtime_contract WHERE signature NOT LIKE 'group_private.%' AND (to_regprocedure(signature) IS NULL OR md5(pg_get_functiondef(to_regprocedure(signature))) IS DISTINCT FROM definition_hash) LOOP
  f:=f||jsonb_build_array(cms_private.publication_finding('PUB-MANDATORY-UNPROVEN',jsonb_build_array(to_jsonb(x)),'Gameplay functions changed since this validator was reviewed. Revalidate the contract before publication.','platform'));
 END LOOP;

 SELECT EXISTS(SELECT 1 FROM public.scenario_library_metadata WHERE version_id=p_version) INTO lib;
 SELECT coalesce(array_agg(DISTINCT scenario_id),'{}'::uuid[]) INTO active FROM cms_private.publication_events(p_version);
 SELECT coalesce(array_agg(DISTINCT scenario_id),'{}'::uuid[]) INTO ordinary FROM cms_private.publication_events(p_version) WHERE context='ordinary';
 IF NOT v.cms_managed OR v.status IS DISTINCT FROM 'draft' OR v.published_at IS NOT NULL THEN
  f:=f||jsonb_build_array(cms_private.publication_finding('PUB-STATE',jsonb_build_array(to_jsonb(v)),'This workspace is not an unpublished CMS draft.','database')); END IF;
 IF EXISTS(SELECT 1 FROM public.content_versions WHERE status='published' AND published_at IS NOT NULL AND version_number>=v.version_number)
 OR EXISTS(SELECT 1 FROM public.content_versions WHERE status='published' AND published_at>clock_timestamp()) THEN
  f:=f||jsonb_build_array(cms_private.publication_finding('PUB-ORDER',jsonb_build_array(jsonb_build_object('version_id',p_version,'version_number',v.version_number,'heads',heads)),'The edition has been overtaken, or a future publication timestamp prevents a shared default. Create a fresh draft from the latest canonical published edition.','database')); END IF;
 IF w.source_version::text IS DISTINCT FROM heads->>'individual' THEN
  f:=f||jsonb_build_array(cms_private.publication_finding('PUB-SOURCE-BEHIND',jsonb_build_array(jsonb_build_object('source_version',w.source_version,'current_version',heads->'individual')))); END IF;
 -- Catalogue-backed FK traversal includes owned references not exposed by the editors.
 FOR x IN SELECT c.* FROM pg_constraint c WHERE c.contype='f'
 AND (c.conrelid=ANY(SELECT ('public.'||a)::regclass FROM unnest(owned) a)
  OR c.confrelid=ANY(SELECT ('public.'||a)::regclass FROM unnest(owned||ARRAY['content_versions']) a)) LOOP
  SELECT string_agg(format('c.%I=r.%I',ca.attname,pa.attname),' AND '),string_agg(format('c.%I IS NOT NULL',ca.attname),' AND ')
  INTO joins,own_pred FROM unnest(x.conkey,x.confkey) k(ca,pa)
  JOIN pg_attribute ca ON ca.attrelid=x.conrelid AND ca.attnum=k.ca JOIN pg_attribute pa ON pa.attrelid=x.confrelid AND pa.attnum=k.pa;
  IF x.conrelid=ANY(SELECT ('public.'||a)::regclass FROM unnest(owned) a) THEN
   IF x.confrelid=ANY(SELECT ('public.'||a)::regclass FROM unnest(owned) a) THEN
    EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(c)),''[]''::jsonb) FROM %s c LEFT JOIN %s r ON %s WHERE c.version_id=$1 AND (%s) AND (r.version_id IS DISTINCT FROM $1)',x.conrelid::regclass,x.confrelid::regclass,joins,own_pred) INTO violations USING p_version;
    IF jsonb_array_length(violations)>0 THEN f:=f||jsonb_build_array(cms_private.publication_finding('REL-EDITION',violations,'Owned relationship mismatch: '||x.conname,'database')); END IF;
   END IF;
  ELSIF x.conrelid::regclass::text NOT LIKE 'cms_private.%' AND x.conrelid IS DISTINCT FROM to_regclass('source_refresh_private.bindings') THEN
   -- Any external FK into this edition's content is historical/non-authoring use.
   EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(c)),''[]''::jsonb) FROM %s c JOIN %s r ON %s WHERE r.version_id=$1',x.conrelid::regclass,x.confrelid::regclass,joins) INTO violations USING p_version;
   IF jsonb_array_length(violations)>0 THEN
    f:=f||jsonb_build_array(cms_private.publication_finding('PUB-HISTORY',violations,'External dependency: '||x.conrelid::regclass::text,'database')); END IF;
  END IF;
 END LOOP;
 -- Validate all stored CHECK constraints, respecting real nullable/legacy semantics.
 FOREACH t IN ARRAY owned LOOP
  FOR x IN SELECT conname,pg_get_expr(conbin,conrelid) expression FROM pg_constraint WHERE conrelid=('public.'||t)::regclass AND contype='c' LOOP
   EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(c)),''[]''::jsonb) FROM public.%I c WHERE version_id=$1 AND (%s) IS FALSE',t,x.expression) INTO violations USING p_version;
   IF jsonb_array_length(violations)>0 THEN f:=f||jsonb_build_array(cms_private.publication_finding('REL-CONSTRAINT',violations,t||'.'||x.conname,'database')); END IF;
  END LOOP;
 END LOOP;
 IF NOT EXISTS(SELECT 1 FROM public.personas WHERE version_id=p_version) THEN
  f:=f||jsonb_build_array(cms_private.publication_finding('PER-CATALOG',jsonb_build_array(jsonb_build_object('version_id',p_version)))); END IF;
 FOR p IN SELECT * FROM public.personas WHERE version_id=p_version ORDER BY persona_id LOOP
  IF nullif(btrim(p.name),'') IS NULL OR nullif(btrim(p.description),'') IS NULL OR NOT cms_private.publication_money(p.general_starting_balance) OR p.general_starting_balance<0 THEN
   f:=f||jsonb_build_array(cms_private.publication_finding('PER-DETAILS',jsonb_build_array(to_jsonb(p)))); END IF;
  IF p.starting_job_id IS NOT NULL OR p.weekly_income IS NOT NULL AND p.weekly_income<>0 OR p.has_english_skills IS NULL OR p.has_computer_skills IS NULL THEN
   f:=f||jsonb_build_array(cms_private.publication_finding('PER-EMPLOYMENT',jsonb_build_array(to_jsonb(p)))); END IF;
  FOREACH h IN ARRAY ARRAY[2,3] LOOP
   needed:=0; pool:='{}';
   FOR route IN SELECT * FROM cms_private.publication_route(p_version,p.persona_id,h) LOOP
    -- Sparse optional content reaches the placeholder. Ambiguous scheduled
    -- definitions remain an authoring warning, matching deterministic runtime.
    IF route.scheduled AND cardinality(route.candidates)>1 THEN
     f:=f||jsonb_build_array(cms_private.publication_finding('SCN-SCHEDULE-ALTERNATIVES',jsonb_build_array(jsonb_build_object('persona_id',p.persona_id,'day',route.day,'scenario_ids',route.candidates)))); END IF;
   END LOOP;
   SELECT count(*) INTO rows_count FROM public.scenarios sc JOIN public.scenario_library_metadata m USING(scenario_id,version_id)
    WHERE sc.version_id=p_version AND sc.persona_intent=p.persona_id AND m.library_key='D005' AND m.enabled AND m.engine='ordinary' AND sc.schedule_type='scheduled'
      AND EXISTS(SELECT 1 FROM cms_private.publication_route(p_version,p.persona_id,h) r WHERE sc.scenario_id=ANY(r.candidates));
   IF rows_count=0 AND EXISTS(SELECT 1 FROM public.scenarios sc JOIN public.scenario_library_metadata m USING(scenario_id,version_id) WHERE sc.version_id=p_version AND sc.persona_intent=p.persona_id AND m.library_key='D005') THEN
    f:=f||jsonb_build_array(cms_private.publication_finding('TAX-CONFIGURATION',jsonb_build_array(jsonb_build_object('persona_id',p.persona_id,'hired_day',h,'library_key','D005')),'The authored tax scenario is not reachable on this route. Schedule it if you want it to appear.'));
   ELSIF rows_count>0 THEN
    SELECT count(*) INTO rows_count FROM cms_private.publication_route(p_version,p.persona_id,h) r WHERE r.scheduled AND cardinality(r.candidates)>0
    AND NOT EXISTS(SELECT 1 FROM unnest(r.candidates) sid LEFT JOIN public.scenario_library_metadata m ON m.scenario_id=sid AND m.version_id=p_version WHERE m.library_key IS DISTINCT FROM 'D005');
    IF rows_count<>1 OR EXISTS(SELECT 1 FROM cms_private.publication_route(p_version,p.persona_id,h) r JOIN public.scenario_library_metadata m ON m.scenario_id=ANY(r.candidates) AND m.version_id=p_version WHERE m.library_key='D005' AND (NOT r.scheduled OR EXISTS(SELECT 1 FROM unnest(r.candidates) sid JOIN public.scenario_library_metadata other ON other.scenario_id=sid WHERE other.library_key<>'D005'))) THEN
     f:=f||jsonb_build_array(cms_private.publication_finding('TAX-EXACTLY-ONCE',jsonb_build_array(jsonb_build_object('persona_id',p.persona_id,'hired_day',h)),'The authored tax scenario may be skipped or displaced. Review its schedule if this is unintended.')); END IF;
   END IF;
  END LOOP;

 END LOOP;
 SELECT count(*) INTO rows_count FROM public.jobs WHERE version_id=p_version AND is_active AND is_approved AND needs_english_skills=false AND needs_computer_skills=false;
 IF rows_count<2 THEN f:=f||jsonb_build_array(cms_private.publication_finding('JOB-STARTABLE-CATALOG',jsonb_build_array(jsonb_build_object('version_id',p_version,'eligible_job_count',rows_count)))); END IF;
 FOR x IN SELECT * FROM public.jobs WHERE version_id=p_version ORDER BY job_id LOOP
  IF cms_private.job_history(p_version,x.job_id) THEN
   f:=f||jsonb_build_array(cms_private.publication_finding('PUB-HISTORY',jsonb_build_array(jsonb_build_object('job_id',x.job_id,'title',x.title)),'A job is referenced by historical employment JSON, a run, group or vote.','database')); END IF;
  IF x.is_active AND x.is_approved THEN
   IF nullif(btrim(x.title),'') IS NULL OR nullif(btrim(x.soc_code),'') IS NULL OR nullif(btrim(x.area_name),'') IS NULL OR nullif(btrim(x.wage_source_url),'') IS NULL
    OR x.wage_year IS NULL OR NOT cms_private.publication_money(x.median_hourly_wage) OR NOT cms_private.publication_money(x.weekly_gross_income) OR x.hours_per_week::text IN ('NaN','Infinity','-Infinity')
    OR x.needs_english_skills IS NULL OR x.needs_computer_skills IS NULL THEN
     f:=f||jsonb_build_array(cms_private.publication_finding('JOB-VISIBLE-VALID',jsonb_build_array(to_jsonb(x)))); END IF;

  ELSE f:=f||jsonb_build_array(cms_private.publication_finding('INFO-INACTIVE-JOBS',jsonb_build_array(jsonb_build_object('job_id',x.job_id,'title',x.title)))); END IF;
  IF x.entry_education IS NULL OR x.related_experience IS NULL OR x.on_job_training IS NULL OR jsonb_typeof(x.simulation_requirements->'notes') IS DISTINCT FROM 'string' THEN
   f:=f||jsonb_build_array(cms_private.publication_finding('JOB-OPTIONAL-METADATA',jsonb_build_array(jsonb_build_object('job_id',x.job_id,'title',x.title)))); END IF;
 END LOOP;
 FOR s IN SELECT sc.*,m.engine,m.enabled,m.library_key,m.requires_employment FROM public.scenarios sc LEFT JOIN public.scenario_library_metadata m USING(scenario_id,version_id) WHERE sc.version_id=p_version ORDER BY scenario_id LOOP
  IF s.scenario_id=ANY(ordinary) THEN
   IF nullif(btrim(s.title),'') IS NULL OR nullif(btrim(s.description),'') IS NULL OR s.category_id IS NULL OR s.schedule_type NOT IN ('scheduled','non_scheduled') THEN
    f:=f||jsonb_build_array(cms_private.publication_finding('SCN-PLAYABLE-CONTENT',jsonb_build_array(to_jsonb(s)))); END IF;
   IF NOT EXISTS(SELECT 1 FROM public.choices WHERE scenario_id=s.scenario_id AND version_id=p_version AND NOT requires_cac) THEN
    f:=f||jsonb_build_array(cms_private.publication_finding('SCN-ANSWER-AVAILABLE',jsonb_build_array(to_jsonb(s)),'No ordinary answer is available without CAC support.')); END IF;
  ELSIF NOT s.scenario_id=ANY(active) AND s.enabled IS FALSE AND s.engine='ordinary' THEN
   IF nullif(btrim(s.description),'') IS NULL OR NOT EXISTS(SELECT 1 FROM public.choices WHERE scenario_id=s.scenario_id) OR (SELECT count(*) FROM public.scenario_fact_copy WHERE scenario_id=s.scenario_id)<2 THEN
    f:=f||jsonb_build_array(cms_private.publication_finding('SCN-DORMANT-INCOMPLETE',jsonb_build_array(to_jsonb(s)))); END IF;
  ELSIF NOT s.scenario_id=ANY(active) THEN
   f:=f||jsonb_build_array(cms_private.publication_finding('SCN-UNEXPECTED-EXCLUSION',jsonb_build_array(to_jsonb(s)))); END IF;
  IF s.schedule_type='scheduled' AND (s.default_day IN (2,3) OR s.default_day NOT BETWEEN 1 AND 30) THEN
   f:=f||jsonb_build_array(cms_private.publication_finding('SCN-CONDITIONAL-DAY',jsonb_build_array(to_jsonb(s)))); END IF;
  IF s.scenario_id=ANY(active) THEN
   FOREACH t IN ARRAY ARRAY['general','cac'] LOOP
    IF NOT EXISTS(SELECT 1 FROM public.scenario_fact_copy WHERE scenario_id=s.scenario_id AND version_id=p_version AND fact_role=t) THEN
     f:=f||jsonb_build_array(cms_private.publication_finding('FACT-ACTIVE-ROLES',jsonb_build_array(jsonb_build_object('scenario_id',s.scenario_id,'title',s.title,'fact_role',t)))); END IF;
   END LOOP;
  END IF;
  FOR ch IN SELECT * FROM public.choices WHERE scenario_id=s.scenario_id AND version_id=p_version ORDER BY choice_id LOOP
   IF NOT cms_private.publication_money(ch.balance_change) OR NOT cms_private.publication_money(ch.upfront_cost) OR ch.upfront_cost<0 THEN
    f:=f||jsonb_build_array(cms_private.publication_finding('REL-CONSTRAINT',jsonb_build_array(to_jsonb(ch)),'Choice financial effects must be finite exact currency values; upfront cost cannot be negative.','database')); END IF;
   IF s.scenario_id=ANY(ordinary) AND (nullif(btrim(ch.choice_text),'') IS NULL OR nullif(btrim(ch.response_text),'') IS NULL ) THEN
    f:=f||jsonb_build_array(cms_private.publication_finding('SCN-PLAYABLE-CONTENT',jsonb_build_array(to_jsonb(ch)))); END IF;
   IF EXISTS(SELECT 1 FROM public.cac_support_effects WHERE choice_id=ch.choice_id) THEN
    f:=f||jsonb_build_array(cms_private.publication_finding(CASE WHEN s.scenario_id=ANY(ordinary) THEN 'SCN-UNSUPPORTED-EFFECT' ELSE 'SCN-DORMANT-EFFECT' END,jsonb_build_array(to_jsonb(ch)))); END IF;
   IF ch.next_scenario_id IS NOT NULL THEN
    f:=f||jsonb_build_array(cms_private.publication_finding('INFO-NEXT-METADATA',jsonb_build_array(jsonb_build_object('choice_id',ch.choice_id,'next_scenario_id',ch.next_scenario_id)))); END IF;

  END LOOP;
 END LOOP;
 FOR e IN SELECT * FROM public.persona_expenses WHERE version_id=p_version ORDER BY expense_id LOOP
  IF NOT cms_private.publication_money(e.amount) OR NOT cms_private.publication_money(e.late_fee_amount) OR e.amount<0 OR e.late_fee_amount<0 OR e.first_due_day<1 OR e.repeat_interval_days<1 THEN
   f:=f||jsonb_build_array(cms_private.publication_finding('EXP-DEFINITION',jsonb_build_array(to_jsonb(e)))); END IF;
  IF e.first_due_day>30 THEN f:=f||jsonb_build_array(cms_private.publication_finding('EXP-OUTSIDE-CALENDAR',jsonb_build_array(to_jsonb(e)))); END IF;
  IF NOT EXISTS(SELECT 1 FROM public.scenario_bill_links WHERE expense_id=e.expense_id AND version_id=p_version) THEN
   f:=f||jsonb_build_array(cms_private.publication_finding('EXP-RECAP-MISSING',jsonb_build_array(to_jsonb(e)))); END IF;
  FOR s IN SELECT * FROM public.scenarios WHERE version_id=p_version AND persona_intent=e.persona_id AND schedule_type='scheduled' AND default_day BETWEEN 1 AND 30 AND e.first_due_day<=default_day AND (e.first_due_day=default_day OR (e.repeat_interval_days IS NOT NULL AND (default_day-e.first_due_day)%nullif(e.repeat_interval_days,0)=0)) LOOP
   f:=f||jsonb_build_array(cms_private.publication_finding('EXP-SCENARIO-COLLISION',jsonb_build_array(to_jsonb(e),to_jsonb(s)),NULL,'database'));
  END LOOP;
 END LOOP;
 FOR x IN SELECT * FROM public.scenario_fact_copy WHERE version_id=p_version ORDER BY scenario_id,fact_role LOOP
  IF nullif(btrim(x.display_text),'') IS NULL OR x.display_text ~ '[{}]' OR x.source_url !~ '^https://' OR nullif(btrim(x.semantic_key),'') IS NULL THEN
   f:=f||jsonb_build_array(cms_private.publication_finding('FACT-STORED-VALID',jsonb_build_array(to_jsonb(x)))); END IF;
  IF NOT x.verified THEN f:=f||jsonb_build_array(cms_private.publication_finding('FACT-DISPLAY-INELIGIBLE',jsonb_build_array(to_jsonb(x)))); END IF;
  IF x.reporting_period IS NULL OR x.evidence='{}'::jsonb OR jsonb_typeof(x.evidence)<>'object' THEN
   f:=f||jsonb_build_array(cms_private.publication_finding('FACT-PROVENANCE-LIMITED',jsonb_build_array(jsonb_build_object('scenario_id',x.scenario_id,'fact_role',x.fact_role,'reporting_period',x.reporting_period)))); END IF;
 END LOOP;
 -- Semantic conflicts require a concrete same-persona/hiring-path, distinct-event witness.
 FOR x IN WITH events AS (
  SELECT scenario_id,persona_id,hired_day,context,array_agg(DISTINCT day) days FROM cms_private.publication_events(p_version) GROUP BY scenario_id,persona_id,hired_day,context
 ) SELECT DISTINCT a.persona_id,a.hired_day,a.scenario_id a_id,b.scenario_id b_id,a.context a_context,b.context b_context,fa.semantic_key
 FROM events a JOIN events b ON a.persona_id=b.persona_id AND a.hired_day=b.hired_day
 AND ((a.scenario_id,a.context)<(b.scenario_id,b.context) OR (a.scenario_id=b.scenario_id AND a.context=b.context AND a.context LIKE 'bill:%' AND cardinality(a.days)>1))
 AND EXISTS(SELECT 1 FROM unnest(a.days) da CROSS JOIN unnest(b.days) db WHERE da<>db)
 JOIN public.scenario_fact_copy fa ON fa.scenario_id=a.scenario_id AND fa.version_id=p_version AND fa.fact_role='general' AND fa.verified
 JOIN public.scenario_fact_copy fb ON fb.scenario_id=b.scenario_id AND fb.version_id=p_version AND fb.fact_role='general' AND fb.verified AND fb.semantic_key=fa.semantic_key
 ORDER BY a.persona_id,a.hired_day,a.scenario_id,b.scenario_id,a.context,b.context,fa.semantic_key LIMIT 200 LOOP
  f:=f||jsonb_build_array(cms_private.publication_finding('FACT-GENERAL-CONFLICT',jsonb_build_array(to_jsonb(x)),NULL,CASE WHEN x.a_id=x.b_id THEN 'platform' ELSE 'content' END));
 END LOOP;

 FOR x IN SELECT semantic_key,jsonb_agg(jsonb_build_object('scenario_id',scenario_id,'fact_role',fact_role)) affected FROM public.scenario_fact_copy WHERE version_id=p_version AND fact_role='cac' AND scenario_id=ANY(active) GROUP BY semantic_key HAVING count(*)>1 LOOP
  f:=f||jsonb_build_array(cms_private.publication_finding('FACT-CAC-REUSE',x.affected));
 END LOOP;
 FOR x IN SELECT display_text,jsonb_agg(jsonb_build_object('scenario_id',scenario_id,'fact_role',fact_role,'semantic_key',semantic_key)) affected FROM public.scenario_fact_copy WHERE version_id=p_version AND fact_role='general' AND scenario_id=ANY(active) GROUP BY display_text HAVING count(DISTINCT semantic_key)>1 LOOP
  f:=f||jsonb_build_array(cms_private.publication_finding('FACT-VARIETY-UNCERTAIN',x.affected,'Identical general copy has different declared semantic keys; no automatic equivalence decision was made.'));
 END LOOP;
 f:=f||jsonb_build_array(cms_private.publication_finding('INFO-CONTENT-REACHABILITY',jsonb_build_array(jsonb_build_object('version_id',p_version,'ordinary_scenario_ids',ordinary,'active_scenario_ids',active)),'Reachability covers the saved edition. At most 200 semantic conflict examples are shown; any conflict blocks publication.'));
 f:=f||jsonb_build_array(cms_private.publication_finding('INFO-FACT-DISPLAY',jsonb_build_array(jsonb_build_object('version_id',p_version,'eligible_count',(SELECT count(*) FROM public.scenario_fact_copy WHERE version_id=p_version AND verified)))));
 f:=f||jsonb_build_array(cms_private.publication_finding('INFO-GENERATED-INCOME',coalesce((SELECT jsonb_agg(jsonb_build_object('job_id',job_id,'weekly_gross_income',weekly_gross_income) ORDER BY job_id) FROM public.jobs WHERE version_id=p_version),'[]'::jsonb)));
 f:=f||jsonb_build_array(cms_private.publication_finding('INFO-SHARED-REFERENCES',jsonb_build_array(jsonb_build_object('version_id',p_version,'category_ids',(SELECT jsonb_agg(DISTINCT category_id) FROM public.scenarios WHERE version_id=p_version),'statistic_ids',(SELECT jsonb_agg(statistic_id ORDER BY statistic_id) FROM public.statistics WHERE version_id=p_version)))));
 f:=f||jsonb_build_array(cms_private.publication_finding('INFO-PRESERVATION',jsonb_build_array(jsonb_build_object('version_id',p_version,'source_version',w.source_version,'lineage_count',(SELECT count(*) FROM cms_private.lineage WHERE version_id=p_version)))));
 f:=f||jsonb_build_array(cms_private.publication_finding('INFO-NUMBER-CAPACITY',jsonb_build_array(jsonb_build_object('max_number',(SELECT max(version_number) FROM public.content_versions),'limit',32767))));
 IF EXISTS(SELECT 1 FROM public.scenario_edition_prices WHERE version_id=p_version) THEN
  f:=f||jsonb_build_array(cms_private.publication_finding('INFO-LEGACY-PRICE-DATA',jsonb_build_array(jsonb_build_object('version_id',p_version)))); END IF;
 f:=f||jsonb_build_array(cms_private.publication_finding('INFO-EDITION-SNAPSHOT',jsonb_build_array(jsonb_build_object('version_id',p_version,'revision',w.revision,'heads',heads,'scenario_count',(SELECT count(*) FROM public.scenarios WHERE version_id=p_version)))));
 f:=f||jsonb_build_array(cms_private.publication_finding('PLATFORM-GROUP-DIVERGENCE','[]','Group uses an independent question sequence, job interactions and recap path; these are implementation differences, not a second content contract.','platform'));
 f:=f||jsonb_build_array(cms_private.publication_finding('PLATFORM-FACT-HISTORY','[]',NULL,'platform'));
 -- Stable ordering and deduplication; no query-order or current-time fields in the report.
 SELECT coalesce(jsonb_agg(item ORDER BY item->>'severity',item->>'code',(item->'affected')::text),'[]') INTO f FROM (SELECT DISTINCT value item FROM jsonb_array_elements(f) WHERE value->>'severity' IN ('blocker','warning')) ordered;
 RETURN jsonb_build_object('version_id',p_version,'version_number',v.version_number,'revision',w.revision,'validator','cms-hosted-publication-v1','heads',heads,'findings',f,'can_publish',NOT EXISTS(SELECT 1 FROM jsonb_array_elements(f) finding WHERE finding->>'severity'='blocker'));
END $$;

REVOKE ALL ON FUNCTION public.cms_publication_preflight(uuid) FROM PUBLIC,anon,authenticated,service_role;

GRANT EXECUTE ON FUNCTION public.cms_publication_preflight(uuid) TO authenticated;

-- Reference: 20261118185602_cms_minimum_publication.sql; final definition (see adaptation audit).

CREATE FUNCTION public.cms_publish_draft(p_version uuid,p_revision integer,p_request uuid,p_validator text,p_heads jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE w cms_private.workspaces; v public.content_versions; prior cms_private.publications; report jsonb; result jsonb; instant timestamptz; x record;
 payload jsonb:=jsonb_build_array('publish',p_version,p_revision,p_validator,p_heads);
 owned oid[]:=ARRAY['public.content_versions'::regclass,'public.jobs'::regclass,'public.personas'::regclass,'public.scenarios'::regclass,'public.choices'::regclass,'public.persona_expenses'::regclass,'public.statistics'::regclass,'public.scenario_statistics'::regclass,'public.cac_support_effects'::regclass,'public.scenario_library_metadata'::regclass,'public.scenario_fact_copy'::regclass,'public.scenario_bill_links'::regclass,'public.scenario_edition_prices'::regclass];
BEGIN
 PERFORM cms_private.require_staff();
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'Retry publication in READ COMMITTED' USING ERRCODE='40001'; END IF;
 PERFORM set_config('lock_timeout','5s',true);
 PERFORM pg_advisory_xact_lock(6310,1115);
 SELECT * INTO STRICT w FROM cms_private.workspaces WHERE version_id=p_version FOR UPDATE;
 SELECT * INTO prior FROM cms_private.publications WHERE version_id=p_version OR (actor=auth.uid() AND request_id=p_request);
 IF FOUND THEN
  IF prior.actor IS DISTINCT FROM auth.uid() OR prior.request_id IS DISTINCT FROM p_request OR prior.payload IS DISTINCT FROM payload
  THEN RAISE EXCEPTION 'Publication request reused with different input or actor'; END IF;
  RETURN prior.result;
 END IF;
 IF p_request IS NULL OR p_revision IS DISTINCT FROM w.revision OR p_validator IS DISTINCT FROM 'cms-hosted-publication-v1' OR p_heads IS DISTINCT FROM cms_private.publication_heads() THEN
  RAISE EXCEPTION 'PUB-STALE-REVIEW: saved revision, validator or published edition changed. Run publication review again.' USING ERRCODE='40001'; END IF;
 -- Freeze content and dependency insertion before taking the edition row lock.
 -- This avoids bill-insertion (table then version-share) lock inversion.
 FOR x IN SELECT DISTINCT rel FROM (SELECT unnest(owned) rel UNION SELECT conrelid FROM pg_constraint WHERE contype='f' AND confrelid=ANY(owned)) q ORDER BY rel LOOP
  EXECUTE format('LOCK TABLE %s IN SHARE MODE',x.rel::regclass);
 END LOOP;
 SELECT * INTO STRICT v FROM public.content_versions WHERE version_id=p_version FOR UPDATE;
 IF NOT v.cms_managed OR v.status IS DISTINCT FROM 'draft' OR v.published_at IS NOT NULL THEN RAISE EXCEPTION 'PUB-STATE: unpublished CMS draft required'; END IF;
 report:=public.cms_publication_preflight(p_version);
 IF (report->>'can_publish') IS DISTINCT FROM 'true' THEN
  RAISE EXCEPTION 'Publication blocked. Review the affected content.' USING DETAIL=report::text; END IF;
 INSERT INTO cms_private.publication_permits VALUES(p_version,pg_current_xact_id(),auth.uid(),w.revision,p_request);
 instant:=greatest(clock_timestamp(),(SELECT max(published_at)+interval '1 microsecond' FROM public.content_versions WHERE status='published'));
 UPDATE public.content_versions SET status='published',published_at=instant WHERE version_id=p_version;
 IF cms_private.publication_heads() IS DISTINCT FROM jsonb_build_object('individual',p_version,'group',p_version) THEN
  RAISE EXCEPTION 'PUB-ORDER: selectors would not agree on the new canonical edition'; END IF;
 UPDATE cms_private.workspaces SET revision=revision+1,updated_at=instant WHERE version_id=p_version;
 result:=jsonb_build_object('version_id',p_version,'version_number',v.version_number,'revision',w.revision+1,'published_at',instant,'published_by',auth.uid(),'validator',p_validator);
 INSERT INTO cms_private.publications VALUES(p_version,p_request,auth.uid(),w.revision,p_validator,p_heads,instant,report,payload,result);
 DELETE FROM cms_private.publication_permits WHERE version_id=p_version;
 RETURN result;
END $$;

REVOKE ALL ON FUNCTION public.cms_publish_draft(uuid,integer,uuid,text,jsonb) FROM PUBLIC,anon,authenticated,service_role;

GRANT EXECUTE ON FUNCTION public.cms_publish_draft(uuid,integer,uuid,text,jsonb) TO authenticated;

-- Reference: 20261118131554_cms_atomic_publication.sql; final definition (see adaptation audit).

CREATE FUNCTION public.cms_recover_draft(p_version uuid,p_revision integer,p_source uuid,p_name text,p_request uuid)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE w cms_private.workspaces; receipt cms_private.receipts; created uuid;
 payload jsonb:=jsonb_build_array('recover',p_revision,p_source,p_name);
BEGIN
 PERFORM cms_private.require_staff();
 PERFORM set_config('lock_timeout','5s',true);
 PERFORM pg_advisory_xact_lock(6310,1115);
 SELECT * INTO STRICT w FROM cms_private.workspaces WHERE version_id=p_version FOR UPDATE;
 SELECT * INTO receipt FROM cms_private.receipts WHERE version_id=p_version AND request_id=p_request;
 IF FOUND THEN
  IF receipt.actor IS DISTINCT FROM auth.uid() OR receipt.payload IS DISTINCT FROM payload THEN RAISE EXCEPTION 'Recovery request reused with different input or actor'; END IF;
  RETURN (receipt.result->>'version_id')::uuid;
 END IF;
 IF p_request IS NULL OR w.revision IS DISTINCT FROM p_revision THEN RAISE EXCEPTION 'Draft changed. Review recovery again.' USING ERRCODE='40001'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=p_version AND cms_managed AND status='draft' AND published_at IS NULL) THEN
  RAISE EXCEPTION 'Unpublished CMS draft required'; END IF;
 IF p_source IS NULL OR p_source::text IS DISTINCT FROM cms_private.publication_heads()->>'individual' THEN
  RAISE EXCEPTION 'Latest canonical published source changed. Review recovery again.' USING ERRCODE='40001'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.content_versions d JOIN public.content_versions latest ON latest.version_id=p_source WHERE d.version_id=p_version AND d.version_number<=latest.version_number) THEN
  RAISE EXCEPTION 'This draft is not overtaken. Create a normal new draft if needed.'; END IF;
 created:=public.cms_create_draft(p_source,p_name,p_request);
 INSERT INTO cms_private.receipts VALUES(p_version,p_request,auth.uid(),payload,jsonb_build_object('version_id',created),now());
 RETURN created;
END $$;

REVOKE ALL ON FUNCTION public.cms_recover_draft(uuid,integer,uuid,text,uuid) FROM PUBLIC,anon,authenticated,service_role;

GRANT EXECUTE ON FUNCTION public.cms_recover_draft(uuid,integer,uuid,text,uuid) TO authenticated;

-- Reference: 20261118131554_cms_atomic_publication.sql; final definition (see adaptation audit).

CREATE FUNCTION public.cms_list_publications() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM cms_private.require_staff();
 RETURN coalesce((SELECT jsonb_agg(p.result||jsonb_build_object('name',w.name,'source_version',w.source_version) ORDER BY p.published_at DESC,p.version_id)
 FROM cms_private.publications p JOIN cms_private.workspaces w USING(version_id)),'[]');
END $$;

REVOKE ALL ON FUNCTION public.cms_list_publications() FROM PUBLIC,anon,authenticated,service_role;

GRANT EXECUTE ON FUNCTION public.cms_list_publications() TO authenticated;

-- Observed unchanged runtime identities plus literal corrected-definition predictions.
-- Never capture/bless arbitrary installed bodies. Canonical formatting needs rehearsal.
-- These observations do not supply the missing behavioral/publisher approval.
INSERT INTO cms_private.publication_runtime_contract(signature,definition_hash) VALUES
('group_private.build_bill_calendar(group_sessions,uuid)','83bb6e04a33eaa4065dfd46c6220878a'),
('group_private.configure_host_session(boolean,integer)','b31a7c763561606e58d25338910a3e3e'),
('group_private.control_session(uuid,text)','4caef408b4d74f5185e4edcdf50a89c6'),
('group_private.credit_scheduled_paycheck()','d9c3bc6d8149ac6c0f5f47c4ec29db7a'),
('group_private.open_due_bill()','b04af72551b3a024a87bf6f306c57ad1'),
('group_private.read_session_state(uuid)','92e5e10c5e1afde61b277404e4a39935'),
('group_private.read_session_state_month(uuid)','6a39caddb35a53ad86108fae11c3f8e5'),
('public.capped_bill_schedule(uuid,uuid)','11fd931c3d63e1b291078edfac6bd393'),
('public.edition_clothing_cost(uuid)','5ce84dbf83358208b5774944b871e364'),
('public.get_event_recap_facts(uuid,text)','e1c4fe47b8ee755321d439bddda568de'),
('public.guard_bill_publication()','4abf6c0057b7a83392aa2c99d9619df8'),
('public.guard_scenario_bill_collision()','7c9ec84f0097519ec94978f80750b4b2'),
('public.guard_scenario_edition_prices()','8b8850589d65987d24c0a87d5f440d30'),
('public.initialize_fresh_bill_schedule()','d01a34872abfae7378c5a4bb51a4e75a'),
('public.is_individual_player()','f0290103f16e8f2c1d502d7ff503e9df'),
('public.manage_scheduled_scenario_progression()','a22007c5fcae17ea92de82aab53eadfb'),
('public.submit_employment_action(uuid,uuid,integer,jsonb)','e64799dce4bc37c72771fc2d94ec5253'),
('public.submit_scenario_decision(uuid,uuid,uuid)','600bd77e46b36d084a82240b6ad57b9c'),
('public.valid_employment_document(jsonb)','f2f39b0b259f527b1be7e29f475da6d7');

INSERT INTO cms_private.publication_runtime_contract VALUES('public.individual_scenario_candidates(uuid,uuid,integer,boolean)','0bbcd309b2278b09c94386c01f2ef60a');

INSERT INTO cms_private.publication_runtime_contract VALUES('public.publish_scenario_source_edition(jsonb)','5f4c677a5eb48b0156e69b4b83d501a3');


-- 6. Additive guards only. Existing triggers, policies and grants remain intact.
CREATE TRIGGER cms_version_guard BEFORE INSERT OR UPDATE OR DELETE ON public.content_versions
FOR EACH ROW EXECUTE FUNCTION cms_private.version_guard();
DO $cms_content_guards$
DECLARE t text;
BEGIN
 FOREACH t IN ARRAY ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','scenario_statistics','cac_support_effects','scenario_library_metadata','scenario_fact_copy','scenario_bill_links','scenario_edition_prices'] LOOP
  EXECUTE format('CREATE TRIGGER cms_content_guard BEFORE INSERT OR UPDATE OR DELETE ON public.%I FOR EACH ROW EXECUTE FUNCTION cms_private.content_guard()',t);
 END LOOP;
END $cms_content_guards$;
CREATE TRIGGER publication_audit_immutable BEFORE UPDATE OR DELETE ON cms_private.publications
FOR EACH ROW EXECUTE FUNCTION cms_private.immutable_publication();
CREATE TRIGGER installation_audit_immutable BEFORE UPDATE OR DELETE ON cms_private.installations
FOR EACH ROW EXECUTE FUNCTION cms_private.immutable_publication();


-- Proposed compatibility patch; still unreachable behind the installation gate.
SELECT pg_advisory_xact_lock(6310,1115);

DO $source_compatibility_preconditions$
BEGIN
 IF current_user<>'postgres' OR current_setting('server_version_num')::integer<>170011 THEN
  RAISE EXCEPTION 'SOURCE-COMPAT-TARGET: reviewed postgres/17.11 target required'; END IF;
 IF to_regnamespace('source_refresh_private') IS NOT NULL THEN
  RAISE EXCEPTION 'SOURCE-COMPAT-PARTIAL: existing compatibility state requires reconciliation'; END IF;
 IF to_regclass('cms_private.lineage') IS NULL OR to_regclass('cms_private.workspaces') IS NULL
  OR to_regprocedure('cms_private.publication_heads()') IS NULL THEN
  RAISE EXCEPTION 'SOURCE-COMPAT-CMS: install final CMS definitions in the same transaction first'; END IF;
 IF md5(pg_get_functiondef('public.publish_scenario_source_edition(jsonb)'::regprocedure))
   IS DISTINCT FROM '50aca7c8a1fc0f11ef05891c200d0373'
  OR (SELECT pg_get_userbyid(proowner) FROM pg_proc WHERE oid='public.publish_scenario_source_edition(jsonb)'::regprocedure)<>'postgres'
  OR (SELECT proacl::text FROM pg_proc WHERE oid='public.publish_scenario_source_edition(jsonb)'::regprocedure)
   IS DISTINCT FROM '{postgres=X/postgres,service_role=X/postgres}' THEN
  RAISE EXCEPTION 'SOURCE-COMPAT-PUBLISHER: captured hosted D019 publisher/ACL changed; compare, never overwrite blindly'; END IF;
END $source_compatibility_preconditions$;

CREATE SCHEMA source_refresh_private AUTHORIZATION postgres;

REVOKE ALL ON SCHEMA source_refresh_private FROM PUBLIC,anon,authenticated,service_role;

CREATE TABLE source_refresh_private.receipts (
 request_hash text PRIMARY KEY,
 source_version uuid NOT NULL REFERENCES public.content_versions(version_id),
 result_version uuid NOT NULL REFERENCES public.content_versions(version_id),
 changed boolean NOT NULL,
 operation text NOT NULL,
 catalog jsonb NOT NULL,
 report jsonb NOT NULL,
 committed_at timestamptz NOT NULL DEFAULT clock_timestamp()
);

CREATE UNIQUE INDEX source_refresh_one_parent ON source_refresh_private.receipts(result_version) WHERE changed;

CREATE TABLE source_refresh_private.lineage (
 version_id uuid NOT NULL REFERENCES public.content_versions(version_id),
 table_name text NOT NULL,
 source_id uuid NOT NULL,
 draft_id uuid NOT NULL,
 PRIMARY KEY(version_id,table_name,source_id),
 UNIQUE(version_id,table_name,draft_id)
);

CREATE TABLE source_refresh_private.bindings (
 version_id uuid NOT NULL REFERENCES public.content_versions(version_id),
 binding_id uuid NOT NULL,
 table_name text NOT NULL CHECK(table_name IN('jobs','personas','choices','persona_expenses','scenario_fact_copy','scenario_edition_prices')),
 row_id uuid NOT NULL,
 locator jsonb NOT NULL,
 expected jsonb NOT NULL,
 guard jsonb NOT NULL,
 PRIMARY KEY(version_id,binding_id)
);

CREATE TABLE source_refresh_private.observations (
 binding_id uuid PRIMARY KEY,
 clock jsonb NOT NULL,
 value jsonb NOT NULL,
 overridden boolean NOT NULL DEFAULT false
);

ALTER TABLE source_refresh_private.receipts ENABLE ROW LEVEL SECURITY;

ALTER TABLE source_refresh_private.lineage ENABLE ROW LEVEL SECURITY;

ALTER TABLE source_refresh_private.bindings ENABLE ROW LEVEL SECURITY;

ALTER TABLE source_refresh_private.observations ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON ALL TABLES IN SCHEMA source_refresh_private FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION source_refresh_private.capture(p_row jsonb,p_locator jsonb) RETURNS jsonb
LANGUAGE plpgsql IMMUTABLE SET search_path='' AS $$
DECLARE v jsonb; g jsonb:='{}'; k text:=p_locator->>'kind';
BEGIN
 CASE k
 WHEN 'choice' THEN
  v:=jsonb_build_object('balance_change',p_row->'balance_change','upfront_cost',p_row->'upfront_cost');
  g:=jsonb_build_object('choice_text',p_row->'choice_text','requires_cac',p_row->'requires_cac','has_destination',p_row->>'next_scenario_id' IS NOT NULL);
 WHEN 'tax_choice' THEN
  v:=jsonb_build_object('balance_change',p_row->'balance_change','upfront_cost',p_row->'upfront_cost','response_text',p_row->'response_text');
  g:=jsonb_build_object('choice_text',p_row->'choice_text','requires_cac',p_row->'requires_cac','has_destination',p_row->>'next_scenario_id' IS NOT NULL);
 WHEN 'expense_amount' THEN v:=jsonb_build_object('amount',p_row->'amount'); g:=jsonb_build_object('name',p_row->'name');
 WHEN 'expense_fee' THEN v:=jsonb_build_object('late_fee_amount',p_row->'late_fee_amount'); g:=jsonb_build_object('name',p_row->'name');
 WHEN 'fact' THEN v:=jsonb_build_object('display_text',p_row->'display_text','copy_kind',p_row->'copy_kind','source_url',p_row->'source_url'); g:=jsonb_build_object('semantic_key',p_row->'semantic_key');
 WHEN 'wage' THEN v:=jsonb_build_object('median_hourly_wage',p_row->'median_hourly_wage','wage_year',p_row->'wage_year','wage_source_url',p_row->'wage_source_url'); g:=jsonb_build_object('soc_code',p_row->'soc_code','area_code',p_row->'area_code');
 WHEN 'starting_balance' THEN v:=jsonb_build_object('general_starting_balance',p_row->'general_starting_balance');
 WHEN 'clothing' THEN v:=jsonb_build_object('clothing_cost',p_row->'clothing_cost');
 ELSE RAISE EXCEPTION 'SOURCE-COMPAT-BINDING: unknown slot %',k;
 END CASE;
 RETURN jsonb_build_object('value',v,'guard',g);
END $$;

REVOKE ALL ON FUNCTION source_refresh_private.capture(jsonb,jsonb) FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION source_refresh_private.project(p_catalog jsonb,p_locator jsonb) RETURNS jsonb
LANGUAGE plpgsql IMMUTABLE SET search_path='' AS $$
DECLARE k text:=p_locator->>'kind'; card jsonb; ch jsonb; fact jsonb; wage jsonb;
 v jsonb; keys text[]; key text; clocks jsonb:='{}'; stamp text; amount numeric; fee numeric; refund numeric;
BEGIN
 IF p_locator->>'card'='D019' THEN RAISE EXCEPTION 'SOURCE-COMPAT-D019: retired identifier cannot be bound'; END IF;
 SELECT value INTO card FROM jsonb_array_elements(p_catalog->'cards') WHERE value->>'key'=p_locator->>'card';
 CASE k
 WHEN 'clothing' THEN v:=jsonb_build_object('clothing_cost',(p_catalog->>'clothing')::numeric); keys:=ARRAY['clothing'];
 WHEN 'starting_balance' THEN
  IF NOT (p_catalog->'startingBalances' ? (p_locator->>'household')) THEN RETURN NULL; END IF;
  v:=jsonb_build_object('general_starting_balance',(p_catalog->'startingBalances'->>(p_locator->>'household'))::numeric); keys:=ARRAY['starting-balance'];
 WHEN 'wage' THEN
  SELECT value INTO wage FROM jsonb_array_elements(coalesce(p_catalog->'wages','[]')) WHERE value->>'socCode'=p_locator->>'soc';
  IF wage IS NULL THEN RETURN NULL; END IF;
  IF wage->>'sourceUrl' IS DISTINCT FROM 'https://data.bls.gov/timeseries/OEUM'||lpad(p_locator->>'area',7,'0')||'000000'||replace(p_locator->>'soc','-','')||'08'
   AND NOT coalesce((p_catalog->'freshness'->('wage:'||(p_locator->>'soc'))->>'status'='carried_forward'
    AND wage->>'sourceUrl'=p_locator->>'declared_source_url'),false) THEN
   RAISE EXCEPTION 'SOURCE-COMPAT-WAGE-IDENTITY: provider SOC/area series does not match binding'; END IF;
  v:=jsonb_build_object('median_hourly_wage',(wage->>'hourly')::numeric,'wage_year',(wage->>'year')::integer,'wage_source_url',wage->>'sourceUrl'); keys:=ARRAY['wage:'||(p_locator->>'soc')];
 WHEN 'choice','tax_choice' THEN
  SELECT value INTO ch FROM jsonb_array_elements(card->'choices') WHERE value->>'key'=p_locator->>'choice';
  IF ch IS NULL THEN RETURN NULL; END IF;
  IF k='tax_choice' THEN
   refund:=coalesce((p_catalog->'refunds'->>(p_locator->>'household'))::numeric,(p_catalog->>'taxRefund')::numeric);
   fee:=CASE WHEN ch->>'key'='PAID' THEN (p_catalog->>'taxFee')::numeric ELSE 0 END;
   v:=jsonb_build_object('balance_change',refund-fee,'upfront_cost',fee,'response_text',
    'Your tax credit was $'||to_char(refund,'FM999999990.00')||'. Preparation fee: $'||to_char(fee,'FM999999990.00')||'.');
   keys:=ARRAY['tax:'||(p_locator->>'household'),'tax-fee'];
  ELSE
   v:=jsonb_build_object('balance_change',(ch->>'amount')::numeric,'upfront_cost',(ch->>'upfront_cost')::numeric); keys:=ARRAY[p_locator->>'choice'];
  END IF;
 WHEN 'expense_amount' THEN
  amount:=CASE WHEN p_locator->>'card'='D006' THEN coalesce((p_catalog->'rents'->>(p_locator->>'household'))::numeric,(p_catalog->'provisionalRents'->>(p_locator->>'household'))::numeric) ELSE (card->'bill'->>'amount')::numeric END;
  IF amount IS NULL THEN RETURN NULL; END IF;
  v:=jsonb_build_object('amount',amount); keys:=ARRAY[(p_locator->>'card')||':bill'];
 WHEN 'expense_fee' THEN
  IF card->'bill'->>'fee' IS NULL THEN RETURN NULL; END IF;
  v:=jsonb_build_object('late_fee_amount',(card->'bill'->>'fee')::numeric); keys:=ARRAY[(p_locator->>'card')||':fee'];
 WHEN 'fact' THEN
  SELECT value INTO fact FROM jsonb_array_elements(card->'facts') WHERE value->>'role'='general' AND value->>'semantic_key'=p_locator->>'semantic_key';
  IF fact IS NULL THEN RETURN NULL; END IF;
  v:=jsonb_build_object('display_text',fact->>'text','copy_kind',fact->>'copy_kind','source_url',fact->>'source_url'); keys:=ARRAY['fact:'||(p_locator->>'card')];
 ELSE RAISE EXCEPTION 'SOURCE-COMPAT-BINDING: unknown incoming slot';
 END CASE;
 IF EXISTS(SELECT 1 FROM jsonb_each(v) x WHERE x.value='null'::jsonb) THEN RAISE EXCEPTION 'SOURCE-COMPAT-VALUE: incomplete bound value'; END IF;
 FOR key IN SELECT unnest(keys) LOOP
  stamp:=CASE WHEN k='fact' AND p_catalog->'_source_request'->>'operation'='source-fact-repair'
   THEN p_catalog->'_source_request'->>'checked_at'
   ELSE coalesce(p_catalog->'freshness'->key->>'lastSuccessfulAt',p_catalog->'freshness'->key->>'checkedAt',p_catalog->>'checkedAt') END;
  -- Missing clocks fail closed for changed slots; never substitute server now().
  clocks:=clocks||jsonb_build_object(key,stamp);
 END LOOP;
 IF k='wage' AND ((v->>'median_hourly_wage')::numeric NOT BETWEEN 5 AND 200 OR v->>'wage_source_url' !~ '^https://') THEN RAISE EXCEPTION 'SOURCE-COMPAT-WAGE: invalid provider value'; END IF;
 IF k IN('choice','tax_choice','expense_amount','expense_fee','starting_balance','clothing','wage') AND EXISTS(
  SELECT 1 FROM jsonb_each(v) x WHERE x.key NOT IN('response_text','wage_source_url') AND jsonb_typeof(x.value)<>'number') THEN
  RAISE EXCEPTION 'SOURCE-COMPAT-NUMBER: non-finite or non-numeric provider value'; END IF;
 IF k IN('choice','tax_choice','expense_amount','expense_fee','starting_balance','clothing') AND EXISTS(
  SELECT 1 FROM jsonb_each(v) x WHERE jsonb_typeof(x.value)='number' AND
   (abs((x.value#>>'{}')::numeric)>=10000000000 OR (x.value#>>'{}')::numeric<>round((x.value#>>'{}')::numeric,2))) THEN
  RAISE EXCEPTION 'SOURCE-COMPAT-MONEY: finite exact cents required'; END IF;
 IF k IN('expense_amount','expense_fee','starting_balance','clothing') AND EXISTS(SELECT 1 FROM jsonb_each(v) x WHERE (x.value#>>'{}')::numeric<0) THEN RAISE EXCEPTION 'SOURCE-COMPAT-MONEY: negative amount'; END IF;
 IF k='fact' AND (v->>'display_text' ~ '[{}]' OR nullif(btrim(v->>'display_text'),'') IS NULL OR v->>'copy_kind' NOT IN('fact','context') OR v->>'source_url' !~ '^https://[^[:space:]]+$') THEN RAISE EXCEPTION 'SOURCE-COMPAT-FACT: invalid bound rendering'; END IF;
 RETURN jsonb_build_object('value',v,'clock',clocks);
END $$;

REVOKE ALL ON FUNCTION source_refresh_private.project(jsonb,jsonb) FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION source_refresh_private.ancestors(p_version uuid,p_family text,p_id uuid)
RETURNS TABLE(version_id uuid,row_id uuid,depth integer)
LANGUAGE sql STABLE SET search_path='' AS $$
 WITH RECURSIVE walk(v,id,d,path) AS (
  SELECT p_version,p_id,0,ARRAY[p_version]
  UNION ALL
  SELECT parent.v,CASE WHEN p_family='scenario_edition_prices' THEN parent.v ELSE link.source_id END,w.d+1,w.path||parent.v
  FROM walk w
  JOIN LATERAL (
   SELECT source_version AS v FROM cms_private.workspaces WHERE version_id=w.v
   UNION ALL SELECT source_version FROM source_refresh_private.receipts WHERE result_version=w.v AND changed
  ) parent ON NOT parent.v=ANY(w.path)
  LEFT JOIN LATERAL (
   SELECT source_id FROM cms_private.lineage WHERE version_id=w.v AND table_name=p_family AND draft_id=w.id
   UNION ALL SELECT source_id FROM source_refresh_private.lineage WHERE version_id=w.v AND table_name=p_family AND draft_id=w.id
  ) link ON true
  WHERE p_family='scenario_edition_prices' OR link.source_id IS NOT NULL
 ) SELECT v,id,d FROM walk
$$;

REVOKE ALL ON FUNCTION source_refresh_private.ancestors(uuid,text,uuid) FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION source_refresh_private.choice_positions(p_version uuid)
RETURNS TABLE(choice_id uuid,position integer)
LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT c.choice_id,nearest.position FROM public.choices c
 CROSS JOIN LATERAL (
  SELECT o.position FROM source_refresh_private.ancestors(p_version,'choices',c.choice_id) a
  JOIN cms_private.choice_order o ON o.version_id=a.version_id AND o.choice_id=a.row_id ORDER BY a.depth LIMIT 1
 ) nearest WHERE c.version_id=p_version
$$;

REVOKE ALL ON FUNCTION source_refresh_private.choice_positions(uuid) FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION source_refresh_private.ensure_snapshot(p_version uuid,p_source uuid) RETURNS void
LANGUAGE plpgsql SET search_path='' AS $$
DECLARE seed source_refresh_private.bindings; catalog jsonb; price numeric;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=p_version AND status='draft' AND published_at IS NULL) THEN RAISE EXCEPTION 'SOURCE-COMPAT-SNAPSHOT: new unpublished edition required'; END IF;
 SELECT * INTO STRICT seed FROM source_refresh_private.bindings WHERE locator->>'kind'='clothing' ORDER BY version_id LIMIT 1;
 SELECT p.source_snapshot INTO catalog FROM source_refresh_private.receipts r JOIN public.scenario_edition_prices p ON p.version_id=r.result_version
  JOIN public.content_versions v ON v.version_id=p.version_id WHERE r.changed ORDER BY v.version_number DESC LIMIT 1;
 IF catalog IS NULL THEN SELECT source_snapshot INTO STRICT catalog FROM public.scenario_edition_prices WHERE version_id=seed.version_id; END IF;
 IF EXISTS(SELECT 1 FROM public.scenario_edition_prices WHERE version_id=p_version) THEN
  UPDATE public.scenario_edition_prices SET source_snapshot=catalog WHERE version_id=p_version;
  RETURN;
 END IF;
 price:=public.edition_clothing_cost(p_source);
 INSERT INTO public.scenario_edition_prices VALUES(p_version,price,catalog);
 INSERT INTO source_refresh_private.bindings VALUES(p_version,seed.binding_id,'scenario_edition_prices',p_version,seed.locator,jsonb_build_object('clothing_cost',price),'{}');
END $$;

REVOKE ALL ON FUNCTION source_refresh_private.ensure_snapshot(uuid,uuid) FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION source_refresh_private.resolve_bindings(p_version uuid)
RETURNS TABLE(binding_id uuid,table_name text,row_id uuid,locator jsonb,expected jsonb,guard jsonb)
LANGUAGE plpgsql STABLE SET search_path='' AS $$
DECLARE t text; id_column text; r record;
BEGIN
 FOREACH t IN ARRAY ARRAY['jobs','personas','choices','persona_expenses','scenario_fact_copy','scenario_edition_prices'] LOOP
  id_column:=CASE t WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'scenario_fact_copy' THEN 'scenario_id' ELSE 'version_id' END;
  FOR r IN EXECUTE format('SELECT DISTINCT %I AS id FROM public.%I WHERE version_id=$1 %s',id_column,t,
   CASE WHEN t='scenario_fact_copy' THEN 'AND fact_role=''general''' ELSE '' END) USING p_version LOOP
   RETURN QUERY SELECT DISTINCT ON(b.binding_id) b.binding_id,t,r.id,b.locator,b.expected,b.guard
   FROM source_refresh_private.ancestors(p_version,CASE WHEN t='scenario_fact_copy' THEN 'scenarios' ELSE t END,r.id) a
   JOIN source_refresh_private.bindings b ON b.version_id=a.version_id AND b.table_name=t AND b.row_id=a.row_id
   ORDER BY b.binding_id,a.depth;
  END LOOP;
 END LOOP;
END $$;

REVOKE ALL ON FUNCTION source_refresh_private.resolve_bindings(uuid) FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION source_refresh_private.register_wages(p_version uuid,p_catalog jsonb) RETURNS void
LANGUAGE plpgsql SET search_path='' AS $$
DECLARE r record; locator jsonb; captured jsonb; bid uuid;
BEGIN
 FOR r IN SELECT j.* FROM public.jobs j WHERE version_id=p_version
  AND wage_source_url ~ '^https://(data[.]bls[.]gov|www[.]bls[.]gov|api[.]bls[.]gov)/'
  AND NOT EXISTS(SELECT 1 FROM source_refresh_private.resolve_bindings(p_version) b WHERE b.table_name='jobs' AND b.row_id=j.job_id
   AND b.guard->>'soc_code'=j.soc_code AND b.guard->>'area_code'=j.area_code) LOOP
  locator:=jsonb_build_object('kind','wage','soc',r.soc_code,'area',r.area_code,'declared_source_url',r.wage_source_url);
  IF source_refresh_private.project(p_catalog,locator) IS NULL THEN CONTINUE; END IF;
  captured:=source_refresh_private.capture(to_jsonb(r),locator); bid:=gen_random_uuid();
  INSERT INTO source_refresh_private.bindings VALUES(p_version,bid,'jobs',r.job_id,locator,captured->'value',captured->'guard');
  INSERT INTO source_refresh_private.observations VALUES(bid,'{}',captured->'value',false);
 END LOOP;
END $$;

REVOKE ALL ON FUNCTION source_refresh_private.register_wages(uuid,jsonb) FROM PUBLIC,anon,authenticated,service_role;

DO $source_seed_bindings$
DECLARE v uuid; catalog jsonb; r record; card jsonb; ch jsonb; locator jsonb; candidates jsonb:='[]'; item jsonb; captured jsonb; projected jsonb; kind text; bid uuid;
BEGIN
 SELECT version_id INTO STRICT v FROM public.content_versions WHERE status='published' AND published_at IS NOT NULL ORDER BY version_number DESC LIMIT 1;
 SELECT source_snapshot INTO STRICT catalog FROM public.scenario_edition_prices WHERE version_id=v;
 IF catalog->>'revision' IS DISTINCT FROM 'facts-fixes-20261116' OR jsonb_typeof(catalog->'cards') IS DISTINCT FROM 'array'
  OR EXISTS(SELECT 1 FROM public.scenario_library_metadata WHERE version_id=v AND library_key='D019' AND enabled) THEN RAISE EXCEPTION 'SOURCE-COMPAT-SEED: latest legacy snapshot/D019 retirement not reconciled'; END IF;
 FOR r IN SELECT to_jsonb(c) AS data,c.choice_id AS id,m.library_key,p.name FROM public.choices c JOIN public.scenarios s USING(scenario_id,version_id)
  JOIN public.scenario_library_metadata m USING(scenario_id,version_id) JOIN public.personas p ON p.persona_id=s.persona_intent AND p.version_id=s.version_id
  WHERE c.version_id=v AND m.library_key<>'D019' AND s.scenario_id=md5(v::text||p.persona_id::text||m.library_key)::uuid LOOP
  SELECT value INTO card FROM jsonb_array_elements(catalog->'cards') WHERE value->>'key'=r.library_key;
  FOR ch IN SELECT value FROM jsonb_array_elements(card->'choices') WHERE md5((r.data->>'scenario_id')||(value->>'key'))::uuid=r.id LOOP
   IF r.library_key='D005' AND ch->>'key' NOT IN('PAID','CAC') THEN CONTINUE; END IF;
   locator:=jsonb_build_object('kind',CASE WHEN r.library_key='D005' THEN 'tax_choice' ELSE 'choice' END,'card',r.library_key,'choice',ch->>'key','household',r.name);
   candidates:=candidates||jsonb_build_array(jsonb_build_object('table','choices','id',r.id,'row',r.data,'locator',locator));
  END LOOP;
 END LOOP;
 FOR r IN SELECT to_jsonb(e) AS data,e.expense_id AS id,m.library_key,p.name FROM public.persona_expenses e
  JOIN public.scenario_bill_links l USING(expense_id,version_id) JOIN public.scenario_library_metadata m USING(scenario_id,version_id)
  JOIN public.personas p USING(persona_id,version_id) WHERE e.version_id=v AND m.library_key<>'D019' AND e.expense_id=md5(l.scenario_id::text||'bill')::uuid LOOP
  FOREACH kind IN ARRAY ARRAY['expense_amount','expense_fee'] LOOP
   candidates:=candidates||jsonb_build_array(jsonb_build_object('table','persona_expenses','id',r.id,'row',r.data,'locator',jsonb_build_object('kind',kind,'card',r.library_key,'household',r.name)));
  END LOOP;
 END LOOP;
 FOR r IN SELECT to_jsonb(f) AS data,f.scenario_id AS id,m.library_key FROM public.scenario_fact_copy f JOIN public.scenario_library_metadata m USING(scenario_id,version_id)
  WHERE f.version_id=v AND f.fact_role='general' AND m.library_key<>'D019' AND (f.semantic_key LIKE 'cpi:%' OR f.semantic_key LIKE 'acs:%' OR f.semantic_key LIKE 'eia:%') LOOP
  candidates:=candidates||jsonb_build_array(jsonb_build_object('table','scenario_fact_copy','id',r.id,'row',r.data,'locator',jsonb_build_object('kind','fact','card',r.library_key,'semantic_key',r.data->>'semantic_key')));
 END LOOP;
 FOR r IN SELECT to_jsonb(j) AS data,j.job_id AS id FROM public.jobs j WHERE version_id=v LOOP
  candidates:=candidates||jsonb_build_array(jsonb_build_object('table','jobs','id',r.id,'row',r.data,'locator',jsonb_build_object('kind','wage','soc',r.data->>'soc_code','area',r.data->>'area_code,'declared_source_url',r.data->>'wage_source_url')));
 END LOOP;
 FOR r IN SELECT to_jsonb(p) AS data,p.persona_id AS id,p.name FROM public.personas p WHERE version_id=v AND catalog->'startingBalances' ? name LOOP
  candidates:=candidates||jsonb_build_array(jsonb_build_object('table','personas','id',r.id,'row',r.data,'locator',jsonb_build_object('kind','starting_balance','household',r.name)));
 END LOOP;
 SELECT to_jsonb(p) INTO item FROM public.scenario_edition_prices p WHERE version_id=v;
 candidates:=candidates||jsonb_build_array(jsonb_build_object('table','scenario_edition_prices','id',v,'row',item,'locator',jsonb_build_object('kind','clothing')));
 FOR item IN SELECT value FROM jsonb_array_elements(candidates) LOOP
  captured:=source_refresh_private.capture(item->'row',item->'locator'); projected:=source_refresh_private.project(catalog,item->'locator');
  -- Unreconciled data is a seed blocker, not an excuse to guess/disable a binding.
  IF projected IS NULL OR captured->'value' IS DISTINCT FROM projected->'value' THEN
   RAISE EXCEPTION 'SOURCE-COMPAT-SEED: value mapping requires review for %/%',item->>'table',item->'locator'; END IF;
  bid:=gen_random_uuid();
  INSERT INTO source_refresh_private.bindings VALUES(v,bid,item->>'table',(item->>'id')::uuid,item->'locator',captured->'value',captured->'guard');
  INSERT INTO source_refresh_private.observations VALUES(bid,projected->'clock',projected->'value',false);
 END LOOP;
 IF NOT EXISTS(SELECT 1 FROM source_refresh_private.bindings WHERE locator->>'kind'='clothing') THEN RAISE EXCEPTION 'SOURCE-COMPAT-SEED: no clothing binding'; END IF;
END $source_seed_bindings$;

CREATE OR REPLACE FUNCTION public.publish_scenario_source_edition(p_catalog jsonb) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $source_publisher$
DECLARE source_version uuid; new_version uuid; previous source_refresh_private.receipts; binding record; state source_refresh_private.observations;
 row_data jsonb; captured jsonb; projected jsonb; changes jsonb:='[]'; report jsonb:='[]'; all_bindings jsonb:='[]'; item jsonb; mapped uuid;
 effective_catalog jsonb; source_changed boolean:=false; candidate_card jsonb; prior_card jsonb; cards jsonb; facts jsonb; fact_bindings jsonb:='[]';
 request_hash text; operation text:=coalesce(p_catalog->'_source_request'->>'operation','refresh');
 t text; id_column text; columns_sql text; q text; snapshot jsonb; field record; write_columns text; instant timestamptz; summary text;
 tables text[]:=ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects','scenario_statistics','scenario_library_metadata','scenario_fact_copy','scenario_bill_links','scenario_edition_prices'];
BEGIN
 IF auth.role() IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'Maintenance access required' USING ERRCODE='42501'; END IF;
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'Retry publication in READ COMMITTED' USING ERRCODE='40001'; END IF;
 IF jsonb_typeof(p_catalog) IS DISTINCT FROM 'object' OR jsonb_typeof(p_catalog->'cards') IS DISTINCT FROM 'array'
  OR p_catalog->>'revision' IS DISTINCT FROM 'facts-fixes-20261116' OR operation NOT IN('refresh','census-facts','source-fact-repair')
  OR EXISTS(SELECT 1 FROM jsonb_array_elements(p_catalog->'cards') c WHERE coalesce(c->>'key','') !~ '^D[0-9]{3}$')
  OR EXISTS(SELECT 1 FROM jsonb_array_elements(p_catalog->'cards') c WHERE
   (SELECT count(*) FROM jsonb_array_elements(c->'choices'))<>(SELECT count(DISTINCT ch->>'key') FROM jsonb_array_elements(c->'choices') ch)
   OR (SELECT count(*) FROM jsonb_array_elements(c->'facts'))<>(SELECT count(DISTINCT f->>'role') FROM jsonb_array_elements(c->'facts') f))
  OR (SELECT count(*) FROM jsonb_array_elements(coalesce(p_catalog->'wages','[]')))<>(SELECT count(DISTINCT w->>'socCode') FROM jsonb_array_elements(coalesce(p_catalog->'wages','[]')) w)
  OR (SELECT count(*) FROM jsonb_array_elements(p_catalog->'cards'))<>(SELECT count(DISTINCT c->>'key') FROM jsonb_array_elements(p_catalog->'cards') c) THEN
  RAISE EXCEPTION 'SOURCE-COMPAT-INPUT: unsupported or ambiguous source catalog'; END IF;
 request_hash:=encode(extensions.digest(p_catalog::text,'sha256'),'hex');
 PERFORM pg_advisory_xact_lock(6310,1115);
 SELECT * INTO previous FROM source_refresh_private.receipts WHERE source_refresh_private.receipts.request_hash=publish_scenario_source_edition.request_hash;
 IF FOUND THEN
  IF previous.catalog IS DISTINCT FROM p_catalog THEN RAISE EXCEPTION 'SOURCE-COMPAT-REQUEST: conflicting request hash'; END IF;
  RETURN previous.result_version;
 END IF;
 SELECT version_id INTO STRICT source_version FROM public.content_versions WHERE status='published' AND published_at IS NOT NULL ORDER BY version_number DESC LIMIT 1;
 SELECT source_snapshot INTO STRICT effective_catalog FROM public.scenario_edition_prices WHERE version_id=source_version;
 IF p_catalog#>>'{censusFacts,year}' IS NOT NULL AND effective_catalog#>>'{censusFacts,year}' IS NOT NULL
  AND (p_catalog#>>'{censusFacts,year}')::integer<(effective_catalog#>>'{censusFacts,year}')::integer THEN
  RAISE EXCEPTION 'SOURCE-COMPAT-PERIOD: Census release regressed' USING ERRCODE='40001'; END IF;
 IF cms_private.publication_heads() IS DISTINCT FROM jsonb_build_object('individual',source_version,'group',source_version) THEN RAISE EXCEPTION 'SOURCE-COMPAT-HEADS: existing selectors disagree'; END IF;
 IF EXISTS(SELECT 1 FROM public.scenario_library_metadata WHERE version_id=source_version AND library_key='D019' AND enabled) THEN RAISE EXCEPTION 'SOURCE-COMPAT-D019: canonical edition reintroduced retired content'; END IF;
 PERFORM source_refresh_private.register_wages(source_version,p_catalog);
 FOR binding IN
  WITH active AS MATERIALIZED(SELECT * FROM source_refresh_private.resolve_bindings(source_version)),
  inactive AS (
   SELECT DISTINCT ON(b.binding_id) b.binding_id,b.table_name,NULL::uuid AS row_id,b.locator,b.expected,b.guard
   FROM source_refresh_private.bindings b JOIN public.content_versions v ON v.version_id=b.version_id
   WHERE v.status='published' AND NOT EXISTS(SELECT 1 FROM active a WHERE a.binding_id=b.binding_id)
   ORDER BY b.binding_id,v.version_number DESC
  ) SELECT * FROM active UNION ALL SELECT * FROM inactive
 LOOP
  IF binding.row_id IS NOT NULL THEN all_bindings:=all_bindings||jsonb_build_array(to_jsonb(binding)); END IF;
  IF operation IN('census-facts','source-fact-repair') AND binding.locator->>'kind'<>'fact' THEN CONTINUE; END IF;
  IF operation='census-facts' AND binding.locator->>'semantic_key' NOT LIKE 'acs:%' THEN CONTINUE; END IF;
  IF binding.locator->>'kind'='fact' THEN fact_bindings:=fact_bindings||jsonb_build_array(to_jsonb(binding)); END IF;
  id_column:=CASE binding.table_name WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'scenario_fact_copy' THEN 'scenario_id' ELSE 'version_id' END;
  IF binding.row_id IS NOT NULL THEN
   EXECUTE format('SELECT to_jsonb(r) FROM public.%I r WHERE version_id=$1 AND %I=$2 %s',binding.table_name,id_column,
    CASE WHEN binding.table_name='scenario_fact_copy' THEN 'AND fact_role=''general''' ELSE '' END) INTO STRICT row_data USING source_version,binding.row_id;
   captured:=source_refresh_private.capture(row_data,binding.locator);
  ELSE captured:=jsonb_build_object('value',binding.expected,'guard',binding.guard); END IF;
  SELECT * INTO STRICT state FROM source_refresh_private.observations WHERE binding_id=binding.binding_id;
  IF binding.locator->>'kind'='wage' AND binding.row_id IS NOT NULL AND captured->'guard' IS DISTINCT FROM binding.guard THEN
   UPDATE source_refresh_private.observations SET overridden=true WHERE binding_id=binding.binding_id;
   report:=report||jsonb_build_array(jsonb_build_object('binding',binding.binding_id,'outcome','old_wage_coordinates_retired'));
   CONTINUE;
  END IF;
  IF binding.locator->>'kind'='wage' AND binding.row_id IS NULL AND NOT EXISTS(
   SELECT 1 FROM jsonb_array_elements(coalesce(p_catalog->'wages','[]')) w WHERE w->>'socCode'=binding.locator->>'soc'
    AND (w->>'sourceUrl'='https://data.bls.gov/timeseries/OEUM'||lpad(binding.locator->>'area',7,'0')||'000000'||replace(binding.locator->>'soc','-','')||'08'
     OR w->>'sourceUrl'=binding.locator->>'declared_source_url')) THEN CONTINUE; END IF;
  projected:=source_refresh_private.project(p_catalog,binding.locator);
  IF projected IS NULL THEN
   IF binding.row_id IS NULL AND binding.locator->>'kind'='wage' THEN CONTINUE; END IF;
   IF state.overridden OR captured->'value' IS DISTINCT FROM binding.expected OR captured->'guard' IS DISTINCT FROM binding.guard THEN
    UPDATE source_refresh_private.observations SET overridden=true WHERE binding_id=binding.binding_id;
    report:=report||jsonb_build_array(jsonb_build_object('binding',binding.binding_id,'outcome','authored_override_source_absent'));
    CONTINUE;
   END IF;
   RAISE EXCEPTION 'SOURCE-COMPAT-BINDING-MISSING: bound provider slot absent; fetch a complete compatible catalog';
  END IF;
  -- Reject stale/ambiguous changed inputs atomically; do not save a stale raw
  -- source_snapshot that would poison the worker's next carry-forward baseline.
  -- Census/repair scope is merged into the current financial snapshot below.
  IF projected->'value' IS DISTINCT FROM state.value AND (EXISTS(SELECT 1 FROM jsonb_each(projected->'clock') c WHERE c.value='null'::jsonb)
   OR EXISTS(SELECT 1 FROM jsonb_each(state.clock) c WHERE projected->'clock'->>c.key IS NULL
    OR (projected->'clock'->>c.key)::timestamptz<(c.value#>>'{}')::timestamptz)
   OR (projected->'clock'=state.clock AND projected->'value' IS DISTINCT FROM state.value)
   OR EXISTS(SELECT 1 FROM jsonb_object_keys(projected->'clock') k
    WHERE p_catalog->'freshness'->k->>'observationPeriod' ~ '^[0-9]{4}(-[0-9]{2})?$'
     AND effective_catalog->'freshness'->k->>'observationPeriod' ~ '^[0-9]{4}(-[0-9]{2})?$'
     AND p_catalog->'freshness'->k->>'observationPeriod'<effective_catalog->'freshness'->k->>'observationPeriod')
   OR (binding.locator->>'kind'='wage' AND (projected->'value'->>'wage_year')::integer<(state.value->>'wage_year')::integer)) THEN
   RAISE EXCEPTION 'SOURCE-COMPAT-STALE: source clock/value ordering is ambiguous; fetch current sources again' USING ERRCODE='40001';
  END IF;
  source_changed:=source_changed OR projected->'value' IS DISTINCT FROM state.value;
  FOR field IN SELECT key,value FROM jsonb_each(projected->'clock') LOOP
   IF field.value<>'null'::jsonb AND (state.clock->>field.key IS NULL OR (field.value#>>'{}')::timestamptz>=(state.clock->>field.key)::timestamptz) THEN
    state.clock:=jsonb_set(state.clock,ARRAY[field.key],field.value); END IF;
  END LOOP;
  UPDATE source_refresh_private.observations SET clock=state.clock,value=projected->'value' WHERE binding_id=binding.binding_id;
  IF binding.row_id IS NULL THEN
   report:=report||jsonb_build_array(jsonb_build_object('binding',binding.binding_id,'outcome','source_only_observation'));
   CONTINUE;
  END IF;
  IF state.overridden OR captured->'value' IS DISTINCT FROM binding.expected OR captured->'guard' IS DISTINCT FROM binding.guard THEN
   UPDATE source_refresh_private.observations SET overridden=true WHERE binding_id=binding.binding_id;
   report:=report||jsonb_build_array(jsonb_build_object('binding',binding.binding_id,'outcome','authored_override_preserved'));
   CONTINUE;
  END IF;
  IF projected->'value' IS DISTINCT FROM binding.expected THEN changes:=changes||jsonb_build_array(to_jsonb(binding)||jsonb_build_object('next',projected->'value')); END IF;
 END LOOP;
 IF jsonb_array_length(all_bindings)=0 THEN RAISE EXCEPTION 'SOURCE-COMPAT-ANCESTRY: no reviewed binding ancestry for canonical edition'; END IF;
 IF jsonb_array_length(changes)=0 AND NOT source_changed THEN
  INSERT INTO source_refresh_private.receipts VALUES(request_hash,source_version,source_version,false,operation,p_catalog,report,clock_timestamp());
  RETURN source_version;
 END IF;
 IF operation='refresh' THEN effective_catalog:=p_catalog;
 ELSE
  -- A fact-only request cannot carry stale finances back into the provider
  -- snapshot. Preserve current cards/choices/bills and splice matched facts only.
  cards:='[]';
  FOR prior_card IN SELECT value FROM jsonb_array_elements(effective_catalog->'cards') LOOP
   SELECT value INTO candidate_card FROM jsonb_array_elements(p_catalog->'cards') WHERE value->>'key'=prior_card->>'key';
   facts:='[]';
   FOR item IN SELECT value FROM jsonb_array_elements(prior_card->'facts') LOOP
    IF item->>'role'='general' AND EXISTS(SELECT 1 FROM jsonb_array_elements(fact_bindings) b WHERE b->'locator'->>'card'=prior_card->>'key' AND b->'locator'->>'semantic_key'=item->>'semantic_key') THEN
     SELECT value INTO item FROM jsonb_array_elements(candidate_card->'facts') WHERE value->>'role'='general' AND value->>'semantic_key'=item->>'semantic_key';
    END IF;
    facts:=facts||jsonb_build_array(item);
   END LOOP;
   cards:=cards||jsonb_build_array(prior_card||jsonb_build_object('facts',facts));
  END LOOP;
  effective_catalog:=effective_catalog||jsonb_build_object('cards',cards,'censusFacts',coalesce(p_catalog->'censusFacts',effective_catalog->'censusFacts'));
  FOR item IN SELECT value FROM jsonb_array_elements(fact_bindings) LOOP
   effective_catalog:=jsonb_set(effective_catalog,ARRAY['freshness','fact:'||(item->'locator'->>'card')],coalesce(p_catalog->'freshness'->('fact:'||(item->'locator'->>'card')),'{}'));
  END LOOP;
 END IF;
 new_version:=gen_random_uuid();
 -- Capture all content in one statement; published source rows are never edited.
 SELECT string_agg(format('SELECT %L AS name,coalesce(jsonb_agg(to_jsonb(r)),''[]''::jsonb) AS rows FROM public.%I r WHERE version_id=$1',x,x),' UNION ALL ') INTO q FROM unnest(tables) x;
 EXECUTE 'SELECT jsonb_object_agg(name,rows) FROM ('||q||') s' INTO snapshot USING source_version;
 summary:=coalesce(p_catalog->'_source_request'->>'change_summary','Automatic source updates preserving authored content');
 IF length(summary)>2000 THEN RAISE EXCEPTION 'SOURCE-COMPAT-SUMMARY: too long'; END IF;
 INSERT INTO public.content_versions(version_id,version_number,status,created_by,created_at,published_at,change_summary,cms_managed)
 SELECT new_version,coalesce(max(version_number),0)+1,'draft',NULL,clock_timestamp(),NULL,summary,false FROM public.content_versions;
 FOREACH t IN ARRAY ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects'] LOOP
  id_column:=CASE t WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'scenarios' THEN 'scenario_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'statistics' THEN 'statistic_id' ELSE 'support_effect_id' END;
  INSERT INTO source_refresh_private.lineage SELECT new_version,t,(r->>id_column)::uuid,gen_random_uuid() FROM jsonb_array_elements(snapshot->t) r;
 END LOOP;
 FOREACH t IN ARRAY tables LOOP
  SELECT string_agg(quote_ident(attname),',' ORDER BY attnum) INTO columns_sql FROM pg_attribute WHERE attrelid=('public.'||t)::regclass AND attnum>0 AND NOT attisdropped AND attgenerated='';
  FOR item IN SELECT value FROM jsonb_array_elements(snapshot->t) LOOP
   item:=jsonb_set(item,'{version_id}',to_jsonb(new_version));
   FOR field IN SELECT a.attname AS column_name,rt.relname AS target FROM pg_constraint c JOIN pg_class rt ON rt.oid=c.confrelid
    JOIN pg_attribute a ON a.attrelid=c.conrelid AND a.attnum=c.conkey[1]
    WHERE c.conrelid=('public.'||t)::regclass AND c.contype='f' AND cardinality(c.conkey)=1 AND rt.relname=ANY(ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects'])
    UNION SELECT CASE t WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'scenarios' THEN 'scenario_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'statistics' THEN 'statistic_id' WHEN 'cac_support_effects' THEN 'support_effect_id' END,t
    WHERE t=ANY(ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects']) LOOP
    IF item->>field.column_name IS NOT NULL THEN
     SELECT draft_id INTO STRICT mapped FROM source_refresh_private.lineage WHERE version_id=new_version AND table_name=field.target AND source_id=(item->>field.column_name)::uuid;
     item:=jsonb_set(item,ARRAY[field.column_name],to_jsonb(mapped));
    END IF;
   END LOOP;
   EXECUTE format('INSERT INTO public.%I (%s) SELECT %s FROM jsonb_populate_record(NULL::public.%I,$1)',t,columns_sql,columns_sql,t) USING item;
  END LOOP;
 END LOOP;
 FOR item IN SELECT value FROM jsonb_array_elements(changes) LOOP
  t:=item->>'table_name';
  IF t='scenario_edition_prices' THEN mapped:=new_version;
  ELSE SELECT draft_id INTO STRICT mapped FROM source_refresh_private.lineage WHERE version_id=new_version AND table_name=CASE WHEN t='scenario_fact_copy' THEN 'scenarios' ELSE t END AND source_id=(item->>'row_id')::uuid; END IF;
  id_column:=CASE t WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'scenario_fact_copy' THEN 'scenario_id' ELSE 'version_id' END;
  SELECT string_agg(format('%I=(jsonb_populate_record(NULL::public.%I,$3)).%I',key,t,key),',') INTO write_columns FROM jsonb_object_keys(item->'next') key;
  EXECUTE format('UPDATE public.%I SET %s WHERE version_id=$1 AND %I=$2 %s',t,write_columns,id_column,CASE WHEN t='scenario_fact_copy' THEN 'AND fact_role=''general''' ELSE '' END) USING new_version,mapped,item->'next';
 END LOOP;
 -- Observation snapshot stays a provider catalog for legacy workers, not an
 -- alternative authored-content catalog. Never render scenarios back from it.
 UPDATE public.scenario_edition_prices SET source_snapshot=effective_catalog WHERE version_id=new_version;
 FOR item IN SELECT value FROM jsonb_array_elements(all_bindings) LOOP
  t:=item->>'table_name';
  IF t='scenario_edition_prices' THEN mapped:=new_version;
  ELSE SELECT draft_id INTO STRICT mapped FROM source_refresh_private.lineage WHERE version_id=new_version AND table_name=CASE WHEN t='scenario_fact_copy' THEN 'scenarios' ELSE t END AND source_id=(item->>'row_id')::uuid; END IF;
  id_column:=CASE t WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'scenario_fact_copy' THEN 'scenario_id' ELSE 'version_id' END;
  EXECUTE format('SELECT to_jsonb(r) FROM public.%I r WHERE version_id=$1 AND %I=$2 %s',t,id_column,CASE WHEN t='scenario_fact_copy' THEN 'AND fact_role=''general''' ELSE '' END) INTO STRICT row_data USING new_version,mapped;
  captured:=source_refresh_private.capture(row_data,item->'locator');
  INSERT INTO source_refresh_private.bindings VALUES(new_version,(item->>'binding_id')::uuid,t,mapped,item->'locator',captured->'value',captured->'guard');
 END LOOP;
 -- No four-persona/card-count requirement. The source already passed its own
 -- publication contract; copy its structure and enforce the installed database
 -- constraints on typed source changes. Do not impersonate staff/use CMS permits.
 instant:=greatest(clock_timestamp(),(SELECT max(published_at)+interval '1 microsecond' FROM public.content_versions WHERE status='published'));
 UPDATE public.content_versions SET status='published',published_at=instant WHERE version_id=new_version;
 IF cms_private.publication_heads() IS DISTINCT FROM jsonb_build_object('individual',new_version,'group',new_version) THEN RAISE EXCEPTION 'SOURCE-COMPAT-HEADS: publication selectors disagree'; END IF;
 INSERT INTO source_refresh_private.receipts VALUES(request_hash,source_version,new_version,true,operation,p_catalog,jsonb_build_object('changes',changes,'retained',report),clock_timestamp());
 RETURN new_version;
END $source_publisher$;

DO $source_publisher_acl$
BEGIN
 IF (SELECT pg_get_userbyid(proowner) FROM pg_proc WHERE oid='public.publish_scenario_source_edition(jsonb)'::regprocedure)<>'postgres'
  OR (SELECT proacl::text FROM pg_proc WHERE oid='public.publish_scenario_source_edition(jsonb)'::regprocedure)
    IS DISTINCT FROM '{postgres=X/postgres,service_role=X/postgres}' THEN RAISE EXCEPTION 'SOURCE-COMPAT-ACL: unexpected publisher ownership/permission'; END IF;
END $source_publisher_acl$;

CREATE FUNCTION source_refresh_private.freeze_published_version() RETURNS trigger
LANGUAGE plpgsql SET search_path='' AS $$
BEGIN
 IF OLD.status='published' AND OLD.published_at IS NOT NULL THEN
  IF TG_OP='DELETE' OR to_jsonb(NEW) IS DISTINCT FROM to_jsonb(OLD) THEN RAISE EXCEPTION 'Published edition metadata is immutable; provide summary before publication'; END IF;
 END IF;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF; RETURN NEW;
END $$;

REVOKE ALL ON FUNCTION source_refresh_private.freeze_published_version() FROM PUBLIC,anon,authenticated,service_role;

CREATE TRIGGER source_refresh_freeze_version BEFORE UPDATE OR DELETE ON public.content_versions
FOR EACH ROW EXECUTE FUNCTION source_refresh_private.freeze_published_version();

CREATE TRIGGER source_refresh_receipt_immutable BEFORE UPDATE OR DELETE ON source_refresh_private.receipts
FOR EACH ROW EXECUTE FUNCTION cms_private.immutable_publication();


-- 7. Verify before COMMIT. This routine never submits a CMS or gameplay action.
CREATE FUNCTION cms_private.verify_installation() RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE entry record; installed cms_private.installations; observed jsonb; t text;
BEGIN
 SELECT * INTO STRICT installed FROM cms_private.installations WHERE installation_id='cms-hosted-install-v1';
 FOR entry IN SELECT p.oid,p.proname,p.proowner,n.nspname FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname IN('cms_private','source_refresh_private') OR (n.nspname='public' AND (p.proname LIKE 'cms_%' OR p.proname='individual_scenario_candidates')) LOOP
  IF pg_get_userbyid(entry.proowner)<>'postgres' OR has_function_privilege('anon',entry.oid,'EXECUTE')
    OR has_function_privilege('service_role',entry.oid,'EXECUTE')
    OR has_function_privilege('authenticated',entry.oid,'EXECUTE') IS DISTINCT FROM (entry.nspname='public' AND entry.proname LIKE 'cms_%') THEN
   RAISE EXCEPTION 'CMS-VERIFY-FUNCTION-ACCESS: %',entry.oid::regprocedure; END IF;
 END LOOP;
 FOR entry IN SELECT c.oid,c.relowner,c.relrowsecurity FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
  WHERE n.nspname IN('cms_private','source_refresh_private') AND c.relkind='r' LOOP
  IF pg_get_userbyid(entry.relowner)<>'postgres' OR NOT entry.relrowsecurity
   OR has_table_privilege('anon',entry.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')
   OR has_table_privilege('authenticated',entry.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')
   OR has_table_privilege('service_role',entry.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'CMS-VERIFY-TABLE-ACCESS: %',entry.oid::regclass; END IF;
 END LOOP;
 IF has_schema_privilege('anon','cms_private','USAGE') OR has_schema_privilege('authenticated','cms_private','USAGE')
  OR has_schema_privilege('service_role','cms_private','USAGE')
  OR has_schema_privilege('anon','source_refresh_private','USAGE') OR has_schema_privilege('authenticated','source_refresh_private','USAGE')
  OR has_schema_privilege('service_role','source_refresh_private','USAGE') OR EXISTS(SELECT 1 FROM pg_policies WHERE schemaname IN('cms_private','source_refresh_private')) THEN
  RAISE EXCEPTION 'CMS-VERIFY-PRIVATE-SCHEMA: unexpected access or policy'; END IF;
 IF EXISTS(SELECT 1 FROM cms_private.publication_permits) OR EXISTS(SELECT 1 FROM cms_private.deleting) THEN
  RAISE EXCEPTION 'CMS-VERIFY-CAPABILITY: transient authorization rows are not empty'; END IF;
 IF EXISTS(SELECT 1 FROM cms_private.publication_runtime_contract WHERE to_regprocedure(signature) IS NULL
  OR md5(pg_get_functiondef(to_regprocedure(signature))) IS DISTINCT FROM definition_hash) THEN
  RAISE EXCEPTION 'CMS-VERIFY-RUNTIME: pinned runtime differs'; END IF;
 FOR entry IN SELECT key,value FROM jsonb_each(installed.installed_definitions) LOOP
  IF to_regprocedure(entry.key) IS NULL OR md5(pg_get_functiondef(to_regprocedure(entry.key))) IS DISTINCT FROM entry.value#>>'{}' THEN
   RAISE EXCEPTION 'CMS-VERIFY-DEFINITION: new routine drift for %',entry.key; END IF;
 END LOOP;
 IF (SELECT count(*) FROM pg_trigger WHERE tgname='cms_content_guard' AND NOT tgisinternal AND tgenabled='O')<>12
  OR NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='public.content_versions'::regclass AND tgname='cms_version_guard' AND tgenabled='O')
  OR NOT EXISTS(SELECT 1 FROM pg_index WHERE indexrelid='public.content_versions_number_unique'::regclass AND indisunique AND indisvalid) THEN
  RAISE EXCEPTION 'CMS-VERIFY-GUARDS: guard or unique allocator index missing'; END IF;
 FOREACH t IN ARRAY ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','scenario_statistics','cac_support_effects','scenario_library_metadata','scenario_fact_copy','scenario_bill_links','scenario_edition_prices'] LOOP
  IF NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid=to_regclass('public.'||t) AND tgname='cms_content_guard'
   AND tgfoid='cms_private.content_guard()'::regprocedure AND tgenabled='O') THEN
   RAISE EXCEPTION 'CMS-VERIFY-GUARDS: incorrect content guard for %',t; END IF;
 END LOOP;
 IF (SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='cms_private' AND c.relkind='r')<>9
  OR (SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='source_refresh_private' AND c.relkind='r')<>4
  OR EXISTS(SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid=c.connamespace WHERE n.nspname='cms_private' AND NOT convalidated)
  OR NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='cms_private.publications'::regclass AND tgname='publication_audit_immutable' AND tgenabled='O'
    AND tgfoid='cms_private.immutable_publication()'::regprocedure)
  OR NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='cms_private.installations'::regclass AND tgname='installation_audit_immutable' AND tgenabled='O'
    AND tgfoid='cms_private.immutable_publication()'::regprocedure)
  OR NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='public.content_versions'::regclass AND tgname='source_refresh_freeze_version' AND tgenabled='O'
    AND tgfoid='source_refresh_private.freeze_published_version()'::regprocedure)
  OR NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='source_refresh_private.receipts'::regclass AND tgname='source_refresh_receipt_immutable' AND tgenabled='O'
    AND tgfoid='cms_private.immutable_publication()'::regprocedure) THEN
  RAISE EXCEPTION 'CMS-VERIFY-STRUCTURE: table, constraint or immutable audit guard mismatch'; END IF;
 observed:=cms_private.installation_snapshot();
 RETURN jsonb_build_object('installation',installed.installation_id,'runtime_hashes_match',true,
  'preservation_matches_install_time',observed=installed.preservation_snapshot,
  'note','Later gameplay/refresh writes can legitimately change this snapshot. Investigate differences; do not overwrite data. Allocation/publication behavior needs isolated tests.');
END $$;
REVOKE ALL ON FUNCTION cms_private.verify_installation() FROM PUBLIC,anon,authenticated,service_role;

DO $cms_verify_before_commit$
DECLARE before_state jsonb:=current_setting('cac.cms_installation_before')::jsonb; after_state jsonb; comparable jsonb; definitions jsonb; report jsonb;
BEGIN
 after_state:=cms_private.installation_snapshot();
 IF md5(pg_get_functiondef('public.publish_scenario_source_edition(jsonb)'::regprocedure)) IS DISTINCT FROM '5f4c677a5eb48b0156e69b4b83d501a3' THEN
  RAISE EXCEPTION 'CMS-INSTALL-PUBLISHER: exact proposed replacement does not match'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='public.content_versions'::regclass AND tgname='source_refresh_freeze_version'
  AND tgfoid='source_refresh_private.freeze_published_version()'::regprocedure AND tgenabled='O') THEN
  RAISE EXCEPTION 'CMS-INSTALL-PUBLISHER: immutable publication guard missing'; END IF;
 comparable:=jsonb_set(after_state,ARRAY['routines','public.publish_scenario_source_edition(jsonb)','hash'],before_state#>ARRAY['routines','public.publish_scenario_source_edition(jsonb)','hash']);
 IF md5(pg_get_functiondef('public.manage_scheduled_scenario_progression()'::regprocedure)) IS DISTINCT FROM 'a22007c5fcae17ea92de82aab53eadfb'
 OR md5(pg_get_functiondef('public.individual_scenario_candidates(uuid,uuid,integer,boolean)'::regprocedure)) IS DISTINCT FROM '0bbcd309b2278b09c94386c01f2ef60a' THEN
  RAISE EXCEPTION 'CMS-INSTALL-ROUTING: committed correction definition mismatch'; END IF;
 comparable:=jsonb_set(comparable,ARRAY['routines','public.manage_scheduled_scenario_progression()','hash'],before_state#>ARRAY['routines','public.manage_scheduled_scenario_progression()','hash']);
 -- Only the new helper is absent from the pre-install public-routine inventory.
 comparable:=comparable #- ARRAY['routines','public.individual_scenario_candidates(uuid,uuid,integer,boolean)'];
 comparable:=jsonb_set(comparable,'{triggers}',(SELECT jsonb_agg(value ORDER BY ord) FROM jsonb_array_elements(comparable->'triggers') WITH ORDINALITY a(value,ord) WHERE value->>'name'<>'source_refresh_freeze_version'));
 IF comparable IS DISTINCT FROM before_state THEN
  RAISE EXCEPTION 'CMS-INSTALL-PRESERVATION: existing rows, functions, ACLs, policies, triggers, or schedules changed; transaction aborted'; END IF;
 SELECT jsonb_object_agg(CASE WHEN n.nspname='public' THEN 'public.'||p.oid::regprocedure::text ELSE p.oid::regprocedure::text END,md5(pg_get_functiondef(p.oid))) INTO definitions
 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
 WHERE n.nspname IN('cms_private','source_refresh_private') OR (n.nspname='public' AND (p.proname LIKE 'cms_%' OR p.proname='individual_scenario_candidates'));
 INSERT INTO cms_private.installations VALUES('cms-hosted-install-v1',clock_timestamp(),current_user,
  'uucneyuspeqpygiucfvr',after_state,before_state,
  jsonb_build_object('publisher_before','50aca7c8a1fc0f11ef05891c200d0373','publisher_after','5f4c677a5eb48b0156e69b4b83d501a3','routing_before','045c1c74b6d3cd9633129fd3f5f2821e','routing_after','a22007c5fcae17ea92de82aab53eadfb','eligibility_helper','0bbcd309b2278b09c94386c01f2ef60a','new_publication_guard','source_refresh_freeze_version'),definitions,'installed');
 report:=cms_private.verify_installation();
 IF (report->>'preservation_matches_install_time')::boolean IS NOT TRUE THEN
  RAISE EXCEPTION 'CMS-INSTALL-PRESERVATION: final check failed'; END IF;
 IF EXISTS(SELECT 1 FROM public.content_versions WHERE cms_managed)
  OR EXISTS(SELECT 1 FROM cms_private.workspaces) OR EXISTS(SELECT 1 FROM cms_private.publications) THEN
  RAISE EXCEPTION 'CMS-INSTALL-PUBLICATION: installation must not create drafts or publications'; END IF;
END $cms_verify_before_commit$;
NOTIFY pgrst,'reload schema';
COMMIT;

-- Owner-only post-install SQL. These SELECTs are reached only after a successful
-- future approved installation. No CMS/publication/gameplay write is invoked.
SELECT installation_id,installed_at,discovery_project,status FROM cms_private.installations;
SELECT cms_private.verify_installation();

