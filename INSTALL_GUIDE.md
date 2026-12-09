# Install Guide

## 1. Choose how to use the application

**Participants and facilitators** open the CAC-hosted URL in a current browser on a computer, tablet, or phone with internet access. Participants in a workshop each need a browser session and the facilitator's join code. Ask your CAC application administrator for the public URL and staff sign-in access if applicable.

**Maintainers** need a computer that can run Node.js 24.x, internet access to GitHub and npm, and access to the existing Cloudflare and Supabase projects for production maintenance. A local frontend can use an approved test Supabase environment. [Node.js downloads](https://nodejs.org/en/download) · [Git downloads](https://git-scm.com/downloads) · [Cloudflare Pages](https://developers.cloudflare.com/pages/) · [Supabase dashboard](https://supabase.com/dashboard)

## 2. Download the source and install dependencies

Clone the repository using Git or select **Code → Download ZIP** on GitHub and extract it. For a reproducible build, use the revision approved by the CAC maintainer. The source revision covered by this handoff is recorded in the [Release Notes](RELEASE_NOTES.md). [GitHub repository](https://github.com/mariannglasier/team6310)

~~~sh
git clone https://github.com/mariannglasier/team6310.git
cd team6310/frontend
node --version
npm ci
~~~

For a ZIP download, open a terminal in the extracted `frontend/` directory and run the version and npm commands there. npm comes with Node.js. The lockfile installs React, React Router, the Supabase client, Vite, and the other frontend packages. In Windows PowerShell, substitute `npm.cmd` if script execution blocks `npm`.

## 3. Connect the frontend to Supabase

1. Copy `frontend/.env.example` to `frontend/.env.local`.
2. Fill in the approved project's two values. Both values must come from the same project. [Supabase API keys](https://supabase.com/docs/guides/api/api-keys)
3. Confirm the backend has a compatible application schema, a published gameplay edition, anonymous sign-ins for players and hosts, and authorized staff accounts for the CMS. The database maintainer manages these settings. [Supabase anonymous sign-ins](https://supabase.com/docs/guides/auth/auth-anonymous)

~~~dotenv
VITE_SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co
VITE_SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
~~~

Keep `.env.local` out of version control. Use only the publishable key in frontend configuration. Server-side credentials and data-source API keys belong in the managed backend.

The supported handoff path uses the existing hosted Supabase project. A new empty project needs the compatible schema, approved published data, authentication and Realtime configuration, and any release-specific updates before it can run the exercise. For an isolated local backend, use the [local database testing guide](docs/Local-Database-Manual-Testing-Guide.md) and its Docker prerequisites. For the existing hosted backend, coordinate changes with the database owner using the [backup guide](docs/Manual-Database-Backup-Guide.md), [CMS installation record](docs/cms-existing-database-installation.md), and [data maintenance setup](docs/supabase-game-data-setup.md).

## 4. Run locally and build

Run these commands from `frontend/` after completing configuration.

| Command | What to do |
| --- | --- |
| `npm run dev` | Open the URL printed by Vite, usually `http://localhost:5173/`. |
| `npm run build` | Build the browser application into `frontend/dist/` from the repository root. |
| `npm run preview` | Serve the built files locally and open the URL shown in the terminal. |

Press Ctrl+C to stop the local server.

## 5. Publish the web application

Use the existing Cloudflare project and its production branch. Record the previously deployed revision before publishing.

- **Git-connected Cloudflare Pages:** Use `frontend` as the root directory, `npm run build` as the build command, and `dist` as the output directory. Set `NODE_VERSION` to `24` and configure the two Vite variables in the production build environment. [Pages build configuration](https://developers.cloudflare.com/pages/configuration/build-configuration/) · [Pages build image](https://developers.cloudflare.com/pages/configuration/build-image/)
- **Pages Direct Upload:** If the maintainer uses a Direct Upload project, build with the production Vite settings and upload the contents of `frontend/dist/`. [Pages Direct Upload](https://developers.cloudflare.com/pages/get-started/direct-upload/)
- **Workers static assets:** If the existing deployment uses Workers, the repository's [Wrangler configuration](wrangler.jsonc) points to `frontend/dist/` and sets single-page application routing. Build the frontend before using that project's deployment workflow. [Workers static assets](https://developers.cloudflare.com/workers/static-assets/)

The build output is the frontend installation directory. Open the production URL in a browser after deployment. Check a direct link such as `/data`, refresh it, and confirm it still loads. In a test environment, start and resume an individual run, join a hosted group using a second browser session, and verify that an authorized staff account can open the dashboard. Check the database-dependent features listed in the [Release Notes](RELEASE_NOTES.md) before announcing their availability.

## Troubleshooting

| Symptom | Corrective action |
| --- | --- |
| `npm ci` fails or reports an unsupported engine | Check that Node.js is 24.x and run the command from `frontend/`, where the package lockfile lives. Check access to the npm registry. |
| The local page is unavailable | Keep the dev or preview process running and use the URL printed in the terminal. Vite may choose a different port. |
| Missing configuration or invalid API key | Check the two build-time values and confirm they match the same Supabase project. Restart Vite locally or rebuild and redeploy on Cloudflare after changes. |
| Home loads but simulation fails to start | Check Supabase reachability, anonymous sign-in, the active published gameplay edition, and schema compatibility. |
| Group code fails or play does not advance | Confirm the code and that the host is still in that session. Open the host and participant views in separate browser sessions. Ask the maintainer to check the deployed database version and Realtime connectivity if updates remain delayed. |
| Staff sign-in succeeds but the dashboard is inaccessible | Ask the administrator to verify the account's CAC staff authorization in the correct Supabase project. |
| Refreshing a direct route returns 404 | Verify the host serves the app entry document for client-side routes and that the deployment used the complete build output. [Cloudflare Pages serving behavior](https://developers.cloudflare.com/pages/configuration/serving-pages/) |
