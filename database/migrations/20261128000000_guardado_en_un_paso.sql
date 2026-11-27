-- Se aplica DESPUÉS de 20261127180000_correcciones_revision.sql.
-- No borra ni modifica datos.
--
-- 1. guardar_trabajador y guardar_promocion: la ficha con su jornada y sus
--    servicios (o la promoción con sus servicios) se guardan en una sola
--    transacción. Antes eran varias llamadas y, si se caía la conexión a la
--    mitad, la especialista quedaba sin jornada o la promoción sin servicios.
--    guardar_trabajador solo toca la cuenta vinculada (perfil_id) cuando la
--    app lo pide: una computadora con datos viejos ya no desvincula una
--    cuenta recién creada.
-- 2. cerrar_sesiones_usuario: la usa la función del servidor que restablece
--    contraseñas, para sacar de la cuenta a quien tuviera una sesión abierta.
--    Solo la puede llamar el servidor (service_role).
-- 3. Realtime deja de avisar los cambios de trabajador_servicio y
--    promocion_servicios: sus borrados llegaban a todas las cuentas con los
--    ids de otras especialistas. Guardar una ficha o una promoción ya avisa
--    por trabajadores y promociones.

-- ---------------------------------------------------------------------------
-- 1. Guardados en un paso
-- ---------------------------------------------------------------------------

create or replace function public.guardar_trabajador(
  p_id uuid,
  p_nombre text,
  p_telefono text,
  p_email text,
  p_puesto text,
  p_activo boolean,
  p_perfil_id uuid,
  p_cambiar_perfil boolean,
  p_hora_inicio time,
  p_hora_fin time,
  p_servicios uuid[]
)
returns void
language plpgsql
set search_path to ''
as $$
declare
  v_hoy date := (now() at time zone coalesce(
    (select zona_horaria from public.configuracion_spa limit 1),
    'America/Mexico_City'))::date;
begin
  if not public.es_admin() then
    raise exception 'Solo la administración edita especialistas';
  end if;

  insert into public.trabajadores (id, nombre, telefono, email, puesto, activo, perfil_id)
  values (p_id, btrim(p_nombre), p_telefono, p_email, p_puesto, p_activo,
          case when p_cambiar_perfil then p_perfil_id end)
  on conflict (id) do update
  set nombre = excluded.nombre,
      telefono = excluded.telefono,
      email = excluded.email,
      puesto = excluded.puesto,
      activo = excluded.activo,
      perfil_id = case when p_cambiar_perfil then excluded.perfil_id
                       else public.trabajadores.perfil_id end;

  -- Jornada: la app maneja una sola para los 7 días. Sin horas, se deja sin
  -- jornada propia (aplica la del spa).
  delete from public.horarios_laborales where trabajador_id = p_id;
  if p_hora_inicio is not null and p_hora_fin is not null then
    insert into public.horarios_laborales (trabajador_id, dia_semana, hora_inicio, hora_fin, vigente_desde)
    select p_id, d, p_hora_inicio, p_hora_fin, v_hoy from generate_series(1, 7) d;
  end if;

  -- Servicios: los que salen se desactivan (las citas pasadas los usan).
  insert into public.trabajador_servicio (trabajador_id, servicio_id, activo)
  select p_id, s, true from unnest(coalesce(p_servicios, '{}')) s
  on conflict (trabajador_id, servicio_id) do update set activo = true;
  update public.trabajador_servicio
  set activo = false
  where trabajador_id = p_id and not (servicio_id = any(coalesce(p_servicios, '{}')));
end $$;

create or replace function public.guardar_promocion(
  p_id uuid,
  p_nombre text,
  p_descripcion text,
  p_tipo text,
  p_precio_normal numeric,
  p_precio_final numeric,
  p_vigente_desde date,
  p_vigente_hasta date,
  p_estado text,
  p_condiciones text,
  p_servicios uuid[]
)
returns void
language plpgsql
set search_path to ''
as $$
begin
  if not public.es_admin() then
    raise exception 'Solo la administración edita promociones';
  end if;

  insert into public.promociones (id, nombre, descripcion, tipo, precio_normal, precio_final,
                                  vigente_desde, vigente_hasta, estado, condiciones)
  values (p_id, btrim(p_nombre), p_descripcion, p_tipo, p_precio_normal, p_precio_final,
          p_vigente_desde, p_vigente_hasta, p_estado, p_condiciones)
  on conflict (id) do update
  set nombre = excluded.nombre,
      descripcion = excluded.descripcion,
      tipo = excluded.tipo,
      precio_normal = excluded.precio_normal,
      precio_final = excluded.precio_final,
      vigente_desde = excluded.vigente_desde,
      vigente_hasta = excluded.vigente_hasta,
      estado = excluded.estado,
      condiciones = excluded.condiciones;

  delete from public.promocion_servicios where promocion_id = p_id;
  insert into public.promocion_servicios (promocion_id, servicio_id)
  select p_id, s from unnest(coalesce(p_servicios, '{}')) s;
end $$;

revoke execute on function
  public.guardar_trabajador(uuid, text, text, text, text, boolean, uuid, boolean, time, time, uuid[]),
  public.guardar_promocion(uuid, text, text, text, numeric, numeric, date, date, text, text, uuid[])
  from public, anon;
grant execute on function
  public.guardar_trabajador(uuid, text, text, text, text, boolean, uuid, boolean, time, time, uuid[]),
  public.guardar_promocion(uuid, text, text, text, numeric, numeric, date, date, text, text, uuid[])
  to authenticated;

-- ---------------------------------------------------------------------------
-- 2. Cerrar las sesiones de una cuenta (solo desde el servidor)
-- ---------------------------------------------------------------------------

create or replace function public.cerrar_sesiones_usuario(p_user_id uuid)
returns void
language sql security definer
set search_path to ''
as $$
  -- Borrar la sesión invalida sus refresh tokens: la cuenta queda fuera en
  -- cuanto venza su token de acceso (una hora como máximo).
  delete from auth.sessions where user_id = p_user_id;
$$;

revoke execute on function public.cerrar_sesiones_usuario(uuid) from public, anon, authenticated;
grant execute on function public.cerrar_sesiones_usuario(uuid) to service_role;

-- ---------------------------------------------------------------------------
-- 3. Realtime sin tablas de relación
-- ---------------------------------------------------------------------------

alter publication supabase_realtime drop table
  public.trabajador_servicio,
  public.promocion_servicios;
