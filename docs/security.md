> **CMS Stage 1 — November 16, 2026:** New CMS RPCs recheck active CAC staff, restrict writes to marked draft workspaces, use expected revisions and retry receipts, and grant no browser table writes. Private workspace/lineage/receipt tables have RLS. Existing public reads remain unchanged; maintenance cannot write CMS-owned content. Verified locally; not hosted deployment. See [CMS Stage 1](cms-stage1.md).

> **Documentation reconciliation — November 6, 2026:** Separated ordinary and employment event days are approved design, preserving the Day 2 interview/result/immediate reapplication exception. This approval does not authorize gameplay implementation changes.
>
> **Bills approval — November 8, 2026:** Independent bills, fixed per-expense fees incurred once on Ignore, later full settlement, non-ending payment rejection, post-employment Day 2/3 bills, and Day 30 completion with unpaid obligations are approved. See [the bills specification and staged implementation record](bills-system.md). This supersedes the earlier optional-only notices and scenario-based bill flow. Actual content remains designer-supplied. The branch now includes prepared SQL and frontend integration; this is not evidence of hosted deployment. See the staged implementation and verification record.
>
> **Current implementation boundary — updated November 7, 2026:** Employment uses server-controlled `employment_state` JSONB and `submit_employment_action`. The current branch includes protected ordinary direct-balance submissions, saved responses/recaps, atomic restoration and scheduled scenario progression through `submit_scenario_decision`, `restore_scenario_decision` and a progression trigger. The normal simulation uses these services; the development preview is not the only scenario path. This does not implement the 60-card library, expense settlement, unpaid debt, late fees or general branching. Repository code is evidence of implementation, not proof of deployment; see [the reconciliation report](gameplay-documentation-reconciliation.md). Hosted Supabase remains the maintained production database. Do not reconstruct historical migrations, reset or recreate hosted Supabase, automatically apply hosted migrations, replace anonymous authentication, or let clients independently write authoritative balances.

# CAC Poverty Simulation — Security and Privacy

## Purpose and scope

This standing specification defines authentication, authorization, data handling, and security constraints for the CAC poverty simulation. Follow it together with [UI specification](./design/ui-spec.md), [User flows](./design/user-flows.md), and the project's architecture, data-model, and API specifications. These are implementation requirements, not claims that protections have already been implemented or tested.

Protect anonymous player runs, group sessions, staff credentials, content integrity, and application secrets. Players interact with fictional households; the application must not collect their actual household finances or treat their decisions as demographic facts.

## Authentication

### Anonymous players and hosts

Use Supabase anonymous authentication internally to bind runs and group ownership to a verified session. Players and hosts do not enter names, email addresses, passwords, or registration details. An internal anonymous Auth identity is a security mechanism, not a public player account or sign-in flow.

Anonymous Auth users have authenticated database sessions; being authenticated does not make them CAC staff. Policies must distinguish ownership, host membership, and staff authorization explicitly. A run ID, participant ID, or group join code alone is never sufficient authorization.

Persist the session using the supported Auth client so refreshing in the same browser restores the player's owned run and group membership. Do not place tokens in URLs, public links, analytics, logs, or exports. Clearing browser storage can remove anonymous access; do not offer recovery through an unverified run identifier. Protect session creation against automated abuse using supported CAPTCHA and rate limiting.

When a player joins a group, generate a random application-facing participant
identifier in the database. Keep it separate from the Supabase Auth user ID,
associate it with exactly one session membership, and return the existing value
on a repeated join by the same anonymous identity. Group playthroughs reference
that membership so responses remain attributable without names or contact data.

### CAC employees

Staff sign in through Supabase Auth with their work email and password. Provision staff access through a trusted administrative process; public registration and a matching email domain must not confer staff privileges.

Use a protected staff authorization record or server-controlled claim. Users must not be able to grant themselves privileges through editable profile metadata, client state, or request parameters. Staff-role assignment is separate from content editing and is unavailable to anonymous users.

Supabase Auth manages password storage and verification. Never store passwords in application tables or logs. Sign-out clears local staff credentials and returns the interface to public access. Every protected request must validate the current session and authorization. Revoking staff access must prevent subsequent protected operations even if an existing token remains valid.

### Staff sign-in implementation status

- The browser signs in with `supabase.auth.signInWithPassword` and then calls `public.is_cac_staff()`. Only a literal `true` opens the dashboard. Valid credentials without staff authorization are signed out immediately; if the check cannot complete, access fails closed.
- `public.cac_staff` (`user_id` → `auth.users`, `active`, `provisioned_at`) has RLS enabled, no policies, and no grants to `anon` or `authenticated`. `is_cac_staff()` is `SECURITY DEFINER`, uses an empty `search_path`, requires a non-anonymous Auth user, and is executable by `authenticated` (not `anon`). `assert_cac_staff(uuid)` is for protected server-side operations only. The migration `20261109000000_cac_staff_authorization.sql` reproduces the objects already present on the hosted project.
- Provision staff only through a trusted process: create the Auth user (Supabase Dashboard → Authentication → Users, with a password and a confirmed email), then in the SQL editor run `insert into public.cac_staff (user_id) select id from auth.users where email = '<work email>';`. Revoke with `update public.cac_staff set active = false where user_id = ...;`, which takes effect on the next `is_cac_staff()` check even if the token is unexpired.
- The UI gate is a convenience. Every future staff record or mutation must itself call `is_cac_staff()`/`assert_cac_staff()` or an equivalent RLS policy.
- A staff sign-in replaces any anonymous player session in the same browser; use a separate browser profile for staff and play.
- The read-only dashboard queries stored content with the signed-in session, so Row Level Security decides what returns. Scenarios, choices, personas, expenses, jobs, statistics, and scenario links come through the existing published-edition policies (jobs: approved and active only). `cac_services` and `cac_service_facts` have staff-only read policies; no client role can write them, triggers reject every other write including the owner's (`20261206070000_cac_registry_write_guard.sql`), and only publication (`cms_private.mirror_cac_facts`, no client execute permission) copies edition CAC facts into the registry. `staff_read_categories` (migration `20261109120000_staff_read_categories.sql`, applied to the hosted project) lets staff read `categories`. Unpublished drafts are not yet visible to staff; that needs staff read policies when draft editing is built.
- `public.categories` retains broad table grants to `anon` and `authenticated` and relies on RLS having no write policies; revoke the write grants when the table is next reviewed.
- Not yet verified: hosted Auth settings (email provider enabled, signup restrictions, CAPTCHA/rate limits), and end-to-end sign-in against the hosted project with a real staff account.

- CAC statistics edited in CMS drafts live in `public.cac_edition_facts`: RLS enabled, no grants to `anon` or `authenticated`, published-edition changes blocked by the content guard, and writes only through the staff-only `cms_set_cac_facts` operation. Draft staff operations are described in [CMS CAC facts](cms-cac-facts.md); the migration `20261206050000_cac_edition_facts.sql` was applied to the hosted project on December 6, 2026.

## Authorization matrix

Staff individual-gameplay database authorization is applied and verified on
local Supabase, including [genuine Stage 3 Auth/API testing](staff-individual-stage3-api-verification.md).
It has not been deployed to hosted Supabase. The frontend
now includes the separate [Stage 2 individual identity service](staff-individual-frontend.md);
staff gameplay requires the Stage 1 database contract on the target environment.
See the [Stage 1 implementation and
verification record](staff-individual-authorization.md) for the approved rule,
revocation behavior and exact migration scope. The
[Stage 4 browser walkthrough](staff-individual-stage4-browser-verification.md)
also passed locally, with an unchanged staff Auth UUID and no anonymous signup
or sign-out during staff gameplay.

| Actor                | Allowed                                                                                                                            | Denied                                                                                                  |
| -------------------- | ---------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------- |
| Public visitor       | Read public saved simulation content and privacy-safe aggregates                                                                   | Read private runs, staff records, drafts, or session credentials; change content                        |
| Anonymous player     | Create owned runs; read owned state; submit valid decisions through protected operations                                           | Access another player's raw run; directly set balances, completion flags, or content versions           |
| Group participant    | Join an active group through a validated code; access own household/run and permitted group aggregates                             | Advance other participants, end the group, inspect others' raw histories                                |
| Group host           | Create owned sessions, view participant progress, advance session members individually, end owned sessions, view group comparisons | Control another host's session, change participant answers, edit simulation content                     |
| Authorized CAC staff | Read/edit statistics and questions; inspect content status and audit records                                                       | Unrestricted access to player identities, credentials, or raw runs merely because they can edit content |

A person may have multiple capabilities, but each operation must check the appropriate one. Apply access checks to API calls, database operations, and realtime subscriptions, not only to visible buttons.

## Database and server boundaries

Enable Row Level Security (RLS) on every table exposed through Supabase's Data API. Use minimal grants and operation-specific policies. A table without an applicable allow policy must remain inaccessible. Bind private records to verified Auth ownership, with group membership and host checks where needed.

Public content reads expose only saved player-visible versions and approved source/context fields. Staff authorization and authentication records remain protected. Historical content needed for an existing run must not expose staff-only drafts or credentials.

Use controlled server-side functions or database transactions for starting a run, committing decisions, advancing group participants, ending runs/sessions, and saving content. Validate the caller and affected records within each operation. If an operation uses an elevated key that bypasses RLS, it must independently enforce all applicable authorization checks.

For a decision submission, validate that the run belongs to the caller, is active, the question is current, the option belongs to that question/content version, and the option is permitted by the run's support setting. Calculate effects from trusted content rather than accepting client-supplied balances or costs. Commit response, finances, and progress atomically. Enforce one committed response per run/question so retries do not duplicate effects or aggregate counts.

After confirmation, clients cannot change household or support setting. Ended runs and ended group sessions reject further submissions. Host advancement cannot fabricate answers or override a participant's decision.

## Group session security

Generate nonsequential, difficult-to-guess join codes and validate them server-side. A join code permits participant enrollment in an active session; it does not confer host access or expose existing participants' data.

Bind host authority to the verified creator identity. Check membership before accessing session state and check host ownership before advancement or termination. Rate-limit code guessing, joining, and session creation. Closed sessions reject new gameplay operations. Realtime channels must enforce the same ownership/membership boundaries as ordinary reads.

Hosts see progress and authorized comparisons, not names, emails, access tokens, or other participants' unrestricted decision histories. Group comparisons remain within the session's authorized audience rather than becoming publicly queryable by join code.

The host lobby may show database-generated participant aliases, selected
fictional household names, and readiness. It must not expose the underlying Auth
user IDs. Participants may change only their own setup while the session remains
in the lobby; the protected start operation validates every membership again.

## Data handling and privacy

Collect only data needed for gameplay and comparisons: anonymous owner/run identifiers, persona and support setting, content version, current day, balances/circumstances, decisions, timestamps, and group association. Staff email addresses are used for employee access, not attached to player response records.

Do not collect player names, contact information, precise location, actual income, real assistance eligibility, or free-text personal stories. Fictional personas and assistance options are educational content, not requests for real CAC services. Donations link to the approved destination; this application does not process payment-card details.

Describe player data accurately as anonymous to other users but linked internally to a session. Do not promise that infrastructure never processes IP addresses or operational identifiers. Display a brief privacy notice explaining saved progress, response aggregation, same-browser restoration, and group-host visibility.

Public visualizations return aggregate values only. Never return raw session identifiers, Auth IDs, tokens, timestamps, or complete individual histories as part of chart payloads. Suppress public filtered cohorts smaller than five eligible runs/responses; show Insufficient responses instead of exact counts/percentages. Apply this threshold consistently to filter combinations and derived views to reduce identification through subtraction. This restriction does not prevent a player viewing their own result or authorized session members viewing their group debrief.

Question aggregates may include submitted responses from early-ended runs. Ending-balance/support-use aggregates use completed runs as defined in the design files. Keep incompatible content versions separate. Replays create distinct runs and do not imply distinct people; label counts as runs or responses rather than unique individuals.

The private individual end screen shows a decision comparison for any nonempty cohort matching the player's saved answer, household, edition, and assistance setting. The endpoint requires ownership of the finished run and exposes aggregate values only.

Retention is enforced by trusted maintenance tooling. The approved gameplay policy uses 30 days of inactivity for abandoned individual play and unfinished workshops, and 30 days after closure for group vote history. Terminal individual playthroughs, their responses and expenses, and their eligibility for comparisons have no scheduled expiration under this policy. Retain historical content while referenced by preserved runs. See the [retention rollout and operating instructions](anonymous-gameplay-retention.md).

## Content integrity and auditing

Only authorized staff can save pending question/statistic/scenario draft changes and approve publication. Validate required values, units, sources, geography, dates, category/persona/service links, fact roles, option relationships, and financial fields. Published editions are immutable; preserve references to earlier editions for existing runs. Newly started simulations use the latest published edition; active runs retain their initial version, including after refresh.

Explore Data statistics (migration `20261117150000_explorer_statistics.sql`, applied to the hosted project on November 17, 2026 and checked there at the API boundary; see the catalog's hosted deployment record): the browser roles have no table privileges on the explorer tables. Public visitors and anonymous player sessions read through `get_explorer_categories` and `get_explorer_category_statistics`, which return published rows only and omit staged values, source bindings, and status. Only staff (`is_cac_staff()`) can read staged data or call `publish_explorer_observation` and `restore_explorer_observation`; no client write policy exists. Ingestion is a server-side service-role task through `record_explorer_observation`, which is not executable by browser roles or staff sessions. By the November 17 and 18, 2026 decisions (migration `20261118120000_explorer_automatic_publication.sql`, applied to the hosted project on November 18 and checked there at the API boundary), every value from the refresh publishes without staff approval, including the first value of a statistic; only a value for an older period than the published one stays staged, and a value identical to the published one changes nothing. Staff publish and restore remain available to roll a value back. Observations are immutable and undeletable. The scheduled refresh authenticates with a token that exists only in Supabase Vault (`explorer_refresh_token`) and is verified by `explorer_refresh_token_valid`, a service-role-only function that compares SHA-256 digests and returns only true or false; the Edge Function never reads or returns the token.

Explore Data CAC outcomes (migration `20261206090000_public_cac_facts.sql`, applied to the hosted project on December 6, 2026): `public.get_published_cac_facts()` is a `security definer` read function executable by `anon`, `authenticated` and `service_role`. It returns only `service_key`, `fact_key`, `fact_title`, `reporting_year`, `value` and `unit`, for the newest year of each CAC statistic in the newest published content edition (or the shared registry when that edition holds no CAC rows). These are CAC's aggregate program totals, with no participant data. It never reads drafts, takes no arguments and does not expose `last_updated_by` or edition IDs. `cac_edition_facts` and `cac_service_facts` keep their grants: `anon` still cannot read either table directly. The Supabase security advisor flags this function, like the two explorer RPCs, as an anonymous-executable security-definer function; this is intentional.

Record content changes with staff actor, affected record/version, action, and time. Do not log passwords or tokens. Content removal must preserve valid historical references and must not alter already committed player outcomes.

## Secrets, deployment, and browser security

The browser may contain the Supabase project URL and publishable key. Secret/service-role keys, database credentials, signing secrets, and deployment credentials remain server-side. Frontend build environment variables are bundled into public assets; they are not secret storage.

Keep secrets out of Git, Markdown, screenshots, example credentials, source maps, and logs. Use placeholder values in example environment files and platform secret configuration for real values. Separate development/test data from production. Rotate exposed secrets and revoke compromised staff access.

Use HTTPS. Restrict cross-origin access for application-owned endpoints to intended origins, while recognizing that origin checks are not authentication. Configure browser security headers, including an appropriate Content Security Policy, and avoid embedding untrusted scripts. Render content as text; sanitize any supported rich text and reject executable markup or unsafe source-link schemes. Use parameterized database operations. Do not cache protected staff or player responses in shared public caches.

Rate-limit high-cost or write operations and constrain request sizes. Return readable errors without internal SQL, stack traces, credentials, or another user's data. Log operational event categories and necessary identifiers with restricted access; avoid complete request/session dumps.

## Required verification

Verify allow/deny behavior directly through the API/database, beyond UI checks:

- A visitor or anonymous user cannot edit content or grant staff permissions.
- Player A cannot read/change Player B's run using known identifiers.
- Participants cannot invoke host controls; Host A cannot control Host B's session.
- Duplicate, stale, disallowed-support, and ended-run submissions are rejected or safely return the existing committed result.
- Refresh restores state without repeating financial effects or counts.
- Staff revocation and sign-out prevent subsequent protected access.
- Saved edits apply to new runs while existing runs retain their content version.
- Public chart responses expose aggregates only and enforce small-cohort suppression.
- Production bundles/repository contain no privileged keys, credentials, or sample passwords.
- Malicious content and invalid links do not execute in the browser.

Add policy/integration checks when implementing these boundaries. This specification does not claim those checks have passed.

## Platform references

- [Supabase anonymous sign-ins](https://supabase.com/docs/guides/auth/auth-anonymous)
- [Supabase Row Level Security](https://supabase.com/docs/guides/database/postgres/row-level-security)
- [Supabase API keys](https://supabase.com/docs/guides/getting-started/api-keys)
- [Supabase CAPTCHA protection](https://supabase.com/docs/guides/auth/auth-captcha)
