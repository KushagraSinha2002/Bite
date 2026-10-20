-- Daily per-install cap for Gemini photo recognition. The Edge Function writes
-- with the service role; there are no client policies.

create table if not exists public.recognition_quota (
  install_id text not null,
  day date not null,
  count integer not null default 0,
  primary key (install_id, day)
);

alter table public.recognition_quota enable row level security;

grant select, insert, update on public.recognition_quota to service_role;
