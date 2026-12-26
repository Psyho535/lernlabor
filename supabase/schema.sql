-- IT-Lernlabor: Tabelle für den Lernstand und die Regeln, wer sie lesen und schreiben darf.
-- Ein Konto hat genau eine Zeile. Einmal im SQL-Editor des Supabase-Projekts ausführen.

create table if not exists public.lernstand (
  user_id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  stand   jsonb  not null check (jsonb_typeof(stand) = 'object' and octet_length(stand::text) < 1000000),
  nr      bigint not null
);

-- Jeder sieht und ändert nur die eigene Zeile, ohne Anmeldung geht gar nichts.
alter table public.lernstand enable row level security;
revoke all on public.lernstand from anon, authenticated;
grant select, insert, update, delete on public.lernstand to authenticated;

drop policy if exists "eigenen Stand lesen" on public.lernstand;
drop policy if exists "eigenen Stand anlegen" on public.lernstand;
drop policy if exists "eigenen Stand ändern" on public.lernstand;
drop policy if exists "eigenen Stand löschen" on public.lernstand;
create policy "eigenen Stand lesen"   on public.lernstand for select to authenticated using ((select auth.uid()) = user_id);
create policy "eigenen Stand anlegen" on public.lernstand for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "eigenen Stand ändern"  on public.lernstand for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "eigenen Stand löschen" on public.lernstand for delete to authenticated using ((select auth.uid()) = user_id);

-- Konto löschen: entfernt nur das Konto, das die Funktion aufruft. Der Lernstand geht durch "on delete cascade" mit.
create or replace function public.konto_loeschen() returns void
language sql security definer set search_path = ''
as $$ delete from auth.users where id = auth.uid() $$;
revoke execute on function public.konto_loeschen() from public, anon;
grant execute on function public.konto_loeschen() to authenticated;
