-- Tawook Basha restaurant branding settings
-- Run once in Supabase SQL Editor.
ALTER TABLE public.restaurant_settings
  ADD COLUMN IF NOT EXISTS logo_image_url text;

-- Keep the single restaurant settings row available.
INSERT INTO public.restaurant_settings (id)
VALUES (1)
ON CONFLICT (id) DO NOTHING;
