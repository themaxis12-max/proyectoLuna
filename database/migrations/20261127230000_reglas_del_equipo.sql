-- Reglas del negocio acordadas por el equipo (documento de pendientes).
-- No borra ni modifica datos existentes. Compatible con la versión anterior
-- de la app: lo nuevo es opcional para ella.
--
-- 1. Cobros en efectivo de la especialista "por validar": el cobro cuenta
--    para el saldo (puede finalizar la atención), pero la administración lo
--    confirma o lo rechaza después (resolver_cobro).
-- 2. Contraseña inicial obligatoria: perfiles.debe_cambiar_contrasena. Las
--    funciones del servidor lo activan al crear o restablecer la cuenta; la
--    app lo apaga con contrasena_cambiada() después del cambio.
-- 4. Nombres únicos de especialistas y servicios (sin distinguir mayúsculas
--    ni espacios al inicio o al final).
-- 5. Aprobar un permiso sin sustituta: las citas afectadas quedan "por
--    reasignar" hasta que se les cambie la especialista.
-- 9. Paquetes con sesiones por servicio: la promoción tipo paquete dice
--    cuántas sesiones incluye de cada servicio; se vende a un cliente
--    (vender_paquete) y cada cita puede usar una sesión
--    (usar_sesion_paquete). Cancelar la cita devuelve la sesión.

-- ---------------------------------------------------------------------------
-- 1. Cobros por validar
-- ---------------------------------------------------------------------------

alter table public.pagos drop constraint pagos_estado_check;
alter table public.pagos
  add constraint pagos_estado_check
  check (estado in ('registrado', 'por_validar', 'anulado'));
alter table public.pagos
  add column validado_por uuid references public.perfiles(id) on delete set null,
  add column validado_en timestamp with time zone;
create index idx_pagos_validado_por on public.pagos (validado_por);
create index idx_pagos_por_validar on public.pagos (cita_id) where estado = 'por_validar';

-- Lo cobrado cuenta lo registrado y lo que espera validación (un cobro
-- rechazado pasa a anulado y deja de contar).
create or replace function public.saldo_cita(p_cita_id uuid, out total numeric, out pagado numeric)
language sql stable security definer
set search_path to ''
as $$
  select
    coalesce((select sum(cs.precio_acordado) from public.cita_servicios cs where cs.cita_id = p_cita_id), 0),
    coalesce((select sum(case when pg.tipo = 'reembolso' then -pg.monto else pg.monto end)
              from public.pagos pg
              where pg.cita_id = p_cita_id and pg.estado in ('registrado', 'por_validar')), 0);
$$;

-- El efectivo que registra una especialista queda por validar.
create or replace function public.registrar_pago(
  p_cita_id uuid,
  p_monto numeric,
  p_metodo text,
  p_tipo text,
  p_referencia text default null,
  p_notas text default null
)
returns uuid
language plpgsql security definer
set search_path to ''
as $$
declare v_id uuid; v_admin boolean := public.es_admin();
begin
  if not public.puede_atender_cita(p_cita_id) then
    raise exception 'No tienes permiso sobre esta cita';
  end if;
  if p_tipo = 'reembolso' and not v_admin then
    raise exception 'Solo la administración registra reembolsos';
  end if;
  insert into public.pagos (cita_id, tipo, monto, metodo, referencia, notas, registrado_por, estado)
  values (p_cita_id, p_tipo, p_monto, p_metodo, p_referencia, p_notas, (select auth.uid()),
          case when not v_admin and p_metodo = 'efectivo' then 'por_validar' else 'registrado' end)
  returning id into v_id;
  return v_id;
end $$;

-- Validaciones de pagos: igual que antes, más los cobros por validar.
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
    if old.estado = 'registrado' and new.estado = 'por_validar' then
      raise exception 'Un pago confirmado no vuelve a quedar por validar';
    end if;
    -- Anular un cobro confirmado: misma regla que antes. Rechazar uno por
    -- validar se permite siempre (el efectivo no llegó a caja).
    if old.estado = 'registrado' and new.estado = 'anulado' and new.tipo <> 'reembolso' then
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
  if new.estado = 'anulado' then return new; end if;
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

-- La administración confirma (el efectivo llegó) o rechaza un cobro.
create or replace function public.resolver_cobro(p_pago_id uuid, p_aprobar boolean)
returns void
language plpgsql
set search_path to ''
as $$
begin
  if not public.es_admin() then
    raise exception 'Solo la administración valida cobros';
  end if;
  update public.pagos
  set estado = case when p_aprobar then 'registrado' else 'anulado' end,
      validado_por = (select auth.uid()),
      validado_en = now()
  where id = p_pago_id and estado = 'por_validar';
  if not found then raise exception 'Ese cobro ya no está por validar'; end if;
end $$;

-- ---------------------------------------------------------------------------
-- 2. Contraseña inicial obligatoria
-- ---------------------------------------------------------------------------

alter table public.perfiles
  add column debe_cambiar_contrasena boolean default false not null;

create or replace function public.contrasena_cambiada()
returns void
language sql security definer
set search_path to ''
as $$
  update public.perfiles set debe_cambiar_contrasena = false
  where id = (select auth.uid()) and debe_cambiar_contrasena;
$$;

-- ---------------------------------------------------------------------------
-- 4. Nombres únicos
-- ---------------------------------------------------------------------------

create unique index trabajadores_nombre_unico on public.trabajadores (lower(btrim(nombre)));
create unique index servicios_nombre_unico on public.servicios (lower(btrim(nombre)));

-- ---------------------------------------------------------------------------
-- 5. Citas por reasignar
-- ---------------------------------------------------------------------------

alter table public.citas
  add column por_reasignar boolean default false not null;
create index idx_citas_por_reasignar on public.citas (inicio) where por_reasignar;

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

  if p_aprobar and coalesce(array_length(p_citas, 1), 0) > 0 then
    -- Primero las citas y siempre en el mismo orden (sin bloqueos mutuos).
    perform 1 from public.citas where id = any(p_citas) order by id for update;
    select nombre into v_nombre from public.trabajadores where id = s.trabajador_id;
    if p_reemplazo is not null then
      -- Una atención ya iniciada o cerrada no cambia de especialista.
      update public.cita_servicios cs set trabajador_id = p_reemplazo
      from public.citas c
      where c.id = cs.cita_id and cs.cita_id = any(p_citas)
        and cs.trabajador_id = s.trabajador_id
        and c.estado in ('pendiente', 'confirmada');
      update public.citas
      set notas = concat_ws(' ', nullif(notas, ''),
            format('[Reasignada por permiso de %s: %s]', v_nombre, coalesce(s.categoria, s.tipo))),
          por_reasignar = false
      where id = any(p_citas) and estado in ('pendiente', 'confirmada');
    else
      -- Sin sustituta: quedan marcadas para reasignarlas después.
      update public.citas
      set notas = concat_ws(' ', nullif(notas, ''),
            format('[Por reasignar: permiso de %s]', v_nombre)),
          por_reasignar = true
      where id = any(p_citas) and estado in ('pendiente', 'confirmada');
    end if;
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

-- guardar_cita: igual que en correcciones_revision; además, cambiar la
-- especialista quita la marca "por reasignar".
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

  select * into cs from public.cita_servicios
  where cita_id = p_id order by inicio, id limit 1;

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

  select coalesce(sum(case when tipo = 'reembolso' then -monto else monto end), 0)
  into v_pagado
  from public.pagos where cita_id = p_id and estado in ('registrado', 'por_validar');
  if v_pagado > p_precio then
    raise exception 'El precio no puede quedar por debajo de lo ya cobrado (%)', v_pagado;
  end if;

  delete from public.cita_servicios where cita_id = p_id and id <> cs.id;

  if cs.id is not null
     and cs.servicio_id = p_servicio_id and cs.trabajador_id = p_trabajador_id
     and cs.inicio = p_inicio and cs.fin = p_fin and cs.precio_acordado = p_precio
     and v.inicio = p_inicio and v.fin = p_fin then
    update public.citas
    set cabina_id = coalesce(p_cabina_id, v.cabina_id), cliente_id = p_cliente_id, notas = p_notas
    where id = p_id;
  else
    perform set_config('luna.sin_historial', '1', true);
    update public.citas
    set inicio = least(v.inicio, p_inicio), fin = greatest(v.fin, p_fin), cabina_id = null
    where id = p_id;
    if cs.id is null then
      insert into public.cita_servicios (cita_id, servicio_id, trabajador_id, inicio, fin, precio_acordado, duracion_min)
      values (p_id, p_servicio_id, p_trabajador_id, p_inicio, p_fin, p_precio, v_duracion);
    else
      update public.cita_servicios
      set servicio_id = p_servicio_id, trabajador_id = p_trabajador_id,
          inicio = p_inicio, fin = p_fin, precio_acordado = p_precio, duracion_min = v_duracion
      where id = cs.id;
    end if;
    update public.citas
    set inicio = p_inicio, fin = p_fin, cabina_id = coalesce(p_cabina_id, v.cabina_id),
        cliente_id = p_cliente_id, notas = p_notas,
        por_reasignar = case when cs.trabajador_id is distinct from p_trabajador_id
                             then false else por_reasignar end
    where id = p_id;
    perform set_config('luna.sin_historial', '', true);

    if v.inicio is distinct from p_inicio or v.fin is distinct from p_fin then
      insert into public.historial_citas (cita_id, accion, estado_anterior, estado_nuevo, detalle, realizado_por)
      values (p_id, 'reprogramada', v.estado, v.estado,
              jsonb_build_object('inicio_anterior', v.inicio, 'fin_anterior', v.fin),
              (select auth.uid()));
    end if;
  end if;

  if p_estado is distinct from v.estado then
    update public.citas set estado = p_estado where id = p_id;
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- 9. Paquetes con sesiones por servicio
-- ---------------------------------------------------------------------------

alter table public.promocion_servicios
  add column sesiones integer default 1 not null,
  add constraint promocion_servicios_sesiones_check check (sesiones > 0);

-- guardar_promocion recibe además las sesiones de cada servicio (mismo
-- orden que p_servicios). Sin ellas, una sesión por servicio, como antes.
drop function public.guardar_promocion(uuid, text, text, text, numeric, numeric, date, date, text, text, uuid[]);
create function public.guardar_promocion(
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
  p_servicios uuid[],
  p_sesiones integer[] default null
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
  insert into public.promocion_servicios (promocion_id, servicio_id, sesiones)
  select p_id, s.servicio, greatest(coalesce(p_sesiones[s.n], 1), 1)
  from unnest(coalesce(p_servicios, '{}')) with ordinality as s(servicio, n);
end $$;

revoke execute on function
  public.guardar_promocion(uuid, text, text, text, numeric, numeric, date, date, text, text, uuid[], integer[])
  from public, anon;
grant execute on function
  public.guardar_promocion(uuid, text, text, text, numeric, numeric, date, date, text, text, uuid[], integer[])
  to authenticated;

-- Paquete vendido a un cliente, con las sesiones que incluía al venderse
-- (si después cambia la promoción, lo vendido no cambia).
create table public.paquetes_cliente (
  id uuid default gen_random_uuid() not null,
  cliente_id uuid not null,
  promocion_id uuid,
  nombre text not null,
  precio numeric(12,2) not null,
  metodo text not null,
  referencia text,
  estado text default 'activo' not null,
  vendido_por uuid,
  vendido_en timestamp with time zone default now() not null,
  constraint paquetes_cliente_pkey primary key (id),
  constraint paquetes_cliente_precio_check check (precio >= 0),
  constraint paquetes_cliente_metodo_check check (metodo in ('efectivo', 'transferencia', 'tarjeta', 'otro')),
  constraint paquetes_cliente_estado_check check (estado in ('activo', 'anulado')),
  constraint paquetes_cliente_cliente_id_fkey foreign key (cliente_id) references public.clientes(id),
  constraint paquetes_cliente_promocion_id_fkey foreign key (promocion_id) references public.promociones(id) on delete set null,
  constraint paquetes_cliente_vendido_por_fkey foreign key (vendido_por) references public.perfiles(id) on delete set null
);
create index idx_paquetes_cliente_cliente on public.paquetes_cliente (cliente_id);
create index idx_paquetes_cliente_promocion on public.paquetes_cliente (promocion_id);
create index idx_paquetes_cliente_vendido_por on public.paquetes_cliente (vendido_por);

create table public.paquete_cliente_servicios (
  paquete_id uuid not null,
  servicio_id uuid not null,
  sesiones integer not null,
  constraint paquete_cliente_servicios_pkey primary key (paquete_id, servicio_id),
  constraint paquete_cliente_servicios_sesiones_check check (sesiones > 0),
  constraint paquete_cliente_servicios_paquete_id_fkey foreign key (paquete_id) references public.paquetes_cliente(id) on delete cascade,
  constraint paquete_cliente_servicios_servicio_id_fkey foreign key (servicio_id) references public.servicios(id)
);
create index idx_paquete_cliente_servicios_servicio on public.paquete_cliente_servicios (servicio_id);

-- Cada cita usa como máximo una sesión de un paquete.
create table public.paquete_consumos (
  id uuid default gen_random_uuid() not null,
  paquete_id uuid not null,
  servicio_id uuid not null,
  cita_id uuid not null,
  creado_en timestamp with time zone default now() not null,
  constraint paquete_consumos_pkey primary key (id),
  constraint paquete_consumos_cita_id_key unique (cita_id),
  constraint paquete_consumos_paquete_id_fkey foreign key (paquete_id) references public.paquetes_cliente(id),
  constraint paquete_consumos_servicio_id_fkey foreign key (servicio_id) references public.servicios(id),
  constraint paquete_consumos_cita_id_fkey foreign key (cita_id) references public.citas(id) on delete cascade
);
create index idx_paquete_consumos_paquete on public.paquete_consumos (paquete_id, servicio_id);
create index idx_paquete_consumos_servicio on public.paquete_consumos (servicio_id);

alter table public.paquetes_cliente enable row level security;
alter table public.paquete_cliente_servicios enable row level security;
alter table public.paquete_consumos enable row level security;

create policy paquetes_cliente_admin_all on public.paquetes_cliente
  for all to authenticated using ((select public.es_admin())) with check ((select public.es_admin()));
create policy paquete_cliente_servicios_admin_all on public.paquete_cliente_servicios
  for all to authenticated using ((select public.es_admin())) with check ((select public.es_admin()));
create policy paquete_consumos_admin_all on public.paquete_consumos
  for all to authenticated using ((select public.es_admin())) with check ((select public.es_admin()));

create trigger trg_auditoria after insert or update or delete on public.paquetes_cliente
for each row execute function public.registrar_auditoria();

-- Vende la promoción (tipo paquete y activa) al cliente.
create or replace function public.vender_paquete(
  p_id uuid,
  p_cliente_id uuid,
  p_promocion_id uuid,
  p_metodo text,
  p_referencia text default null
)
returns void
language plpgsql
set search_path to ''
as $$
declare pr public.promociones%rowtype;
begin
  if not public.es_admin() then
    raise exception 'Solo la administración vende paquetes';
  end if;
  select * into pr from public.promociones where id = p_promocion_id;
  if not found or pr.tipo <> 'paquete' then
    raise exception 'La promoción no es un paquete de servicios';
  end if;
  if pr.estado <> 'activa' then
    raise exception 'El paquete no está activo';
  end if;
  if not exists (select 1 from public.promocion_servicios where promocion_id = p_promocion_id) then
    raise exception 'El paquete no tiene servicios';
  end if;
  insert into public.paquetes_cliente (id, cliente_id, promocion_id, nombre, precio, metodo, referencia, vendido_por)
  values (p_id, p_cliente_id, p_promocion_id, pr.nombre, pr.precio_final, p_metodo, p_referencia, (select auth.uid()));
  insert into public.paquete_cliente_servicios (paquete_id, servicio_id, sesiones)
  select p_id, servicio_id, sesiones from public.promocion_servicios where promocion_id = p_promocion_id;
end $$;

-- La cita usa una sesión del paquete (mismo cliente, servicio incluido y
-- con sesiones disponibles). Llamarla con p_paquete_id null libera la sesión.
create or replace function public.usar_sesion_paquete(p_cita_id uuid, p_paquete_id uuid)
returns void
language plpgsql
set search_path to ''
as $$
declare v_cliente uuid; v_servicio uuid; v_incluidas integer; v_usadas integer; v_estado text;
begin
  if not public.es_admin() then
    raise exception 'Solo la administración aplica paquetes';
  end if;
  delete from public.paquete_consumos where cita_id = p_cita_id;
  if p_paquete_id is null then return; end if;

  select c.cliente_id, cs.servicio_id into v_cliente, v_servicio
  from public.citas c
  join public.cita_servicios cs on cs.cita_id = c.id
  where c.id = p_cita_id
  order by cs.inicio limit 1;
  if v_cliente is null then raise exception 'La cita no existe'; end if;

  -- Bloquea el paquete: dos citas a la vez no gastan la misma sesión.
  select estado into v_estado from public.paquetes_cliente
  where id = p_paquete_id and cliente_id = v_cliente for update;
  if v_estado is null then raise exception 'El paquete no es de este cliente'; end if;
  if v_estado <> 'activo' then raise exception 'El paquete está anulado'; end if;

  select sesiones into v_incluidas from public.paquete_cliente_servicios
  where paquete_id = p_paquete_id and servicio_id = v_servicio;
  if v_incluidas is null then raise exception 'El paquete no incluye este servicio'; end if;
  select count(*) into v_usadas from public.paquete_consumos
  where paquete_id = p_paquete_id and servicio_id = v_servicio;
  if v_usadas >= v_incluidas then
    raise exception 'El paquete ya no tiene sesiones de este servicio';
  end if;

  insert into public.paquete_consumos (paquete_id, servicio_id, cita_id)
  values (p_paquete_id, v_servicio, p_cita_id);
end $$;

-- Cancelar la cita devuelve la sesión (si no asistió, la sesión se pierde).
create or replace function public.liberar_sesion_cancelada()
returns trigger
language plpgsql security definer
set search_path to ''
as $$
begin
  if new.estado = 'cancelada' and old.estado is distinct from 'cancelada' then
    delete from public.paquete_consumos where cita_id = new.id;
  end if;
  return new;
end $$;

create trigger trg_liberar_sesion_cancelada
after update of estado on public.citas
for each row execute function public.liberar_sesion_cancelada();

revoke execute on function
  public.resolver_cobro(uuid, boolean), public.contrasena_cambiada(),
  public.vender_paquete(uuid, uuid, uuid, text, text),
  public.usar_sesion_paquete(uuid, uuid)
  from public, anon;
grant execute on function
  public.resolver_cobro(uuid, boolean), public.contrasena_cambiada(),
  public.vender_paquete(uuid, uuid, uuid, text, text),
  public.usar_sesion_paquete(uuid, uuid)
  to authenticated;
revoke execute on function public.liberar_sesion_cancelada() from public, anon, authenticated;

alter publication supabase_realtime add table public.paquetes_cliente, public.paquete_consumos;
