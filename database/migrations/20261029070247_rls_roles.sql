-- Ya aplicada en el proyecto remoto (versión 20261029070247).
-- RLS for the prototype. The existing perfiles_select_own policy remains in place.
-- Authenticated clients never receive privileges on audit writes or profile roles.
do $$
declare
  table_name text;
  admin_check text := 'exists (select 1 from public.perfiles p where p.id = (select auth.uid()) and p.rol = ''administrador'' and p.activo)';
begin
  foreach table_name in array array[
    'trabajadores', 'clientes', 'categorias_servicio', 'servicios',
    'trabajador_servicio', 'horarios_laborales', 'bloqueos_horario',
    'citas', 'cita_servicios', 'historial_citas', 'notas_atencion',
    'pagos', 'solicitudes_horario', 'notificaciones', 'configuracion_spa'
  ] loop
    execute format(
      'create policy %I on public.%I for all to authenticated using (%s) with check (%s)',
      table_name || '_admin_all', table_name, admin_check, admin_check
    );
  end loop;
end $$;

create policy auditoria_admin_select on public.auditoria
for select to authenticated
using (exists (
  select 1 from public.perfiles p
  where p.id = (select auth.uid()) and p.rol = 'administrador' and p.activo
));

create policy trabajadores_own_select on public.trabajadores
for select to authenticated
using (
  perfil_id = (select auth.uid()) and activo
  and exists (
    select 1 from public.perfiles p
    where p.id = (select auth.uid()) and p.rol = 'trabajador' and p.activo
  )
);

create policy horarios_laborales_worker_select on public.horarios_laborales
for select to authenticated
using (exists (
  select 1 from public.trabajadores t
  where t.id = trabajador_id and t.perfil_id = (select auth.uid()) and t.activo
));

create policy bloqueos_horario_worker_select on public.bloqueos_horario
for select to authenticated
using (exists (
  select 1 from public.trabajadores t
  where t.id = trabajador_id and t.perfil_id = (select auth.uid()) and t.activo
));

create policy cita_servicios_worker_select on public.cita_servicios
for select to authenticated
using (exists (
  select 1 from public.trabajadores t
  where t.id = trabajador_id and t.perfil_id = (select auth.uid()) and t.activo
));

create policy citas_worker_select on public.citas
for select to authenticated
using (exists (
  select 1 from public.cita_servicios cs where cs.cita_id = citas.id
));

create policy solicitudes_horario_worker_select on public.solicitudes_horario
for select to authenticated
using (exists (
  select 1 from public.trabajadores t
  where t.id = trabajador_id and t.perfil_id = (select auth.uid()) and t.activo
));

create policy solicitudes_horario_worker_insert on public.solicitudes_horario
for insert to authenticated
with check (
  estado = 'pendiente' and revisado_por is null
  and exists (
    select 1 from public.trabajadores t
    where t.id = trabajador_id and t.perfil_id = (select auth.uid()) and t.activo
  )
);

