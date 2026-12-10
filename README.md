# Wedding 101

A wedding planner that installs on your phone: countdown, venues & times, month-by-month checklist with deadlines (wedding, honeymoon, new home), budget & expenses with deposit + instalment payment plans, guests (fill in `guest-list-template.xlsx` and import it; grouped by side and family / friends / colleagues; RSVPs, addresses, gifts & thank-yous) and a seating plan, vendors, inspiration board for TikTok / Instagram / website links, pre-wedding shoot, music, honeymoon, house renovation, door & thank-you gifts, documents (emcee script, contracts, files), lists, notes, a bridal & groom party page (to-do checklist, outfit board, previews of the bride's-side and groom's-side views), a gatecrash plan only the bride and her bridesmaids can see, a Memories photo album, a detailed day-of run sheet, Be still (daily verse, prayer, journal), search, backup / restore, and Excel import/export for every section (`wedding-101-template.xlsx`).

Who sees what once sign-in is on: the bride (owner) sees everything; a co-planner such as the groom (planner) sees the whole plan except the gatecrash; bridesmaids and groomsmen see only their page, with their own to-dos plus their side's and everyone's (bridesmaids never see the groom's side and vice versa); the bride's side also sees and edits the gatecrash while the bride has it switched on, each side can add its own team to-dos (the couple see them too), and has a private hen's night space (date vote, ideas, to-dos, cost split, chat) that the bride herself cannot open. The database enforces this (see `supabase-setup.sql`).

Uploaded documents and Memories photos are kept on the device that uploaded them (not in backups or the cloud). Save a link (e.g. Google Drive) to share a file with the wedding party.

- Hosted on GitHub Pages (Settings → Pages → Deploy from branch → `main` / root).
- Install on a phone: open the site in Safari (iPhone) → Share → Add to Home Screen, or Chrome (Android) → ⋮ → Add to Home screen.
- **Android:** once installed, Wedding 101 appears in the Share menu of TikTok, Instagram and Chrome. Sharing a post opens the app with the link ready to save.
- **iPhone:** copy the link in TikTok / Instagram, open Wedding 101, paste it in "Save an idea".

## Storage and who sees what

- With `config.js` left empty, the plan is saved on each phone only.
- With Supabase connected (see `supabase-setup.sql`):
  - **owner** (the bride, plus any co-planner she trusts): sees and edits everything.
  - **party** (bridesmaids, groomsmen): sees only the Wedding party page (announcements, plus whatever the bride ticks under "What the wedding party can see"). The database itself blocks them from the budget, guests, vendors and checklist.

### Supabase setup
1. supabase.com → New project (free). Use a separate project, not another app's.
2. SQL Editor → New query → paste all of `supabase-setup.sql` → change `bride@example.com` at the bottom to the bride's email → Run.
3. Authentication → Users → Add user → the bride's email + a password → tick "Auto Confirm User".
4. Authentication → Sign In / Providers → Email: keep "Allow new users to sign up" on. Turning "Confirm email" off makes joining quicker; leaving it on means people confirm by email first.
5. Project Settings → API: copy the Project URL and the publishable (anon) key into `config.js`. Never use the secret / service_role key.

### Inviting the wedding party
The bride opens Wedding party → Create invite link → Copy → sends it to the group chat. People create an account and ask to join; they appear under "Waiting to join" until she picks their role and side and approves. Each approved person gets their own tab under the to-do checklist with their name, details and personal to-dos. Making a new link stops the old one working. Or invite by email: enter their name, email, role and side under "Or invite by email". They're approved straight away and your email app opens with a ready message; they create an account with that email and go straight in.
