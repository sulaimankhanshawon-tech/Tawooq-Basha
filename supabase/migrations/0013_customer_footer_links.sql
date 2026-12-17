-- Admin-configurable customer footer social media and review links.
alter table public.restaurant_settings
  add column if not exists social_links jsonb not null default '[]'::jsonb,
  add column if not exists review_url text;

update public.restaurant_settings
set social_links = '[{"label":"Instagram","url":"https://www.instagram.com/tawookbasha?gwpx=NDY1c2JhcG9kY2Jo"}]'::jsonb
where social_links = '[]'::jsonb or social_links is null;
