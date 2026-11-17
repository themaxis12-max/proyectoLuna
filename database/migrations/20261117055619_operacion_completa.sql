-- Fase 1: completa el esquema para que la app pueda guardar toda la
-- operación en Supabase.
--   1. Funciones de rol reutilizables (evitan recursión en RLS de perfiles).
--   2. Tablas nuevas: cabinas, promociones, pagos al personal.
--   3. Columnas que la app ya usa y la base no tenía.
--   4. Reglas en la base: cabinas sin traslape, transiciones de estado,
--      no finalizar con saldo, pagos sin exceder el total.
--   5. Historial de citas y auditoría automáticos.
--   6. Funciones para que la especialista inicie, finalice y cobre sus citas.
--   7. Políticas RLS para lo nuevo y lecturas que faltaban al trabajador.
-- No borra ni modifica datos existentes.

-- ---------------------------------------------------------------------------
-- 1. Funciones de rol
-- ---------------------------------------------------------------------------

create or replace function public.es_admin()
returns boolean
language sql stable security definer
set search_path to ''
as $$
  select exists (
    select 1 from public.perfiles p
    where p.id = (select auth.uid()) and p.rol = 'administrador' and p.activo
  );
$$;

-- Id en public.trabajadores de la especialista con sesión abierta (o null).
create or replace function public.trabajador_actual()
returns uuid
language sql stable security definer
set search_path to ''
as $$
  select t.id from public.trabajadores t
  join public.perfiles p on p.id = t.perfil_id
  where t.perfil_id = (select auth.uid())
    and t.activo and p.activo and p.rol = 'trabajador';
$$;

-- Administración o una especialista asignada a algún servicio de la cita.
create or replace function public.puede_atender_cita(p_cita_id uuid)
returns boolean
language sql stable security definer
set search_path to ''
as $$
  select public.es_admin() or exists (
    select 1 from public.cita_servicios cs
    where cs.cita_id = p_cita_id and cs.trabajador_id = public.trabajador_actual()
  );
$$;

-- Total acordado y total cobrado (pagos registrados menos reembolsos).
create or replace function public.saldo_cita(p_cita_id uuid, out total numeric, out pagado numeric)
language sql stable security definer
set search_path to ''
as $$
  select
    coalesce((select sum(cs.precio_acordado) from public.cita_servicios cs where cs.cita_id = p_cita_id), 0),
    coalesce((select sum(case when pg.tipo = 'reembolso' then -pg.monto else pg.monto end)
              from public.pagos pg where pg.cita_id = p_cita_id and pg.estado = 'registrado'), 0);
$$;

-- ---------------------------------------------------------------------------
-- 2. Tablas nuevas
-- ---------------------------------------------------------------------------

create table public.cabinas (
  id uuid default gen_random_uuid() not null,
  nombre text not null,
  descripcion text,
  orden smallint default 0 not null,
  activo boolean default true not null,
  creado_en timestamp with time zone default now() not null,
  constraint cabinas_pkey primary key (id),
  constraint cabinas_nombre_key unique (nombre),
  constraint cabinas_nombre_check check ((length(btrim(nombre)) > 0))
);
insert into public.cabinas (nombre, orden) values
  ('Cabina 1', 1), ('Cabina 2', 2), ('Cabina 3 - Suite', 3);

create table public.promociones (
  id uuid default gen_random_uuid() not null,
  nombre text not null,
  descripcion text,
  tipo text not null,
  precio_normal numeric(12,2) default 0 not null,
  precio_final numeric(12,2) not null,
  vigente_desde date not null,
  vigente_hasta date not null,
  estado text default 'activa' not null,
  condiciones text,
  creado_en timestamp with time zone default now() not null,
  constraint promociones_pkey primary key (id),
  constraint promociones_nombre_check check ((length(btrim(nombre)) > 0)),
  constraint promociones_tipo_check check (tipo in ('paquete', 'descuento_porcentaje', 'descuento_fijo', 'beneficio')),
  constraint promociones_precios_check check (precio_normal >= 0 and precio_final >= 0),
  constraint promociones_vigencia_check check (vigente_hasta >= vigente_desde),
  constraint promociones_estado_check check (estado in ('activa', 'programada', 'pausada', 'finalizada'))
);

create table public.promocion_servicios (
  promocion_id uuid not null,
  servicio_id uuid not null,
  constraint promocion_servicios_pkey primary key (promocion_id, servicio_id),
  constraint promocion_servicios_promocion_id_fkey foreign key (promocion_id) references public.promociones(id) on delete cascade,
  constraint promocion_servicios_servicio_id_fkey foreign key (servicio_id) references public.servicios(id)
);
create index idx_promocion_servicios_servicio on public.promocion_servicios (servicio_id);

create table public.pagos_personal (
  id uuid default gen_random_uuid() not null,
  trabajador_id uuid not null,
  concepto text not null,
  metodo text not null,
  monto numeric(12,2) not null,
  estado text default 'pagado' not null,
  fecha_pago timestamp with time zone default now() not null,
  registrado_por uuid,
  creado_en timestamp with time zone default now() not null,
  constraint pagos_personal_pkey primary key (id),
  constraint pagos_personal_concepto_check check ((length(btrim(concepto)) > 0)),
  constraint pagos_personal_metodo_check check (metodo in ('efectivo', 'transferencia')),
  constraint pagos_personal_monto_check check (monto > 0),
  constraint pagos_personal_estado_check check (estado in ('pagado', 'anulado')),
  constraint pagos_personal_trabajador_id_fkey foreign key (trabajador_id) references public.trabajadores(id),
  constraint pagos_personal_registrado_por_fkey foreign key (registrado_por) references public.perfiles(id) on delete set null
);
create index idx_pagos_personal_trabajador on public.pagos_personal (trabajador_id, fecha_pago desc);

alter table public.cabinas enable row level security;
alter table public.promociones enable row level security;
alter table public.promocion_servicios enable row level security;
alter table public.pagos_personal enable row level security;

-- ---------------------------------------------------------------------------
-- 3. Columnas nuevas
-- ---------------------------------------------------------------------------

alter table public.clientes
  add column alergias text,
  add column preferencias text;

alter table public.trabajadores
  add column puesto text,
  add column email text;

alter table public.citas
  add column cabina_id uuid references public.cabinas(id),
  add column motivo_cancelacion text,
  add column inicio_real timestamp with time zone,
  add column fin_real timestamp with time zone;
create index idx_citas_cabina on public.citas (cabina_id, inicio);

alter table public.pagos
  add column notas text;

alter table public.solicitudes_horario
  add column categoria text,
  add column respuesta_admin text,
  add column revisado_en timestamp with time zone,
  add column reemplazo_trabajador_id uuid references public.trabajadores(id);

-- ---------------------------------------------------------------------------
-- 4. Reglas de negocio en la base
-- ---------------------------------------------------------------------------

-- Una cabina no puede tener dos citas activas a la misma hora. Lo garantiza
-- Postgres aunque dos equipos agenden al mismo tiempo.
alter table public.citas
  add constraint citas_cabina_sin_traslape
  exclude using gist (cabina_id with =, tstzrange(inicio, fin, '[)') with &&)
  where (cabina_id is not null and estado in ('pendiente', 'confirmada', 'en_proceso'));

create or replace function public.validar_estado_cita()
returns trigger
language plpgsql
set search_path to ''
as $$
declare v record;
begin
  new.actualizado_en := now();
  if new.estado is distinct from old.estado then
    if old.estado in ('finalizada', 'cancelada', 'no_asistio') then
      raise exception 'La cita ya está cerrada';
    end if;
    if not (
      (old.estado = 'pendiente'  and new.estado in ('confirmada', 'cancelada', 'no_asistio')) or
      (old.estado = 'confirmada' and new.estado in ('pendiente', 'en_proceso', 'cancelada', 'no_asistio')) or
      (old.estado = 'en_proceso' and new.estado in ('finalizada', 'cancelada'))
    ) then
      raise exception 'No se puede pasar una cita de % a %', old.estado, new.estado;
    end if;
    if new.estado = 'en_proceso' and new.inicio_real is null then
      new.inicio_real := now();
    end if;
    if new.estado = 'finalizada' then
      select * into v from public.saldo_cita(new.id);
      if v.pagado < v.total then
        raise exception 'No se puede finalizar una cita con saldo pendiente (%)', v.total - v.pagado;
      end if;
      if new.fin_real is null then new.fin_real := now(); end if;
    end if;
  end if;
  return new;
end $$;

create trigger trg_validar_estado_cita
before update on public.citas
for each row execute function public.validar_estado_cita();

-- Pagos: no exceder el total, no cobrar citas cerradas, reembolsar solo lo
-- cobrado. El bloqueo de la cita serializa cobros simultáneos.
create or replace function public.validar_pago()
returns trigger
language plpgsql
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

create trigger trg_validar_pago
before insert or update on public.pagos
for each row execute function public.validar_pago();

-- ---------------------------------------------------------------------------
-- 5. Historial y auditoría automáticos
-- ---------------------------------------------------------------------------

create or replace function public.registrar_historial_cita()
returns trigger
language plpgsql security definer
set search_path to ''
as $$
declare v_accion text;
begin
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

create trigger trg_historial_cita
after insert or update on public.citas
for each row execute function public.registrar_historial_cita();

create or replace function public.registrar_auditoria()
returns trigger
language plpgsql security definer
set search_path to ''
as $$
begin
  insert into public.auditoria (tabla, registro_id, accion, usuario_id, datos_anteriores, datos_nuevos)
  values (
    tg_table_name,
    coalesce(to_jsonb(new) ->> 'id', to_jsonb(old) ->> 'id'),
    lower(tg_op),
    (select auth.uid()),
    case when tg_op <> 'INSERT' then to_jsonb(old) end,
    case when tg_op <> 'DELETE' then to_jsonb(new) end
  );
  return coalesce(new, old);
end $$;

create trigger trg_auditoria after insert or update or delete on public.citas
for each row execute function public.registrar_auditoria();
create trigger trg_auditoria after insert or update or delete on public.cita_servicios
for each row execute function public.registrar_auditoria();
create trigger trg_auditoria after insert or update or delete on public.pagos
for each row execute function public.registrar_auditoria();
create trigger trg_auditoria after insert or update or delete on public.pagos_personal
for each row execute function public.registrar_auditoria();
create trigger trg_auditoria after insert or update or delete on public.solicitudes_horario
for each row execute function public.registrar_auditoria();
create trigger trg_auditoria after update on public.perfiles
for each row execute function public.registrar_auditoria();

-- ---------------------------------------------------------------------------
-- 6. Acciones de la especialista (también las puede usar la administración)
-- ---------------------------------------------------------------------------

create or replace function public.iniciar_cita(p_cita_id uuid)
returns timestamp with time zone
language plpgsql security definer
set search_path to ''
as $$
declare v_ahora timestamptz := now();
begin
  if not public.puede_atender_cita(p_cita_id) then
    raise exception 'No tienes permiso sobre esta cita';
  end if;
  update public.citas set estado = 'en_proceso', inicio_real = v_ahora
  where id = p_cita_id and estado = 'confirmada';
  if not found then raise exception 'Solo se puede iniciar una cita confirmada'; end if;
  return v_ahora;
end $$;

create or replace function public.finalizar_cita(p_cita_id uuid)
returns timestamp with time zone
language plpgsql security definer
set search_path to ''
as $$
declare v_ahora timestamptz := now();
begin
  if not public.puede_atender_cita(p_cita_id) then
    raise exception 'No tienes permiso sobre esta cita';
  end if;
  update public.citas set estado = 'finalizada', fin_real = v_ahora
  where id = p_cita_id and estado = 'en_proceso';
  if not found then raise exception 'Solo se puede finalizar una cita en curso'; end if;
  return v_ahora;
end $$;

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
declare v_id uuid;
begin
  if not public.puede_atender_cita(p_cita_id) then
    raise exception 'No tienes permiso sobre esta cita';
  end if;
  if p_tipo = 'reembolso' and not public.es_admin() then
    raise exception 'Solo la administración registra reembolsos';
  end if;
  insert into public.pagos (cita_id, tipo, monto, metodo, referencia, notas, registrado_por)
  values (p_cita_id, p_tipo, p_monto, p_metodo, p_referencia, p_notas, (select auth.uid()))
  returning id into v_id;
  return v_id;
end $$;

-- Solo usuarios con sesión pueden llamar estas funciones.
revoke execute on function
  public.es_admin(), public.trabajador_actual(), public.puede_atender_cita(uuid),
  public.saldo_cita(uuid), public.iniciar_cita(uuid), public.finalizar_cita(uuid),
  public.registrar_pago(uuid, numeric, text, text, text, text)
  from public, anon;
grant execute on function
  public.es_admin(), public.trabajador_actual(), public.puede_atender_cita(uuid),
  public.saldo_cita(uuid), public.iniciar_cita(uuid), public.finalizar_cita(uuid),
  public.registrar_pago(uuid, numeric, text, text, text, text)
  to authenticated;
-- Funciones de trigger: nadie las llama directamente.
revoke execute on function
  public.validar_estado_cita(), public.validar_pago(),
  public.registrar_historial_cita(), public.registrar_auditoria()
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 7. Políticas RLS
-- ---------------------------------------------------------------------------

-- Administración: gestión completa de lo nuevo y de las cuentas.
create policy cabinas_admin_all on public.cabinas
  for all to authenticated using ((select public.es_admin())) with check ((select public.es_admin()));
create policy promociones_admin_all on public.promociones
  for all to authenticated using ((select public.es_admin())) with check ((select public.es_admin()));
create policy promocion_servicios_admin_all on public.promocion_servicios
  for all to authenticated using ((select public.es_admin())) with check ((select public.es_admin()));
create policy pagos_personal_admin_all on public.pagos_personal
  for all to authenticated using ((select public.es_admin())) with check ((select public.es_admin()));
create policy perfiles_admin_all on public.perfiles
  for all to authenticated using ((select public.es_admin())) with check ((select public.es_admin()));

-- Catálogo y configuración: lectura para cualquier cuenta con sesión.
create policy cabinas_select on public.cabinas
  for select to authenticated using (true);
create policy servicios_select on public.servicios
  for select to authenticated using (true);
create policy categorias_servicio_select on public.categorias_servicio
  for select to authenticated using (true);
create policy configuracion_spa_select on public.configuracion_spa
  for select to authenticated using (true);

-- Especialista: clientas y pagos de sus propias citas, y sus pagos de nómina.
create policy clientes_worker_select on public.clientes
  for select to authenticated using (exists (
    select 1 from public.citas c
    join public.cita_servicios cs on cs.cita_id = c.id
    where c.cliente_id = clientes.id and cs.trabajador_id = (select public.trabajador_actual())
  ));
create policy pagos_worker_select on public.pagos
  for select to authenticated using (exists (
    select 1 from public.cita_servicios cs
    where cs.cita_id = pagos.cita_id and cs.trabajador_id = (select public.trabajador_actual())
  ));
create policy pagos_personal_worker_select on public.pagos_personal
  for select to authenticated using (trabajador_id = (select public.trabajador_actual()));
