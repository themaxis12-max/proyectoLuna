-- Ya aplicada en el proyecto remoto (versión 20261029024921).
-- Cada usuario autenticado puede leer solo su propio perfil.
create policy "perfiles_select_own" on public.perfiles
for select to authenticated
using ((select auth.uid()) = id);
