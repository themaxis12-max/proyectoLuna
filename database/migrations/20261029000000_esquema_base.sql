-- Esquema base de Luna Spa.
-- Reconstruido el 2026-11-16 a partir del proyecto remoto (las tablas se
-- crearon desde el panel de Supabase, fuera del historial de migraciones).
-- En el proyecto remoto ya existe: NO volver a aplicarlo ahí. Sirve para
-- recrear la base en un proyecto nuevo o de pruebas.

create extension if not exists btree_gist;  -- en el remoto vive en public
create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------------
-- Tablas
-- ---------------------------------------------------------------------------

create table public.perfiles (
  id uuid not null,
  nombre text not null,
  rol text default 'trabajador'::text not null,
  activo boolean default true not null,
  creado_en timestamp with time zone default now() not null,
  constraint perfiles_pkey primary key (id),
  constraint perfiles_nombre_check check ((length(btrim(nombre)) > 0)),
  constraint perfiles_rol_check check ((rol = any (array['administrador'::text, 'recepcion'::text, 'trabajador'::text]))),
  constraint perfiles_id_fkey foreign key (id) references auth.users(id) on delete cascade
);

create table public.trabajadores (
  id uuid default gen_random_uuid() not null,
  perfil_id uuid,
  nombre text not null,
  telefono text,
  activo boolean default true not null,
  fecha_ingreso date,
  creado_en timestamp with time zone default now() not null,
  constraint trabajadores_pkey primary key (id),
  constraint trabajadores_perfil_id_key unique (perfil_id),
  constraint trabajadores_nombre_check check ((length(btrim(nombre)) > 0)),
  constraint trabajadores_perfil_id_fkey foreign key (perfil_id) references public.perfiles(id) on delete set null
);

create table public.clientes (
  id uuid default gen_random_uuid() not null,
  nombre text not null,
  telefono text,
  email text,
  notas text,
  activo boolean default true not null,
  creado_en timestamp with time zone default now() not null,
  constraint clientes_pkey primary key (id),
  constraint clientes_nombre_check check ((length(btrim(nombre)) > 0))
);

create table public.categorias_servicio (
  id uuid default gen_random_uuid() not null,
  nombre text not null,
  descripcion text,
  activo boolean default true not null,
  constraint categorias_servicio_pkey primary key (id),
  constraint categorias_servicio_nombre_key unique (nombre),
  constraint categorias_servicio_nombre_check check ((length(btrim(nombre)) > 0))
);

create table public.servicios (
  id uuid default gen_random_uuid() not null,
  categoria_id uuid not null,
  nombre text not null,
  descripcion text,
  precio numeric(12,2) not null,
  duracion_min integer not null,
  activo boolean default true not null,
  constraint servicios_pkey primary key (id),
  constraint servicios_categoria_id_nombre_key unique (categoria_id, nombre),
  constraint servicios_duracion_min_check check ((duracion_min > 0)),
  constraint servicios_nombre_check check ((length(btrim(nombre)) > 0)),
  constraint servicios_precio_check check ((precio >= (0)::numeric)),
  constraint servicios_categoria_id_fkey foreign key (categoria_id) references public.categorias_servicio(id)
);

create table public.trabajador_servicio (
  trabajador_id uuid not null,
  servicio_id uuid not null,
  activo boolean default true not null,
  constraint trabajador_servicio_pkey primary key (trabajador_id, servicio_id),
  constraint trabajador_servicio_servicio_id_fkey foreign key (servicio_id) references public.servicios(id),
  constraint trabajador_servicio_trabajador_id_fkey foreign key (trabajador_id) references public.trabajadores(id)
);

create table public.horarios_laborales (
  id uuid default gen_random_uuid() not null,
  trabajador_id uuid not null,
  dia_semana smallint not null,
  hora_inicio time without time zone not null,
  hora_fin time without time zone not null,
  vigente_desde date default current_date not null,
  vigente_hasta date,
  constraint horarios_laborales_pkey primary key (id),
  constraint horarios_laborales_check check ((hora_inicio < hora_fin)),
  constraint horarios_laborales_check1 check (((vigente_hasta is null) or (vigente_hasta >= vigente_desde))),
  constraint horarios_laborales_dia_semana_check check (((dia_semana >= 1) and (dia_semana <= 7))),
  constraint horarios_laborales_trabajador_id_fkey foreign key (trabajador_id) references public.trabajadores(id)
);
create index idx_horarios_trabajador on public.horarios_laborales using btree (trabajador_id, dia_semana);

create table public.bloqueos_horario (
  id uuid default gen_random_uuid() not null,
  trabajador_id uuid not null,
  inicio timestamp with time zone not null,
  fin timestamp with time zone not null,
  motivo text,
  creado_en timestamp with time zone default now() not null,
  constraint bloqueos_horario_pkey primary key (id),
  constraint bloqueos_horario_check check ((inicio < fin)),
  constraint bloqueos_horario_trabajador_id_fkey foreign key (trabajador_id) references public.trabajadores(id)
);
create index idx_bloqueos_trabajador on public.bloqueos_horario using btree (trabajador_id, inicio);

create table public.citas (
  id uuid default gen_random_uuid() not null,
  cliente_id uuid not null,
  estado text default 'pendiente'::text not null,
  origen text default 'presencial'::text not null,
  inicio timestamp with time zone not null,
  fin timestamp with time zone not null,
  notas text,
  creado_por uuid,
  creado_en timestamp with time zone default now() not null,
  actualizado_en timestamp with time zone default now() not null,
  constraint citas_pkey primary key (id),
  constraint citas_check check ((inicio < fin)),
  constraint citas_estado_check check ((estado = any (array['pendiente'::text, 'confirmada'::text, 'en_proceso'::text, 'finalizada'::text, 'cancelada'::text, 'no_asistio'::text]))),
  constraint citas_origen_check check ((origen = any (array['whatsapp'::text, 'telefono'::text, 'presencial'::text]))),
  constraint citas_cliente_id_fkey foreign key (cliente_id) references public.clientes(id),
  constraint citas_creado_por_fkey foreign key (creado_por) references public.perfiles(id) on delete set null
);
create index idx_citas_inicio on public.citas using btree (inicio);
create index idx_citas_cliente_inicio on public.citas using btree (cliente_id, inicio desc);

create table public.cita_servicios (
  id uuid default gen_random_uuid() not null,
  cita_id uuid not null,
  servicio_id uuid not null,
  trabajador_id uuid not null,
  inicio timestamp with time zone not null,
  fin timestamp with time zone not null,
  precio_acordado numeric(12,2) not null,
  duracion_min integer not null,
  notas text,
  constraint cita_servicios_pkey primary key (id),
  constraint cita_servicios_check check ((inicio < fin)),
  constraint cita_servicios_duracion_min_check check ((duracion_min > 0)),
  constraint cita_servicios_precio_acordado_check check ((precio_acordado >= (0)::numeric)),
  constraint cita_servicios_cita_id_fkey foreign key (cita_id) references public.citas(id) on delete restrict,
  constraint cita_servicios_servicio_id_fkey foreign key (servicio_id) references public.servicios(id),
  constraint cita_servicios_trabajador_id_fkey foreign key (trabajador_id) references public.trabajadores(id),
  constraint cita_servicios_trabajador_id_servicio_id_fkey foreign key (trabajador_id, servicio_id) references public.trabajador_servicio(trabajador_id, servicio_id)
);
create index idx_cita_servicios_cita on public.cita_servicios using btree (cita_id);
create index idx_cita_servicios_trabajador_inicio on public.cita_servicios using btree (trabajador_id, inicio);

create table public.historial_citas (
  id uuid default gen_random_uuid() not null,
  cita_id uuid not null,
  accion text not null,
  estado_anterior text,
  estado_nuevo text,
  detalle jsonb default '{}'::jsonb not null,
  realizado_por uuid,
  creado_en timestamp with time zone default now() not null,
  constraint historial_citas_pkey primary key (id),
  constraint historial_citas_accion_check check ((accion = any (array['creada'::text, 'confirmada'::text, 'reprogramada'::text, 'cancelada'::text, 'iniciada'::text, 'finalizada'::text, 'otro'::text]))),
  constraint historial_citas_cita_id_fkey foreign key (cita_id) references public.citas(id),
  constraint historial_citas_realizado_por_fkey foreign key (realizado_por) references public.perfiles(id) on delete set null
);

create table public.notas_atencion (
  id uuid default gen_random_uuid() not null,
  cliente_id uuid not null,
  cita_id uuid,
  trabajador_id uuid,
  contenido text not null,
  creado_por uuid,
  creado_en timestamp with time zone default now() not null,
  constraint notas_atencion_pkey primary key (id),
  constraint notas_atencion_contenido_check check ((length(btrim(contenido)) > 0)),
  constraint notas_atencion_cita_id_fkey foreign key (cita_id) references public.citas(id),
  constraint notas_atencion_cliente_id_fkey foreign key (cliente_id) references public.clientes(id),
  constraint notas_atencion_creado_por_fkey foreign key (creado_por) references public.perfiles(id) on delete set null,
  constraint notas_atencion_trabajador_id_fkey foreign key (trabajador_id) references public.trabajadores(id)
);

create table public.pagos (
  id uuid default gen_random_uuid() not null,
  cita_id uuid not null,
  tipo text not null,
  monto numeric(12,2) not null,
  metodo text not null,
  estado text default 'registrado'::text not null,
  referencia text,
  registrado_por uuid,
  fecha_pago timestamp with time zone default now() not null,
  creado_en timestamp with time zone default now() not null,
  constraint pagos_pkey primary key (id),
  constraint pagos_estado_check check ((estado = any (array['registrado'::text, 'anulado'::text]))),
  constraint pagos_metodo_check check ((metodo = any (array['efectivo'::text, 'transferencia'::text, 'tarjeta'::text, 'otro'::text]))),
  constraint pagos_monto_check check ((monto > (0)::numeric)),
  constraint pagos_tipo_check check ((tipo = any (array['anticipo'::text, 'liquidacion'::text, 'abono'::text, 'reembolso'::text]))),
  constraint pagos_cita_id_fkey foreign key (cita_id) references public.citas(id),
  constraint pagos_registrado_por_fkey foreign key (registrado_por) references public.perfiles(id) on delete set null
);
create index idx_pagos_cita on public.pagos using btree (cita_id);

create table public.solicitudes_horario (
  id uuid default gen_random_uuid() not null,
  trabajador_id uuid not null,
  inicio timestamp with time zone not null,
  fin timestamp with time zone not null,
  tipo text not null,
  motivo text,
  estado text default 'pendiente'::text not null,
  revisado_por uuid,
  creado_en timestamp with time zone default now() not null,
  constraint solicitudes_horario_pkey primary key (id),
  constraint solicitudes_horario_check check ((inicio < fin)),
  constraint solicitudes_horario_estado_check check ((estado = any (array['pendiente'::text, 'aprobada'::text, 'rechazada'::text, 'cancelada'::text]))),
  constraint solicitudes_horario_tipo_check check ((tipo = any (array['ausencia'::text, 'cambio'::text, 'permiso'::text, 'otro'::text]))),
  constraint solicitudes_horario_revisado_por_fkey foreign key (revisado_por) references public.perfiles(id) on delete set null,
  constraint solicitudes_horario_trabajador_id_fkey foreign key (trabajador_id) references public.trabajadores(id)
);

create table public.notificaciones (
  id uuid default gen_random_uuid() not null,
  perfil_id uuid not null,
  titulo text not null,
  mensaje text not null,
  leida boolean default false not null,
  cita_id uuid,
  creado_en timestamp with time zone default now() not null,
  constraint notificaciones_pkey primary key (id),
  constraint notificaciones_cita_id_fkey foreign key (cita_id) references public.citas(id) on delete set null,
  constraint notificaciones_perfil_id_fkey foreign key (perfil_id) references public.perfiles(id) on delete cascade
);
create index idx_notificaciones_perfil on public.notificaciones using btree (perfil_id, leida);

create table public.configuracion_spa (
  id smallint default 1 not null,
  nombre text default 'Luna Spa'::text not null,
  zona_horaria text default 'America/Hermosillo'::text not null,
  porcentaje_anticipo numeric(5,2) default 30 not null,
  dias_habiles_cancelacion smallint default 3 not null,
  hora_apertura time without time zone default '10:00:00'::time without time zone not null,
  hora_cierre time without time zone default '19:00:00'::time without time zone not null,
  constraint configuracion_spa_pkey primary key (id),
  constraint configuracion_spa_check check ((hora_apertura < hora_cierre)),
  constraint configuracion_spa_dias_habiles_cancelacion_check check ((dias_habiles_cancelacion >= 0)),
  constraint configuracion_spa_id_check check ((id = 1)),
  constraint configuracion_spa_porcentaje_anticipo_check check (((porcentaje_anticipo >= (0)::numeric) and (porcentaje_anticipo <= (100)::numeric)))
);
insert into public.configuracion_spa (id) values (1) on conflict do nothing;

create table public.auditoria (
  id bigint generated always as identity not null,
  tabla text not null,
  registro_id text not null,
  accion text not null,
  usuario_id uuid,
  datos_anteriores jsonb,
  datos_nuevos jsonb,
  creado_en timestamp with time zone default now() not null,
  constraint auditoria_pkey primary key (id),
  constraint auditoria_usuario_id_fkey foreign key (usuario_id) references public.perfiles(id) on delete set null
);

-- ---------------------------------------------------------------------------
-- RLS: activo en todas las tablas. Las políticas están en las migraciones
-- 20261029024921 y 20261029070247.
-- ---------------------------------------------------------------------------

alter table public.perfiles enable row level security;
alter table public.trabajadores enable row level security;
alter table public.clientes enable row level security;
alter table public.categorias_servicio enable row level security;
alter table public.servicios enable row level security;
alter table public.trabajador_servicio enable row level security;
alter table public.horarios_laborales enable row level security;
alter table public.bloqueos_horario enable row level security;
alter table public.citas enable row level security;
alter table public.cita_servicios enable row level security;
alter table public.historial_citas enable row level security;
alter table public.notas_atencion enable row level security;
alter table public.pagos enable row level security;
alter table public.solicitudes_horario enable row level security;
alter table public.notificaciones enable row level security;
alter table public.configuracion_spa enable row level security;
alter table public.auditoria enable row level security;

-- ---------------------------------------------------------------------------
-- Validaciones de agenda
-- ---------------------------------------------------------------------------

-- Cada servicio de una cita: dentro del horario de la cita, con una
-- especialista activa y habilitada, sin traslapes ni bloqueos.
create or replace function public.validar_asignacion_cita()
returns trigger
language plpgsql
set search_path to ''
as $function$
declare estado_actual text; rango_cita tstzrange;
begin
 select estado, tstzrange(inicio, fin, '[)') into estado_actual, rango_cita
 from public.citas where id = new.cita_id;
 if estado_actual is null then raise exception 'La cita no existe'; end if;
 if not (tstzrange(new.inicio, new.fin, '[)') <@ rango_cita) then
   raise exception 'El servicio debe estar dentro del horario de la cita';
 end if;
 if not exists (select 1 from public.trabajador_servicio ts
                where ts.trabajador_id = new.trabajador_id and ts.servicio_id = new.servicio_id and ts.activo) then
   raise exception 'Trabajador no habilitado para este servicio';
 end if;
 -- Bloqueo de fila del trabajador para serializar asignaciones concurrentes.
 perform 1 from public.trabajadores where id = new.trabajador_id and activo for update;
 if not found then raise exception 'Trabajador inexistente o inactivo'; end if;
 if estado_actual in ('pendiente','confirmada','en_proceso') and exists (
   select 1 from public.cita_servicios cs join public.citas c on c.id = cs.cita_id
   where cs.trabajador_id = new.trabajador_id and cs.id <> new.id
   and c.estado in ('pendiente','confirmada','en_proceso')
   and tstzrange(cs.inicio, cs.fin, '[)') && tstzrange(new.inicio, new.fin, '[)')
 ) then raise exception 'Conflicto: trabajador ya reservado'; end if;
 if exists (select 1 from public.bloqueos_horario b
            where b.trabajador_id = new.trabajador_id
            and tstzrange(b.inicio,b.fin,'[)') && tstzrange(new.inicio,new.fin,'[)')) then
   raise exception 'Conflicto: horario bloqueado';
 end if;
 return new;
end $function$;

create trigger trg_validar_asignacion
before insert or update on public.cita_servicios
for each row execute function public.validar_asignacion_cita();

-- Al mover o reactivar una cita, sus servicios siguen dentro del horario y
-- sin traslapes con otras citas de la misma especialista.
create or replace function public.validar_actualizacion_cita()
returns trigger
language plpgsql
set search_path to ''
as $function$
declare asignacion record;
begin
 if new.estado in ('pendiente','confirmada','en_proceso') then
  for asignacion in select * from public.cita_servicios where cita_id = new.id order by trabajador_id loop
   perform 1 from public.trabajadores where id = asignacion.trabajador_id for update;
   if not (tstzrange(asignacion.inicio,asignacion.fin,'[)') <@ tstzrange(new.inicio,new.fin,'[)')) then
    raise exception 'Servicio fuera del horario de cita';
   end if;
   if exists (select 1 from public.cita_servicios cs join public.citas c on c.id=cs.cita_id
     where cs.trabajador_id=asignacion.trabajador_id and cs.id<>asignacion.id
     and c.id<>new.id and c.estado in ('pendiente','confirmada','en_proceso')
     and tstzrange(cs.inicio,cs.fin,'[)') && tstzrange(asignacion.inicio,asignacion.fin,'[)')) then
     raise exception 'Conflicto de horario al actualizar cita';
   end if;
  end loop;
 end if;
 return new;
end $function$;

create trigger trg_validar_actualizacion_cita
before update of inicio, fin, estado on public.citas
for each row execute function public.validar_actualizacion_cita();
