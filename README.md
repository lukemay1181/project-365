# Project 365

A responsive, dependency-light website for Luke vs. Ben. The public site shows daily income totals by category, cumulative totals, comparison charts, weekly/monthly recaps, and public profiles. Authorized players can view both players' full transaction and change history and edit/delete their own eligible entries.

## Preview

Open `index.html` in a browser (or run `python -m http.server 8000` in this folder). The included config uses **fictional demo data** as of January 29, 2027. Demo sign-in is just a player selector, not security. Changes are stored only in that browser. Never use demo mode for the actual race. The separate preview HTML is a self-contained copy of the demo.

## Publish the frontend

1. Create a new public repository named `project-365` under your GitHub account. Do not reuse your portfolio repo.
2. Upload `index.html`, `style.css`, `app.js`, `config.js`, `README.md`, `schema.sql`, and `.nojekyll` to its root. The SQL has no secrets and will not execute automatically. Alternatively commit and push from a local Git clone.
3. In repository Settings → Pages, choose Deploy from a branch → `main` → `/ (root)`. The expected project URL is `https://lukemay1181.github.io/project-365/` (not live until deployment succeeds).
4. Before going live, follow the database setup below. Until then set `demo: false` to display a setup notice instead of sample data, or keep demo mode explicitly marked as a preview.
5. A custom domain is optional. After buying one, use Settings → Pages → Custom domain and configure the DNS records for the chosen domain per GitHub's instructions. Enable HTTPS when available. Continue editing this repository as usual.

## Connect the shared database and accounts

1. Create a **new** Supabase project for this competition. Run `schema.sql` once in its SQL Editor; it creates the tables, security policies, public aggregation RPC, and audit trigger.
2. In Authentication settings, turn off public signups and anonymous sign-ins. Create or invite only Luke and Ben under Authentication → Users (use each player's own email). Set confirmed accounts/passwords via Supabase's secure user flow. Configure Auth site URL/allowed redirects to the actual website; configure secure password reset if using invites. Do not send passwords through chat or commit them to GitHub.
3. Copy the two Auth user UUIDs and insert their mappings into `public.player_accounts` as described at the end of `schema.sql`. The UUID mapping, not the email or a dropdown, controls access. No API client may create or change player mappings.
4. Update `config.js` with the project URL and the **publishable key** (or legacy anon key), and set `demo: false`. Never put service-role/secret keys in this file or the repo. Commit and deploy. The public frontend uses the Supabase JS client from a pinned CDN version; the demo needs no network.
5. If necessary, update the competition start date via SQL **before** any real income is logged. The tentative date is December 14, 2026. Subsequent seasons begin automatically every 372 days; 365 days of earnings plus a 7-day break. A season's entries can be corrected during that break and lock when the next season starts. No earnings may be dated in the break, before kickoff, or in the future. Toronto dates control boundaries.
6. Verify before launch: anonymously read public totals but not raw entries, mappings or audit; anonymous writes fail; an unassigned authenticated user cannot read transactions or write; Luke cannot change Ben's entries/profile, and vice versa; both assigned players see all transaction details. Verify edit/delete audit, backdating, season boundaries and cross-device data sync. **The hosted database and these integration tests have not been run yet.**

## Features and design choices

- All amounts are positive integer cents in CAD. Record after-tax cash received or manually calculated resale profit. No expense ledger. Never record the same cash flow twice. The tracker does not encourage gambling or provide betting features.
- Income category history is independent for each player and listed in most-recent-entry order. Matching normalized names share colours across both players and charts; colours are assigned from the sorted global category list and may shift as new sources appear; similar names such as `Tutoring` and `Math tutoring` remain separate. No merge/rename-all UI yet (individual edits supported).
- Seven-day weeks counted from kickoff; for a Monday start this is Monday–Sunday. Calendar months are clipped at season boundaries. Last partial weeks/months count as periods; completed records exclude the live period. Recaps reflect corrections until the season locks.
- Public progress includes daily category amounts, which can reveal the amount of a single payment if only one occurred that day. Notes, exact entry records, account mappings and change history are only available to the two players. Photos and bios are public. Do not include sensitive personal information in notes or category names.
- In-site updates are calculated from current totals, achievements and latest completed periods. They are not a permanent notification inbox. **Automated email delivery is not yet implemented**; it requires an email provider and a backend scheduled job/event worker, with deduplication and private recipient configuration. Do not add email credentials to GitHub.
- Local preview includes fictional sample data and lets you switch demo players. It is not the deployed site. Production has real sign-in and backend-enforced permissions; there is no client-side player switch.
- Production refreshes shared data every 30 seconds while the entry dialog is closed; on load and after mutations. CSV exports include selected season; public export contains only public daily aggregates, player export contains individual entries and notes. Data is not yet backed up automatically.
- Custom domain and hosting have not been purchased or configured. Email, production data, and authentication must be tested before launch.