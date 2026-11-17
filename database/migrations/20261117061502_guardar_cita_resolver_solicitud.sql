-- Operaciones de varios pasos que deben ocurrir completas o no ocurrir.
--
-- guardar_cita: crea o edita una cita con su servicio en una sola llamada.
--   Al mover una cita, la cita y su servicio no se pueden actualizar por
--   separado: el trigger exige que el servicio quede dentro del horario de
--   la cita en todo momento. Por eso primero se amplía la cita para cubrir
--   el horario viejo y el nuevo, luego se mueve el servicio y al final se
--   deja la cita en su horario definitivo.
-- resolver_solicitud: aprueba o rechaza un permiso; al aprobar reasigna las
--   citas afectadas a la sustituta y bloquea la agenda de la solicitante.
-- Ambas corren con los permisos de quien llama (RLS de administración).

-- El historial se puede silenciar dentro de guardar_cita, que registra una
-- sola entrada "reprogramada" en vez de una por cada paso intermedio.
create or replace function public.registrar_historial_cita()
returns trigger
language plpgsql security definer
set search_path to ''
as $$
declare v_accion text;
begin
  if coalesce(current_setting('luna.sin_historial', true), '') = '1' then
    return new;
  end if;
  if tg_op = 'INSERT' then
    v_accion := 'creada';
  elsif new.estado is distinct from old.estado then
    v_accion := case new.estado
      when 'confirmada' then 'confirmada'
      when 'en_proceso' then 'iniciada'
      when 'finalizada' then 'finalizada'
      when 'cancelada' then 'cancelada'
      else 'otro' end;
  elsif new.inicio is distinct from old.inicio or new.fin is distinct from old.fin then
    v_accion := 'reprogramada';
  else
    return new;
  end if;
  insert into public.historial_citas (cita_id, accion, estado_anterior, estado_nuevo, detalle, realizado_por)
  values (
    new.id, v_accion,
    case when tg_op = 'UPDATE' then old.estado end,
    new.estado,
    case when tg_op = 'UPDATE' and v_accion = 'reprogramada'
      then jsonb_build_object('inicio_anterior', old.inicio, 'fin_anterior', old.fin)
      when v_accion = 'cancelada' then jsonb_build_object('motivo', new.motivo_cancelacion)
      else '{}'::jsonb end,
    (select auth.uid())
  );
  return new;
end $$;

create or replace function public.guardar_cita(
  p_id uuid,
  p_cliente_id uuid,
  p_servicio_id uuid,
  p_trabajador_id uuid,
  p_cabina_id uuid,
  p_inicio timestamp with time zone,
  p_fin timestamp with time zone,
  p_precio numeric,
  p_estado text,
  p_notas text default null
)
returns void
language plpgsql
set search_path to ''
as $$
declare
  v public.citas%rowtype;
  v_duracion integer := (extract(epoch from (p_fin - p_inicio)) / 60)::integer;
  v_servicio uuid;
begin
  if not public.es_admin() then
    raise exception 'Solo la administración agenda o edita citas';
  end if;

  select * into v from public.citas where id = p_id for update;

  if not found then
    if p_estado not in ('pendiente', 'confirmada') then
      raise exception 'Una cita nueva debe quedar pendiente o confirmada';
    end if;
    insert into public.citas (id, cliente_id, estado, inicio, fin, cabina_id, notas, creado_por)
    values (p_id, p_cliente_id, p_estado, p_inicio, p_fin, p_cabina_id, p_notas, (select auth.uid()));
    insert into public.cita_servicios (cita_id, servicio_id, trabajador_id, inicio, fin, precio_acordado, duracion_min)
    values (p_id, p_servicio_id, p_trabajador_id, p_inicio, p_fin, p_precio, v_duracion);
    return;
  end if;

  -- La app maneja un servicio por cita: se conserva el primero.
  select id into v_servicio from public.cita_servicios
  where cita_id = p_id order by inicio, id limit 1;
  delete from public.cita_servicios where cita_id = p_id and id <> v_servicio;

  perform set_config('luna.sin_historial', '1', true);
  -- 1. Ampliar la cita para cubrir el horario viejo y el nuevo. La cabina se
  --    suelta mientras tanto para no chocar con otra cita por el rango ampliado.
  update public.citas
  set inicio = least(v.inicio, p_inicio), fin = greatest(v.fin, p_fin), cabina_id = null
  where id = p_id;
  -- 2. Mover el servicio (el trigger valida especialista, choques y bloqueos).
  if v_servicio is null then
    insert into public.cita_servicios (cita_id, servicio_id, trabajador_id, inicio, fin, precio_acordado, duracion_min)
    values (p_id, p_servicio_id, p_trabajador_id, p_inicio, p_fin, p_precio, v_duracion);
  else
    update public.cita_servicios
    set servicio_id = p_servicio_id, trabajador_id = p_trabajador_id,
        inicio = p_inicio, fin = p_fin, precio_acordado = p_precio, duracion_min = v_duracion
    where id = v_servicio;
  end if;
  -- 3. Horario, cabina y datos definitivos.
  update public.citas
  set inicio = p_inicio, fin = p_fin, cabina_id = p_cabina_id,
      cliente_id = p_cliente_id, notas = p_notas
  where id = p_id;
  perform set_config('luna.sin_historial', '', true);

  if v.inicio is distinct from p_inicio or v.fin is distinct from p_fin then
    insert into public.historial_citas (cita_id, accion, estado_anterior, estado_nuevo, detalle, realizado_por)
    values (p_id, 'reprogramada', v.estado, v.estado,
            jsonb_build_object('inicio_anterior', v.inicio, 'fin_anterior', v.fin),
            (select auth.uid()));
  end if;

  -- 4. El estado va aparte para que el trigger valide la transición.
  if p_estado is distinct from v.estado then
    update public.citas set estado = p_estado where id = p_id;
  end if;
end $$;

create or replace function public.resolver_solicitud(
  p_id uuid,
  p_aprobar boolean,
  p_respuesta text default null,
  p_reemplazo uuid default null,
  p_citas uuid[] default '{}'
)
returns void
language plpgsql
set search_path to ''
as $$
declare s public.solicitudes_horario%rowtype; v_nombre text;
begin
  if not public.es_admin() then
    raise exception 'Solo la administración resuelve solicitudes';
  end if;
  select * into s from public.solicitudes_horario where id = p_id for update;
  if not found then raise exception 'La solicitud no existe'; end if;
  if s.estado <> 'pendiente' then raise exception 'La solicitud ya fue resuelta'; end if;

  if p_aprobar and p_reemplazo is not null then
    select nombre into v_nombre from public.trabajadores where id = s.trabajador_id;
    -- Una atención ya iniciada o cerrada no cambia de especialista.
    update public.cita_servicios cs set trabajador_id = p_reemplazo
    from public.citas c
    where c.id = cs.cita_id and cs.cita_id = any(p_citas)
      and cs.trabajador_id = s.trabajador_id
      and c.estado in ('pendiente', 'confirmada');
    update public.citas
    set notas = concat_ws(' ', nullif(notas, ''),
      format('[Reasignada por permiso de %s: %s]', v_nombre, coalesce(s.categoria, s.tipo)))
    where id = any(p_citas) and estado in ('pendiente', 'confirmada');
  end if;

  update public.solicitudes_horario
  set estado = case when p_aprobar then 'aprobada' else 'rechazada' end,
      revisado_por = (select auth.uid()),
      revisado_en = now(),
      respuesta_admin = p_respuesta,
      reemplazo_trabajador_id = case when p_aprobar then p_reemplazo end
  where id = p_id;

  -- El permiso aprobado bloquea la agenda: no se le pueden asignar citas nuevas.
  if p_aprobar then
    insert into public.bloqueos_horario (trabajador_id, inicio, fin, motivo)
    values (s.trabajador_id, s.inicio, s.fin, coalesce(s.categoria, s.tipo));
  end if;
end $$;

revoke execute on function
  public.guardar_cita(uuid, uuid, uuid, uuid, uuid, timestamptz, timestamptz, numeric, text, text),
  public.resolver_solicitud(uuid, boolean, text, uuid, uuid[])
  from public, anon;
grant execute on function
  public.guardar_cita(uuid, uuid, uuid, uuid, uuid, timestamptz, timestamptz, numeric, text, text),
  public.resolver_solicitud(uuid, boolean, text, uuid, uuid[])
  to authenticated;
