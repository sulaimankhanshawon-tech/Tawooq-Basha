-- Admin-configurable customer footer social media and review links.
alter table public.restaurant_settings
  add column if not exists social_links jsonb not null default '[]'::jsonb,
  add column if not exists review_url text;

update public.restaurant_settings set social_links = '[]'::jsonb where social_links is null;
