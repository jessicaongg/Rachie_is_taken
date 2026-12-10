# Wedding 101

A wedding planner that installs on your phone: countdown, month-by-month checklist, budget & expense log with payment due dates, guests (RSVPs, addresses, seating, gifts & thank-yous), vendors, inspiration board for TikTok / Instagram / website links, lists (music, photo shot list, emergency kit, packing), notes, a wedding party page, day-of schedule, search across everything, and backup / restore.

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
The bride opens Wedding party → Create invite link → Copy → sends it to the group chat. People create an account and ask to join; they appear under "Waiting to join" until she picks their role and approves. Making a new link stops the old one working.
