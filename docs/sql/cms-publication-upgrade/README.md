# Hosted CMS publication upgrade

The separate [published-price deletion migration](../../../supabase/migrations/20261211000000_allow_permitted_edition_price_deletion.sql) follows this upgrade. It lets the legacy price guard honor the existing deletion permit so staff can delete an eligible published edition that has a professional clothing price. The guard continues to reject ordinary changes to published prices.

This package targets project `uucneyuspeqpygiucfvr` after the hosted CPI and fact upgrade, Popup Events, CAC edition facts, persona appearance, edition bill calendars, and popup calculation connections. It upgrades that database in place. Drafts, editions, gameplay, and images from local Supabase stay local.

## Migration window

1. Prepare a frontend build and `refresh-game-data` bundle from a checkout that combines current `main` and the CMS rework. The current `main` checkout lacks the CMS rework. Test the combined checkout before deploying it. Keep a copy of the current worker bundle.
2. In the correct Supabase project, pause `refresh-scenario-prices-monthly`. Check Cron history and Edge Function logs for an invocation still in progress. Hold staff edits, gameplay writes, and image uploads. Export a fresh private backup with the [manual backup guide](../../Manual-Database-Backup-Guide.md). Confirm you have a restore procedure and keep the backup outside Git.
3. Run [verify.sql](verify.sql) in SQL Editor as `postgres`. Expect **Expected starting schema** and `refresh_enabled = false`. Save the selectors and counts. The upgrade seeds Live from the previous individual selector if the previous individual and group selectors differ.
4. Run the complete [upgrade.sql](upgrade.sql) in a new SQL Editor query. The file checks the target and reviewed routine fingerprints, installs the changes in one transaction, and checks counts and permissions before commit. Expect **Hosted CMS publication upgrade committed**.
5. Run [verify.sql](verify.sql) again. Expect **Publication upgrade present**, the same counts while writes are held, and both selectors pointing to the original individual edition. On an error or timeout, run the verifier in a fresh query before retrying. An unexpected state or fingerprint mismatch requires investigation.
6. Keep Cron paused while smoke-testing the combined frontend against the hosted backend. Check that staff can reopen a draft and a read-only published edition. Verify the live selector using a disposable test edition only if the window allows changing the public selection, then restore the intended live edition. Verify an existing popup connection and bill calendar. If publishing a test draft, leave **Set Live on Publish** off unless testing that specific behavior.
7. Deploy the matching `refresh-game-data` worker and the combined frontend using the established Supabase and Cloudflare Pages deployment procedures. Preserve the existing worker authentication and provider settings. Reopen gameplay and editing, re-enable the same Cron job, and check its next invocation.

## Hosted adaptations

The package preserves the hosted bill-calendar routing exclusion and popup calculation amount guard, and uses the hosted draft reader's actual function chain for published inspection. The hosted schema has no local standalone-run retention trigger. The final deletion policy discards active standalone runs and protects open group sessions. Published editions referenced by a refresh log remain protected by the existing database relationship, with an explicit error in the deletion operation. Persona image cleanup is outside this package.

The component SQL files are renderer inputs. Execute the generated file as one unit. Verify the render with `python3 tools/build_hosted_cms_publication_upgrade.py --check`.

## Rehearsal and limits

A disposable PostgreSQL/WASM fixture used captured hosted table shapes and function definitions, representative constraints, and synthetic editions, gameplay, bill calendar, popup, calculation connection, and image records. It verified that an active Cron job blocks installation, an injected error just before commit rolls back the installation, the previous individual selection initializes Live, seeded records survive, the popup calculation amount guard still applies, and a second installation is refused. It used the test database name in the database identity check.

The fixture did not restore a fresh production backup or exercise every hosted workflow over actual records. For production rollout, restore the fresh backup into an isolated database and rehearse the complete SQL and smoke tests first. In particular, exercise historical migration and deletion with representative completed runs, group vote summaries, and popup instances before using those operations on production data.
