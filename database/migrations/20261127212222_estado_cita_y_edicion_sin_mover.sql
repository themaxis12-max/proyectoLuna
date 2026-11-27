-- Correcciones tras revisar la conexión de la app con Supabase.
--
-- 1. cambiar_estado_cita: la especialista no tiene permiso de UPDATE sobre
--    citas (RLS solo de administración), así que sus cambios de estado
--    (Pendiente ↔ Confirmada, o la confirmación al liquidar) no se
--    guardaban y no daban error. Esta función valida que la cita sea suya y
--    limita qué puede cambiar; la administración puede todo lo que acepte el
--    trigger validar_estado_cita.
-- 2. guardar_cita: si la edición no mueve el servicio (misma especialista,
--    servicio, horario y precio) ya no reescribe cita_servicios. Antes,
--    editar solo las notas o la clienta de una cita que quedó dentro de un
--    permiso aprobado fallaba con "Conflicto: horario bloqueado".

create or replace function public.cambiar_estado_cita(
  p_cita_id uuid,
  p_estado text,
  p_motivo text default null
)
returns void
language plpgsql security definer
set search_path to ''
as $$
declare v_actual text;
begin
  if not public.puede_atender_cita(p_cita_id) then
    raise exception 'No tienes permiso sobre esta cita';
  end if;
  select estado into v_actual from public.citas where id = p_cita_id for update;
  if v_actual is null then raise exception 'La cita no existe'; end if;
  -- Iniciar y finalizar tienen sus propias funciones (registran la hora
  -- real); cancelar queda para la administración.
  if not public.es_admin() and not (
    (v_actual = 'pendiente' and p_estado = 'confirmada') or
    (v_actual = 'confirmada' and p_estado = 'pendiente')
  ) then
    raise exception 'Solo la administración puede hacer este cambio de estado';
  end if;
  update public.citas
  set estado = p_estado,
      motivo_cancelacion = case when p_estado = 'cancelada'
        then coalesce(p_motivo, motivo_cancelacion) else motivo_cancelacion end
  where id = p_cita_id;
end $$;

revoke execute on function public.cambiar_estado_cita(uuid, text, text) from public, anon;
grant execute on function public.cambiar_estado_cita(uuid, text, text) to authenticated;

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
  cs public.cita_servicios%rowtype;
  v_duracion integer := (extract(epoch from (p_fin - p_inicio)) / 60)::integer;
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
  select * into cs from public.cita_servicios
  where cita_id = p_id order by inicio, id limit 1;
  delete from public.cita_servicios where cita_id = p_id and id <> cs.id;

  if cs.id is not null
     and cs.servicio_id = p_servicio_id and cs.trabajador_id = p_trabajador_id
     and cs.inicio = p_inicio and cs.fin = p_fin and cs.precio_acordado = p_precio
     and v.inicio = p_inicio and v.fin = p_fin then
    -- Nada se mueve: solo datos de la cita.
    update public.citas
    set cabina_id = p_cabina_id, cliente_id = p_cliente_id, notas = p_notas
    where id = p_id;
  else
    perform set_config('luna.sin_historial', '1', true);
    -- 1. Ampliar la cita para cubrir el horario viejo y el nuevo. La cabina
    --    se suelta mientras tanto para no chocar por el rango ampliado.
    update public.citas
    set inicio = least(v.inicio, p_inicio), fin = greatest(v.fin, p_fin), cabina_id = null
    where id = p_id;
    -- 2. Mover el servicio (el trigger valida especialista, choques y bloqueos).
    if cs.id is null then
      insert into public.cita_servicios (cita_id, servicio_id, trabajador_id, inicio, fin, precio_acordado, duracion_min)
      values (p_id, p_servicio_id, p_trabajador_id, p_inicio, p_fin, p_precio, v_duracion);
    else
      update public.cita_servicios
      set servicio_id = p_servicio_id, trabajador_id = p_trabajador_id,
          inicio = p_inicio, fin = p_fin, precio_acordado = p_precio, duracion_min = v_duracion
      where id = cs.id;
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
  end if;

  -- 4. El estado va aparte para que el trigger valide la transición.
  if p_estado is distinct from v.estado then
    update public.citas set estado = p_estado where id = p_id;
  end if;
end $$;
