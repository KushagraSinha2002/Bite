# Bite cloud recognition

The `recognize-meal` Edge Function sends a meal photo to Gemini Flash and returns names, portions and per-100 g estimates. The Gemini API key never leaves this project.

## One-time setup

```bash
brew install supabase/tap/supabase
supabase login
supabase link --project-ref <project-ref>
```

The project ref is the subdomain of the Project URL, for example `cgvxcbbivurgpnhwliix` in `https://cgvxcbbivurgpnhwliix.supabase.co`.

```bash
supabase db push
supabase secrets set GEMINI_API_KEY=your-google-ai-studio-key \
  BITE_PUBLISHABLE_KEY=sb_publishable_your_key
supabase functions deploy recognize-meal
```

`GEMINI_MODEL` is optional; it defaults to `gemini-2.5-flash`.

Copy [Config.example.xcconfig](../Config.example.xcconfig) to `Config.xcconfig` (gitignored) and fill in the Project URL and publishable key. Write the URL as `https:/$()/<ref>.supabase.co`, because xcconfig reads `//` as a comment. The app sends that key as the `apikey` header.
