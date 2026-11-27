-- Ajustes de rendimiento sugeridos por los avisos de Supabase.
-- No borra ni modifica datos, y no cambia quién puede ver o escribir qué.
--
-- 1. Una sola política por acción. En 14 tablas había dos políticas de
--    lectura (una "para todo" de la administración y otra de lectura de la
--    especialista) y Postgres evaluaba ambas en cada consulta. Ahora:
--      <tabla>_select  lectura: administración O la condición de la
--                      especialista que ya existía (sin cambios)
--      <tabla>_insert / _update / _delete: solo administración
--    En solicitudes_horario la inserción combina administración O la regla
--    de la especialista (solicitud propia y pendiente).
--    La comprobación de administración usa es_admin(), que revisa lo mismo
--    que la consulta anterior (perfil activo con rol administrador).
-- 2. Índices para las llaves foráneas que no tenían (quién registró, quién
--    creó, etc.): ayudan al crecer los datos y al desactivar perfiles.

-- ---------------------------------------------------------------------------
-- 1. Políticas
-- ---------------------------------------------------------------------------

-- Escritura solo de la administración (insert, update y delete) para las
-- tablas indicadas. La lectura se define aparte, tabla por tabla.
do $$
declare t text;
begin
  foreach t in array array[
    'bloqueos_horario', 'cabinas', 'categorias_servicio', 'cita_servicios',
    'citas', 'clientes', 'configuracion_spa', 'horarios_laborales', 'pagos',
    'pagos_personal', 'perfiles', 'servicios', 'trabajadores'
  ] loop
    execute format('drop policy if exists %I on public.%I', t || '_admin_all', t);
    execute format(
      'create policy %I on public.%I for insert to authenticated with check ((select public.es_admin()))',
      t || '_insert', t);
    execute format(
      'create policy %I on public.%I for update to authenticated using ((select public.es_admin())) with check ((select public.es_admin()))',
      t || '_update', t);
    execute format(
      'create policy %I on public.%I for delete to authenticated using ((select public.es_admin()))',
      t || '_delete', t);
  end loop;
end $$;

-- Catálogo y configuración: administración o especialista con perfil activo.
drop policy if exists cabinas_select on public.cabinas;
create policy cabinas_select on public.cabinas
for select to authenticated
using ((select public.es_admin()) or (select public.trabajador_actual()) is not null);

drop policy if exists categorias_servicio_select on public.categorias_servicio;
create policy categorias_servicio_select on public.categorias_servicio
for select to authenticated
using ((select public.es_admin()) or (select public.trabajador_actual()) is not null);

drop policy if exists servicios_select on public.servicios;
create policy servicios_select on public.servicios
for select to authenticated
using ((select public.es_admin()) or (select public.trabajador_actual()) is not null);

drop policy if exists configuracion_spa_select on public.configuracion_spa;
create policy configuracion_spa_select on public.configuracion_spa
for select to authenticated
using ((select public.es_admin()) or (select public.trabajador_actual()) is not null);

-- Agenda de la especialista: solo lo suyo.
drop policy if exists bloqueos_horario_worker_select on public.bloqueos_horario;
create policy bloqueos_horario_select on public.bloqueos_horario
for select to authenticated
using ((select public.es_admin()) or trabajador_id = (select public.trabajador_actual()));

drop policy if exists horarios_laborales_worker_select on public.horarios_laborales;
create policy horarios_laborales_select on public.horarios_laborales
for select to authenticated
using ((select public.es_admin()) or trabajador_id = (select public.trabajador_actual()));

drop policy if exists cita_servicios_worker_select on public.cita_servicios;
create policy cita_servicios_select on public.cita_servicios
for select to authenticated
using ((select public.es_admin()) or trabajador_id = (select public.trabajador_actual()));

drop policy if exists citas_worker_select on public.citas;
create policy citas_select on public.citas
for select to authenticated
using (
  (select public.es_admin())
  or exists (
    select 1 from public.cita_servicios cs
    where cs.cita_id = citas.id and cs.trabajador_id = (select public.trabajador_actual())
  )
);

drop policy if exists clientes_worker_select on public.clientes;
create policy clientes_select on public.clientes
for select to authenticated
using (
  (select public.es_admin())
  or exists (
    select 1 from public.citas c
    join public.cita_servicios cs on cs.cita_id = c.id
    where c.cliente_id = clientes.id and cs.trabajador_id = (select public.trabajador_actual())
  )
);

drop policy if exists pagos_worker_select on public.pagos;
create policy pagos_select on public.pagos
for select to authenticated
using (
  (select public.es_admin())
  or exists (
    select 1 from public.cita_servicios cs
    where cs.cita_id = pagos.cita_id and cs.trabajador_id = (select public.trabajador_actual())
  )
);

drop policy if exists pagos_personal_worker_select on public.pagos_personal;
create policy pagos_personal_select on public.pagos_personal
for select to authenticated
using ((select public.es_admin()) or trabajador_id = (select public.trabajador_actual()));

-- Ficha propia de la especialista (trabajador_actual() exige ficha y
-- perfil activos con rol trabajador, igual que la política anterior).
drop policy if exists trabajadores_own_select on public.trabajadores;
create policy trabajadores_select on public.trabajadores
for select to authenticated
using ((select public.es_admin()) or id = (select public.trabajador_actual()));

-- Perfil propio: cualquier cuenta lee el suyo (aunque esté inactivo, para
-- que la app pueda decir "tu cuenta no tiene un perfil activo").
drop policy if exists perfiles_select_own on public.perfiles;
create policy perfiles_select on public.perfiles
for select to authenticated
using ((select public.es_admin()) or id = (select auth.uid()));

-- Solicitudes de horario: la especialista lee y crea las suyas.
drop policy if exists solicitudes_horario_admin_all on public.solicitudes_horario;
drop policy if exists solicitudes_horario_worker_select on public.solicitudes_horario;
drop policy if exists solicitudes_horario_worker_insert on public.solicitudes_horario;

create policy solicitudes_horario_select on public.solicitudes_horario
for select to authenticated
using ((select public.es_admin()) or trabajador_id = (select public.trabajador_actual()));

create policy solicitudes_horario_insert on public.solicitudes_horario
for insert to authenticated
with check (
  (select public.es_admin())
  or (
    estado = 'pendiente'
    and revisado_por is null
    and revisado_en is null
    and respuesta_admin is null
    and reemplazo_trabajador_id is null
    and trabajador_id = (select public.trabajador_actual())
  )
);

create policy solicitudes_horario_update on public.solicitudes_horario
for update to authenticated
using ((select public.es_admin())) with check ((select public.es_admin()));

create policy solicitudes_horario_delete on public.solicitudes_horario
for delete to authenticated
using ((select public.es_admin()));

-- ---------------------------------------------------------------------------
-- 2. Índices de llaves foráneas
-- ---------------------------------------------------------------------------

create index if not exists idx_auditoria_usuario on public.auditoria (usuario_id);
create index if not exists idx_cita_servicios_trabajador_servicio on public.cita_servicios (trabajador_id, servicio_id);
create index if not exists idx_citas_creado_por on public.citas (creado_por);
create index if not exists idx_historial_citas_realizado_por on public.historial_citas (realizado_por);
create index if not exists idx_notas_atencion_cita on public.notas_atencion (cita_id);
create index if not exists idx_notas_atencion_creado_por on public.notas_atencion (creado_por);
create index if not exists idx_notas_atencion_trabajador on public.notas_atencion (trabajador_id);
create index if not exists idx_notificaciones_cita on public.notificaciones (cita_id);
create index if not exists idx_pagos_registrado_por on public.pagos (registrado_por);
create index if not exists idx_pagos_personal_registrado_por on public.pagos_personal (registrado_por);
create index if not exists idx_solicitudes_reemplazo on public.solicitudes_horario (reemplazo_trabajador_id);
create index if not exists idx_solicitudes_revisado_por on public.solicitudes_horario (revisado_por);
