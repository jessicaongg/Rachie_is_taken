# Wedding 101

A wedding planner that installs on your phone: countdown, month-by-month checklist, budget, guests & RSVPs, vendors, day-of schedule, and an inspiration board for saved TikTok / Instagram / website links with screenshots.

- Hosted on GitHub Pages (Settings → Pages → Deploy from branch → `main` / root).
- Install on a phone: open the site in Safari (iPhone) → Share → Add to Home Screen, or Chrome (Android) → ⋮ → Add to Home screen.
- **Android:** once installed, Wedding 101 appears in the Share menu of TikTok, Instagram and Chrome. Sharing a post opens the app with the link ready to save.
- **iPhone:** copy the link in TikTok / Instagram, open Wedding 101, paste it in "Save an idea".

## Storage

- With `config.js` left empty, the plan is saved on each phone only.
- To share one plan between phones, create a free Supabase project, run `supabase-setup.sql` in its SQL Editor (with your real emails), create a login for each person under Authentication → Users, then put the project URL and publishable key in `config.js`.
