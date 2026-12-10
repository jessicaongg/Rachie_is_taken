// Optional: connect a Supabase project so everyone's phone shares one plan.
// Leave both empty to keep the plan on each phone only.
// The publishable key is meant to be public; the database rules only let emails on the members list read or change data.
window.WEDDING_CONFIG = {
  // false = no login while the app is being built; data stays on each phone. Set to true to switch sign-in and sharing on.
  loginOn: false,
  supabaseUrl: "https://joohxciqwwskkfycrfqk.supabase.co",
  supabaseKey: "sb_publishable_Qxbhyh_PUI79oA8-rjgB1g_6A59BT6P"
};
