-- Correcciones de la revisión completa (base de datos y seguridad).
-- Se aplica DESPUÉS de 20261127212222_estado_cita_y_edicion_sin_mover.sql.
-- No borra ni modifica datos.
--
-- 1. guardar_cita: una cita cerrada (finalizada, cancelada, no asistió)
--    solo admite cambiar clienta y notas; antes, editar una "no asistió"
--    fallaba siempre y una finalizada podía cambiar de precio u horario.
--    Tampoco deja el precio por debajo de lo ya cobrado, y conserva la
--    cabina si la app no la reconoce (cabina desactivada).
-- 2. resolver_solicitud: bloquea las citas antes de reasignarlas, en el
--    mismo orden que guardar_cita, para evitar bloqueos mutuos (deadlock) y
--    que una cita se inicie a mitad de la reasignación.
-- 3. validar_pago: anular un cobro bloquea la cita y no deja lo pagado en
--    negativo ni anula cobros de citas finalizadas.
-- 4. RLS de especialista: todas las políticas usan trabajador_actual()
--    (perfil activo, rol trabajador); la especialista no puede rellenar
--    campos de la administración al crear una solicitud; el catálogo solo
--    lo leen cuentas con perfil activo.
-- 5. Índices GiST para revisar traslapes de agenda y bloqueos.
-- 6. La hora real de término no puede ser anterior a la de inicio.

-- ---------------------------------------------------------------------------
-- 1. guardar_cita
-- ---------------------------------------------------------------------------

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
  v_pagado numeric;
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

  -- Cita cerrada: solo clienta y notas. El estado no se toca (la app
  -- muestra "no asistió" como cancelada y lo reenviaría distinto).
  if v.estado in ('finalizada', 'cancelada', 'no_asistio') then
    if cs.servicio_id is distinct from p_servicio_id
       or cs.trabajador_id is distinct from p_trabajador_id
       or cs.precio_acordado is distinct from p_precio
       or v.inicio <> p_inicio or v.fin <> p_fin then
      raise exception 'Una cita cerrada solo admite cambiar la clienta y las notas';
    end if;
    update public.citas set cliente_id = p_cliente_id, notas = p_notas where id = p_id;
    return;
  end if;

  -- El precio no puede quedar por debajo de lo ya cobrado.
  select coalesce(sum(case when tipo = 'reembolso' then -monto else monto end), 0)
  into v_pagado
  from public.pagos where cita_id = p_id and estado = 'registrado';
  if v_pagado > p_precio then
    raise exception 'El precio no puede quedar por debajo de lo ya cobrado (%)', v_pagado;
  end if;

  delete from public.cita_servicios where cita_id = p_id and id <> cs.id;

  if cs.id is not null
     and cs.servicio_id = p_servicio_id and cs.trabajador_id = p_trabajador_id
     and cs.inicio = p_inicio and cs.fin = p_fin and cs.precio_acordado = p_precio
     and v.inicio = p_inicio and v.fin = p_fin then
    -- Nada se mueve: solo datos de la cita.
    update public.citas
    set cabina_id = coalesce(p_cabina_id, v.cabina_id), cliente_id = p_cliente_id, notas = p_notas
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
    set inicio = p_inicio, fin = p_fin, cabina_id = coalesce(p_cabina_id, v.cabina_id),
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

-- ---------------------------------------------------------------------------
-- 2. resolver_solicitud
-- ---------------------------------------------------------------------------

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
    -- Primero las citas (como guardar_cita) y siempre en el mismo orden:
    -- así dos operaciones a la vez no se bloquean entre sí, y nadie inicia
    -- una cita mientras se reasigna.
    perform 1 from public.citas where id = any(p_citas) order by id for update;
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

-- ---------------------------------------------------------------------------
-- 3. validar_pago (se redefine completa: create or replace la dejaría como
--    security invoker si no se indica)
-- ---------------------------------------------------------------------------

create or replace function public.validar_pago()
returns trigger
language plpgsql security definer
set search_path to ''
as $$
declare v_estado text; v record;
begin
  if tg_op = 'UPDATE' then
    if new.cita_id <> old.cita_id or new.monto <> old.monto or new.tipo <> old.tipo then
      raise exception 'Un pago registrado no se edita: anúlalo y registra otro';
    end if;
    if old.estado = 'anulado' and new.estado <> 'anulado' then
      raise exception 'Un pago anulado no se puede reactivar';
    end if;
    if old.estado = 'registrado' and new.estado = 'anulado' and new.tipo <> 'reembolso' then
      -- Mismo bloqueo que al cobrar: serializa con cobros y reembolsos.
      select estado into v_estado from public.citas where id = new.cita_id for update;
      if v_estado = 'finalizada' then
        raise exception 'No se puede anular un cobro de una cita finalizada';
      end if;
      select * into v from public.saldo_cita(new.cita_id);
      if v.pagado - new.monto < 0 then
        raise exception 'Anular este cobro dejaría lo pagado en negativo: anula antes el reembolso';
      end if;
    end if;
    return new;
  end if;

  select estado into v_estado from public.citas where id = new.cita_id for update;
  if v_estado is null then raise exception 'La cita no existe'; end if;
  if new.estado <> 'registrado' then return new; end if;
  select * into v from public.saldo_cita(new.cita_id);
  if new.tipo = 'reembolso' then
    if new.monto > v.pagado then
      raise exception 'El reembolso supera lo cobrado (%)', v.pagado;
    end if;
  else
    if v_estado in ('finalizada', 'cancelada', 'no_asistio') then
      raise exception 'No se puede cobrar una cita cerrada';
    end if;
    if v.pagado + new.monto > v.total then
      raise exception 'El pago supera el saldo pendiente (%)', v.total - v.pagado;
    end if;
  end if;
  return new;
end $$;

-- ---------------------------------------------------------------------------
-- 4. RLS de especialista y catálogo
-- ---------------------------------------------------------------------------

drop policy if exists citas_worker_select on public.citas;
create policy citas_worker_select on public.citas
for select to authenticated
using (exists (
  select 1 from public.cita_servicios cs
  where cs.cita_id = citas.id and cs.trabajador_id = (select public.trabajador_actual())
));

drop policy if exists cita_servicios_worker_select on public.cita_servicios;
create policy cita_servicios_worker_select on public.cita_servicios
for select to authenticated
using (trabajador_id = (select public.trabajador_actual()));

drop policy if exists horarios_laborales_worker_select on public.horarios_laborales;
create policy horarios_laborales_worker_select on public.horarios_laborales
for select to authenticated
using (trabajador_id = (select public.trabajador_actual()));

drop policy if exists bloqueos_horario_worker_select on public.bloqueos_horario;
create policy bloqueos_horario_worker_select on public.bloqueos_horario
for select to authenticated
using (trabajador_id = (select public.trabajador_actual()));

drop policy if exists solicitudes_horario_worker_select on public.solicitudes_horario;
create policy solicitudes_horario_worker_select on public.solicitudes_horario
for select to authenticated
using (trabajador_id = (select public.trabajador_actual()));

-- La especialista no rellena la respuesta ni la revisión de la administración.
drop policy if exists solicitudes_horario_worker_insert on public.solicitudes_horario;
create policy solicitudes_horario_worker_insert on public.solicitudes_horario
for insert to authenticated
with check (
  estado = 'pendiente'
  and revisado_por is null
  and revisado_en is null
  and respuesta_admin is null
  and reemplazo_trabajador_id is null
  and trabajador_id = (select public.trabajador_actual())
);

-- Catálogo: solo cuentas con perfil activo (no cualquier registro de Auth).
drop policy if exists cabinas_select on public.cabinas;
create policy cabinas_select on public.cabinas
for select to authenticated
using ((select public.es_admin()) or (select public.trabajador_actual()) is not null);

drop policy if exists servicios_select on public.servicios;
create policy servicios_select on public.servicios
for select to authenticated
using ((select public.es_admin()) or (select public.trabajador_actual()) is not null);

drop policy if exists categorias_servicio_select on public.categorias_servicio;
create policy categorias_servicio_select on public.categorias_servicio
for select to authenticated
using ((select public.es_admin()) or (select public.trabajador_actual()) is not null);

drop policy if exists configuracion_spa_select on public.configuracion_spa;
create policy configuracion_spa_select on public.configuracion_spa
for select to authenticated
using ((select public.es_admin()) or (select public.trabajador_actual()) is not null);

-- ---------------------------------------------------------------------------
-- 5. Índices para traslapes (los usan los triggers de agenda)
-- ---------------------------------------------------------------------------

create index if not exists idx_cita_servicios_rango
  on public.cita_servicios using gist (trabajador_id, tstzrange(inicio, fin, '[)'));
create index if not exists idx_bloqueos_horario_rango
  on public.bloqueos_horario using gist (trabajador_id, tstzrange(inicio, fin, '[)'));

-- ---------------------------------------------------------------------------
-- 6. Horas reales coherentes (not valid: no revisa filas viejas)
-- ---------------------------------------------------------------------------

alter table public.citas
  add constraint citas_horas_reales_check
  check (fin_real is null or inicio_real is null or fin_real >= inicio_real) not valid;
