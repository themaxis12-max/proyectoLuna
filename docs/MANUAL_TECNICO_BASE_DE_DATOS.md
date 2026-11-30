# Luna Spa — Manual técnico: base de datos y configuración

Material base para el manual técnico. Describe la base de datos de Supabase: tablas, relaciones, reglas, seguridad, funciones y configuración del proyecto y de la app.

Datos tomados directamente del proyecto en producción el 29/11/2026. El esquema completo, en orden, está en `database/migrations/`.

---

## 1. Arquitectura general

```text
┌─────────────────────────────┐        HTTPS (REST + RPC)        ┌──────────────────────────────┐
│  App de escritorio Windows  │ ───────────────────────────────▶ │  Supabase                     │
│  Flutter / Dart             │ ◀─────── Realtime (WebSocket) ── │  · Auth (correo y contraseña) │
│  · Provider (estado)        │                                  │  · Postgres 17 + RLS          │
│  · Sesión cifrada (DPAPI)   │ ── Edge Functions (cuentas) ───▶ │  · Realtime                   │
└─────────────────────────────┘                                  │  · Edge Functions (Deno)      │
                                                                 └──────────────────────────────┘
```

- La app usa solo la **clave publicable**. Lo que cada cuenta puede ver o cambiar lo decide la base con RLS.
- Las reglas del negocio (traslapes, saldos, estados) las aplica Postgres con restricciones, triggers y funciones. Así se cumplen aunque dos computadoras guarden a la vez.
- Las operaciones que necesitan la clave secreta (crear cuentas, cambiar contraseñas de otra persona) corren en Edge Functions, en el servidor.

---

## 2. Diagrama entidad-relación

Diagrama en formato Mermaid: GitHub lo muestra como imagen, y también se puede pegar en https://mermaid.live para exportarlo como PNG o SVG.

```mermaid
erDiagram
    AUTH_USERS ||--|| PERFILES : "id"
    PERFILES |o--o| TRABAJADORES : "perfil_id"

    CATEGORIAS_SERVICIO ||--o{ SERVICIOS : "categoria_id"
    TRABAJADORES ||--o{ TRABAJADOR_SERVICIO : "trabajador_id"
    SERVICIOS ||--o{ TRABAJADOR_SERVICIO : "servicio_id"
    TRABAJADORES ||--o{ HORARIOS_LABORALES : "trabajador_id"
    TRABAJADORES ||--o{ BLOQUEOS_HORARIO : "trabajador_id"
    TRABAJADORES ||--o{ SOLICITUDES_HORARIO : "trabajador_id / reemplazo"
    TRABAJADORES ||--o{ PAGOS_PERSONAL : "trabajador_id"

    CLIENTES ||--o{ CITAS : "cliente_id"
    CABINAS |o--o{ CITAS : "cabina_id"
    CITAS ||--|{ CITA_SERVICIOS : "cita_id"
    SERVICIOS ||--o{ CITA_SERVICIOS : "servicio_id"
    TRABAJADOR_SERVICIO ||--o{ CITA_SERVICIOS : "(trabajador_id, servicio_id)"
    CITAS ||--o{ PAGOS : "cita_id"
    CITAS ||--o{ HISTORIAL_CITAS : "cita_id"
    CITAS |o--o{ NOTAS_ATENCION : "cita_id"
    CLIENTES ||--o{ NOTAS_ATENCION : "cliente_id"
    CITAS |o--o{ NOTIFICACIONES : "cita_id"
    PERFILES ||--o{ NOTIFICACIONES : "perfil_id"

    PROMOCIONES ||--o{ PROMOCION_SERVICIOS : "promocion_id"
    SERVICIOS ||--o{ PROMOCION_SERVICIOS : "servicio_id"
    CLIENTES ||--o{ PAQUETES_CLIENTE : "cliente_id"
    PROMOCIONES |o--o{ PAQUETES_CLIENTE : "promocion_id"
    PAQUETES_CLIENTE ||--|{ PAQUETE_CLIENTE_SERVICIOS : "paquete_id"
    SERVICIOS ||--o{ PAQUETE_CLIENTE_SERVICIOS : "servicio_id"
    PAQUETES_CLIENTE ||--o{ PAQUETE_CONSUMOS : "paquete_id"
    CITAS ||--o| PAQUETE_CONSUMOS : "cita_id"
    SERVICIOS ||--o{ PAQUETE_CONSUMOS : "servicio_id"

    PERFILES ||--o{ AUDITORIA : "usuario_id"
```

Además, varias tablas guardan **quién hizo el cambio** con una llave a `perfiles` (`ON DELETE SET NULL`). No se dibujan para no saturar el diagrama:

- `citas.creado_por`
- `pagos.registrado_por` y `pagos.validado_por`
- `pagos_personal.registrado_por`
- `historial_citas.realizado_por`
- `notas_atencion.creado_por`
- `solicitudes_horario.revisado_por`
- `paquetes_cliente.vendido_por`

### Grupos de tablas

| Grupo | Tablas |
| --- | --- |
| Cuentas y personal | `perfiles`, `trabajadores`, `horarios_laborales`, `bloqueos_horario`, `solicitudes_horario`, `pagos_personal` |
| Catálogo | `categorias_servicio`, `servicios`, `trabajador_servicio`, `cabinas` |
| Agenda | `clientes`, `citas`, `cita_servicios`, `notas_atencion`, `notificaciones` |
| Cobros | `pagos` |
| Promociones y paquetes | `promociones`, `promocion_servicios`, `paquetes_cliente`, `paquete_cliente_servicios`, `paquete_consumos` |
| Registro | `historial_citas`, `auditoria` |
| Configuración | `configuracion_spa` |

---

## 3. Diccionario de datos

Convenciones:

- **PK**: llave primaria. **FK**: llave foránea. **NN**: obligatorio (not null).
- Todas las llaves `id` son `uuid` con valor por defecto `gen_random_uuid()`, salvo donde se indique.
- `timestamptz` es fecha y hora con zona horaria (se guarda en UTC). Los montos son `numeric(12,2)`, en pesos mexicanos.

### 3.1 Cuentas y personal

#### `perfiles` — cuenta de acceso de la app

| Columna | Tipo | NN | Defecto | Descripción |
| --- | --- | --- | --- | --- |
| id | uuid | Sí | — | PK. FK → `auth.users.id` (ON DELETE CASCADE). |
| nombre | text | Sí | — | No vacío. |
| rol | text | Sí | `'trabajador'` | `administrador`, `recepcion` o `trabajador`. |
| activo | boolean | Sí | `true` | Una cuenta inactiva no entra. |
| debe_cambiar_contrasena | boolean | Sí | `false` | Obliga a cambiar la contraseña al entrar. |
| creado_en | timestamptz | Sí | `now()` | |

#### `trabajadores` — ficha de cada especialista

| Columna | Tipo | NN | Defecto | Descripción |
| --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK. |
| perfil_id | uuid | No | — | FK → `perfiles.id` (SET NULL). Único: una cuenta por ficha. |
| nombre | text | Sí | — | No vacío. Único sin distinguir mayúsculas ni espacios. |
| telefono | text | No | — | |
| email | text | No | — | |
| puesto | text | No | — | |
| activo | boolean | Sí | `true` | Inactiva = pausada: no recibe citas nuevas. |
| fecha_ingreso | date | No | — | |
| creado_en | timestamptz | Sí | `now()` | |

#### `horarios_laborales` — jornada de cada especialista

| Columna | Tipo | NN | Defecto | Descripción |
| --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK. |
| trabajador_id | uuid | Sí | — | FK → `trabajadores.id`. |
| dia_semana | smallint | Sí | — | 1 (lunes) a 7 (domingo). |
| hora_inicio / hora_fin | time | Sí | — | `hora_inicio < hora_fin`. |
| vigente_desde | date | Sí | `CURRENT_DATE` | |
| vigente_hasta | date | No | — | Nula = sin fin; si existe, ≥ `vigente_desde`. |

#### `bloqueos_horario` — periodos sin citas (permisos aprobados)

| Columna | Tipo | NN | Descripción |
| --- | --- | --- | --- |
| id | uuid | Sí | PK. |
| trabajador_id | uuid | Sí | FK → `trabajadores.id`. |
| inicio / fin | timestamptz | Sí | `inicio < fin`. |
| motivo | text | No | |
| creado_en | timestamptz | Sí | `now()`. |

#### `solicitudes_horario` — permisos, ausencias y cambios de horario

| Columna | Tipo | NN | Defecto | Descripción |
| --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK. |
| trabajador_id | uuid | Sí | — | FK → `trabajadores.id`. Quien pide. |
| inicio / fin | timestamptz | Sí | — | `inicio < fin`. |
| tipo | text | Sí | — | `ausencia`, `cambio`, `permiso` u `otro`. |
| categoria | text | No | — | Motivo elegido de la lista (ej. cita médica). |
| motivo | text | No | — | Texto libre. |
| estado | text | Sí | `'pendiente'` | `pendiente`, `aprobada`, `rechazada` o `cancelada`. |
| respuesta_admin | text | No | — | |
| revisado_por | uuid | No | — | FK → `perfiles.id` (SET NULL). |
| revisado_en | timestamptz | No | — | |
| reemplazo_trabajador_id | uuid | No | — | FK → `trabajadores.id`. Sustituta, si la hubo. |
| creado_en | timestamptz | Sí | `now()` | |

#### `pagos_personal` — pagos a las especialistas

| Columna | Tipo | NN | Defecto | Descripción |
| --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK. |
| trabajador_id | uuid | Sí | — | FK → `trabajadores.id`. |
| concepto | text | Sí | — | No vacío. |
| metodo | text | Sí | — | `efectivo` o `transferencia`. |
| monto | numeric(12,2) | Sí | — | > 0. |
| estado | text | Sí | `'pagado'` | `pagado` o `anulado`. |
| fecha_pago | timestamptz | Sí | `now()` | |
| registrado_por | uuid | No | — | FK → `perfiles.id` (SET NULL). |
| creado_en | timestamptz | Sí | `now()` | |

### 3.2 Catálogo

#### `categorias_servicio`

| Columna | Tipo | NN | Defecto | Descripción |
| --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK. |
| nombre | text | Sí | — | No vacío, único. |
| descripcion | text | No | — | |
| activo | boolean | Sí | `true` | |

#### `servicios`

| Columna | Tipo | NN | Defecto | Descripción |
| --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK. |
| categoria_id | uuid | Sí | — | FK → `categorias_servicio.id`. |
| nombre | text | Sí | — | No vacío. Único en todo el catálogo (sin distinguir mayúsculas ni espacios). |
| descripcion | text | No | — | |
| precio | numeric(12,2) | Sí | — | ≥ 0. |
| duracion_min | integer | Sí | — | > 0. |
| activo | boolean | Sí | `true` | |

#### `trabajador_servicio` — qué servicios puede dar cada especialista

| Columna | Tipo | NN | Defecto | Descripción |
| --- | --- | --- | --- | --- |
| trabajador_id | uuid | Sí | — | PK compuesta. FK → `trabajadores.id`. |
| servicio_id | uuid | Sí | — | PK compuesta. FK → `servicios.id`. |
| activo | boolean | Sí | `true` | Al quitar un servicio se desactiva (las citas pasadas lo siguen usando). |

#### `cabinas`

| Columna | Tipo | NN | Defecto | Descripción |
| --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK. |
| nombre | text | Sí | — | No vacío, único. |
| descripcion | text | No | — | |
| orden | smallint | Sí | `0` | Orden en que se asignan. |
| activo | boolean | Sí | `true` | |
| creado_en | timestamptz | Sí | `now()` | |

Cabinas actuales: *Cabina 1*, *Cabina 2* y *Cabina 3 - Suite*.

### 3.3 Agenda

#### `clientes`

| Columna | Tipo | NN | Defecto | Descripción |
| --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK. |
| nombre | text | Sí | — | No vacío. |
| telefono | text | No | — | |
| email | text | No | — | |
| alergias | text | No | — | |
| preferencias | text | No | — | |
| notas | text | No | — | |
| activo | boolean | Sí | `true` | |
| creado_en | timestamptz | Sí | `now()` | |

#### `citas`

| Columna | Tipo | NN | Defecto | Descripción |
| --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK. |
| cliente_id | uuid | Sí | — | FK → `clientes.id`. |
| estado | text | Sí | `'pendiente'` | `pendiente`, `confirmada`, `en_proceso`, `finalizada`, `cancelada` o `no_asistio`. |
| origen | text | Sí | `'presencial'` | `whatsapp`, `telefono` o `presencial`. |
| inicio / fin | timestamptz | Sí | — | Horario agendado; `inicio < fin`. |
| inicio_real / fin_real | timestamptz | No | — | Hora real de atención; `fin_real ≥ inicio_real`. |
| cabina_id | uuid | No | — | FK → `cabinas.id`. |
| notas | text | No | — | Incluye la promoción aplicada, si la hubo. |
| motivo_cancelacion | text | No | — | |
| por_reasignar | boolean | Sí | `false` | Permiso aprobado sin sustituta. |
| creado_por | uuid | No | — | FK → `perfiles.id` (SET NULL). |
| creado_en / actualizado_en | timestamptz | Sí | `now()` | `actualizado_en` lo pone un trigger. |

**Restricción de exclusión `citas_cabina_sin_traslape`:** dos citas activas (`pendiente`, `confirmada` o `en_proceso`) no pueden ocupar la misma cabina en horarios que se cruzan. Usa un índice GiST con la extensión `btree_gist`.

#### `cita_servicios` — servicio, especialista y precio de cada cita

| Columna | Tipo | NN | Descripción |
| --- | --- | --- | --- |
| id | uuid | Sí | PK. |
| cita_id | uuid | Sí | FK → `citas.id` (ON DELETE RESTRICT). |
| servicio_id | uuid | Sí | FK → `servicios.id`. |
| trabajador_id | uuid | Sí | FK → `trabajadores.id`. |
| (trabajador_id, servicio_id) | — | — | FK → `trabajador_servicio`: la especialista debe estar autorizada. |
| inicio / fin | timestamptz | Sí | Dentro del horario de la cita. |
| precio_acordado | numeric(12,2) | Sí | ≥ 0. Precio pactado (con descuento, o 0 si usa un paquete). |
| duracion_min | integer | Sí | > 0. |
| notas | text | No | |

#### `notas_atencion` — notas de la especialista sobre una clienta

| Columna | Tipo | NN | Descripción |
| --- | --- | --- | --- |
| id | uuid | Sí | PK. |
| cliente_id | uuid | Sí | FK → `clientes.id`. |
| cita_id | uuid | No | FK → `citas.id`. |
| trabajador_id | uuid | No | FK → `trabajadores.id`. |
| contenido | text | Sí | No vacío. |
| creado_por | uuid | No | FK → `perfiles.id` (SET NULL). |
| creado_en | timestamptz | Sí | `now()`. |

#### `notificaciones` (reservada; la app aún no la usa)

| Columna | Tipo | NN | Descripción |
| --- | --- | --- | --- |
| id | uuid | Sí | PK. |
| perfil_id | uuid | Sí | FK → `perfiles.id` (CASCADE). |
| titulo / mensaje | text | Sí | |
| leida | boolean | Sí | `false`. |
| cita_id | uuid | No | FK → `citas.id` (SET NULL). |
| creado_en | timestamptz | Sí | `now()`. |

### 3.4 Cobros

#### `pagos` — cobros y reembolsos de citas

| Columna | Tipo | NN | Defecto | Descripción |
| --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK. |
| cita_id | uuid | Sí | — | FK → `citas.id`. |
| tipo | text | Sí | — | `anticipo`, `liquidacion`, `abono` o `reembolso`. |
| monto | numeric(12,2) | Sí | — | > 0 (el reembolso resta por su tipo). |
| metodo | text | Sí | — | `efectivo`, `transferencia`, `tarjeta` u `otro`. |
| estado | text | Sí | `'registrado'` | `registrado`, `por_validar` o `anulado`. |
| referencia | text | No | — | Folio o comprobante. |
| notas | text | No | — | |
| registrado_por | uuid | No | — | FK → `perfiles.id` (SET NULL). |
| validado_por | uuid | No | — | FK → `perfiles.id` (SET NULL). Quien confirmó o rechazó. |
| validado_en | timestamptz | No | — | |
| fecha_pago / creado_en | timestamptz | Sí | `now()` | |

### 3.5 Promociones y paquetes

#### `promociones`

| Columna | Tipo | NN | Defecto | Descripción |
| --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK. |
| nombre | text | Sí | — | No vacío. |
| descripcion | text | No | — | Beneficio o detalle de la promoción. |
| tipo | text | Sí | — | `paquete`, `descuento_porcentaje`, `descuento_fijo` o `beneficio`. |
| precio_normal | numeric(12,2) | Sí | `0` | Suma de los servicios incluidos; ≥ 0. |
| precio_final | numeric(12,2) | Sí | — | Precio promocional; ≥ 0. |
| vigente_desde / vigente_hasta | date | Sí | — | `vigente_hasta ≥ vigente_desde`. |
| estado | text | Sí | `'activa'` | `activa`, `programada`, `pausada` o `finalizada`. |
| condiciones | text | No | — | |
| creado_en | timestamptz | Sí | `now()` | |

#### `promocion_servicios` — servicios de cada promoción

| Columna | Tipo | NN | Defecto | Descripción |
| --- | --- | --- | --- | --- |
| promocion_id | uuid | Sí | — | PK compuesta. FK → `promociones.id` (CASCADE). |
| servicio_id | uuid | Sí | — | PK compuesta. FK → `servicios.id`. |
| sesiones | integer | Sí | `1` | > 0. Sesiones incluidas (paquetes). |

#### `paquetes_cliente` — paquete vendido a una clienta

| Columna | Tipo | NN | Defecto | Descripción |
| --- | --- | --- | --- | --- |
| id | uuid | Sí | gen_random_uuid() | PK. |
| cliente_id | uuid | Sí | — | FK → `clientes.id`. |
| promocion_id | uuid | No | — | FK → `promociones.id` (SET NULL). |
| nombre | text | Sí | — | Copia del nombre al venderse. |
| precio | numeric(12,2) | Sí | — | ≥ 0. Lo cobrado. |
| metodo | text | Sí | — | `efectivo`, `transferencia`, `tarjeta` u `otro`. |
| referencia | text | No | — | |
| estado | text | Sí | `'activo'` | `activo` o `anulado`. |
| vendido_por | uuid | No | — | FK → `perfiles.id` (SET NULL). |
| vendido_en | timestamptz | Sí | `now()` | |

#### `paquete_cliente_servicios` — sesiones que incluía el paquete vendido

| Columna | Tipo | NN | Descripción |
| --- | --- | --- | --- |
| paquete_id | uuid | Sí | PK compuesta. FK → `paquetes_cliente.id` (CASCADE). |
| servicio_id | uuid | Sí | PK compuesta. FK → `servicios.id`. |
| sesiones | integer | Sí | > 0. |

#### `paquete_consumos` — sesión usada por una cita

| Columna | Tipo | NN | Descripción |
| --- | --- | --- | --- |
| id | uuid | Sí | PK. |
| paquete_id | uuid | Sí | FK → `paquetes_cliente.id`. |
| servicio_id | uuid | Sí | FK → `servicios.id`. |
| cita_id | uuid | Sí | FK → `citas.id` (CASCADE). Único: una sesión por cita. |
| creado_en | timestamptz | Sí | `now()`. |

### 3.6 Registro

#### `historial_citas` — línea de tiempo de cada cita (la llena un trigger)

| Columna | Tipo | NN | Descripción |
| --- | --- | --- | --- |
| id | uuid | Sí | PK. |
| cita_id | uuid | Sí | FK → `citas.id`. |
| accion | text | Sí | `creada`, `confirmada`, `reprogramada`, `cancelada`, `iniciada`, `finalizada` u `otro`. |
| estado_anterior / estado_nuevo | text | No | |
| detalle | jsonb | Sí | `{}` por defecto. Horario anterior o motivo de cancelación. |
| realizado_por | uuid | No | FK → `perfiles.id` (SET NULL). |
| creado_en | timestamptz | Sí | `now()`. |

#### `auditoria` — cambios importantes (la llena un trigger)

| Columna | Tipo | NN | Descripción |
| --- | --- | --- | --- |
| id | bigint | Sí | PK (identidad). |
| tabla | text | Sí | Tabla modificada. |
| registro_id | text | Sí | Id del registro. |
| accion | text | Sí | `insert`, `update` o `delete`. |
| usuario_id | uuid | No | FK → `perfiles.id` (SET NULL). |
| datos_anteriores / datos_nuevos | jsonb | No | Copia completa del registro. |
| creado_en | timestamptz | Sí | `now()`. |

### 3.7 Configuración

#### `configuracion_spa` — una sola fila (`id = 1`)

| Columna | Tipo | Valor actual | Descripción |
| --- | --- | --- | --- |
| nombre | text | Luna Spa | |
| zona_horaria | text | America/Hermosillo | Zona en que la app muestra fechas y horas. |
| hora_apertura | time | 10:00 | Debe ser menor que `hora_cierre`. |
| hora_cierre | time | 19:00 | |
| porcentaje_anticipo | numeric(5,2) | 30 | Anticipo sugerido, de 0 a 100. |
| dias_habiles_cancelacion | smallint | 3 | ≥ 0. |

---

## 4. Índices

Además de las llaves primarias y los únicos de la sección 3:

| Tabla | Índice | Columnas / tipo | Para qué |
| --- | --- | --- | --- |
| citas | idx_citas_inicio | (inicio) | Agenda por fecha. |
| citas | idx_citas_cliente_inicio | (cliente_id, inicio DESC) | Historial de la clienta. |
| citas | idx_citas_cabina | (cabina_id, inicio) | Ocupación de cabinas. |
| citas | idx_citas_creado_por | (creado_por) | Llave foránea. |
| citas | idx_citas_por_reasignar | (inicio) WHERE por_reasignar | Aviso de citas por reasignar. |
| cita_servicios | idx_cita_servicios_rango | GiST (trabajador_id, rango de horas) | Detectar traslapes de especialista. |
| cita_servicios | idx_cita_servicios_cita / _servicio / _trabajador_inicio / _trabajador_servicio | btree | Búsquedas y llaves foráneas. |
| bloqueos_horario | idx_bloqueos_horario_rango | GiST (trabajador_id, rango de horas) | Detectar choques con permisos. |
| bloqueos_horario | idx_bloqueos_trabajador | (trabajador_id, inicio) | |
| pagos | idx_pagos_cita / _registrado_por / _validado_por | btree | |
| pagos | idx_pagos_por_validar | (cita_id) WHERE estado = 'por_validar' | Cobros pendientes de validar. |
| servicios | servicios_nombre_unico | UNIQUE lower(btrim(nombre)) | Nombres sin repetir. |
| trabajadores | trabajadores_nombre_unico | UNIQUE lower(btrim(nombre)) | Nombres sin repetir. |
| horarios_laborales | idx_horarios_trabajador | (trabajador_id, dia_semana) | |
| solicitudes_horario | idx_solicitudes_trabajador / _reemplazo / _revisado_por | btree | |
| historial_citas | idx_historial_citas_cita / _realizado_por | btree | |
| notas_atencion | idx_notas_atencion_cliente / _cita / _trabajador / _creado_por | btree | |
| notificaciones | idx_notificaciones_perfil / _cita | btree | |
| pagos_personal | idx_pagos_personal_trabajador / _registrado_por | btree | |
| promocion_servicios | idx_promocion_servicios_servicio | btree | |
| paquetes_cliente | idx_paquetes_cliente_cliente / _promocion / _vendido_por | btree | |
| paquete_cliente_servicios | idx_paquete_cliente_servicios_servicio | btree | |
| paquete_consumos | idx_paquete_consumos_paquete / _servicio | btree | |
| trabajador_servicio | idx_trabajador_servicio_servicio | btree | |
| auditoria | idx_auditoria_usuario | btree | |

---

## 5. Seguridad: Row Level Security (RLS)

RLS está **activo en las 24 tablas**. Las políticas aplican al rol `authenticated` (con sesión iniciada). El rol `anon` (sin sesión) no tiene acceso a nada.

Dos funciones auxiliares deciden los permisos:

- **`es_admin()`**: la cuenta actual tiene rol `administrador` y está activa.
- **`trabajador_actual()`**: el id de la ficha de la especialista con sesión, si la cuenta y la ficha están activas y el rol es `trabajador`; si no, nulo.

| Tabla | Ver (SELECT) | Crear / editar / borrar |
| --- | --- | --- |
| perfiles | Admin, o la propia cuenta | Admin |
| trabajadores | Admin, o su propia ficha | Admin |
| horarios_laborales, bloqueos_horario, pagos_personal | Admin, o los propios | Admin |
| solicitudes_horario | Admin, o las propias | Crear: admin, o la especialista para sí misma (solo en estado `pendiente` y sin datos de revisión). Editar / borrar: admin. |
| citas | Admin, o las citas donde atiende | Admin (la especialista usa las funciones de la sección 6) |
| cita_servicios | Admin, o donde atiende | Admin |
| clientes | Admin, o las clientas de sus citas | Admin |
| pagos | Admin, o los de sus citas | Admin (la especialista cobra con `registrar_pago`) |
| servicios, categorias_servicio, cabinas, configuracion_spa | Admin y cualquier especialista activa | Admin |
| trabajador_servicio, promociones, promocion_servicios, paquetes_cliente, paquete_cliente_servicios, paquete_consumos, historial_citas, notas_atencion, notificaciones | Solo admin | Solo admin |
| auditoria | Solo admin | Nadie desde la app (solo el trigger) |

---

## 6. Funciones (RPC) que usa la app

Las funciones *security definer* se ejecutan con permisos del dueño de la base. Por eso cada una revisa primero quién llama. Ninguna se puede ejecutar sin sesión (`anon`).

| Función | Quién la usa | Qué hace |
| --- | --- | --- |
| `guardar_cita(p_id, p_cliente_id, p_servicio_id, p_trabajador_id, p_cabina_id, p_inicio, p_fin, p_precio, p_estado, p_notas)` | Admin | Crea o edita una cita en un solo paso. Respeta el precio ya cobrado y las citas cerradas (en ellas solo cambian la clienta y las notas). Si cambia la especialista, quita la marca "por reasignar". |
| `cambiar_estado_cita(p_cita_id, p_estado, p_motivo)` | Admin y especialista | Cambia el estado. La especialista solo puede pasar entre pendiente y confirmada. |
| `iniciar_cita(p_cita_id)` | Admin y especialista | De `confirmada` a `en_proceso`; guarda la hora real de inicio. |
| `finalizar_cita(p_cita_id)` | Admin y especialista | De `en_proceso` a `finalizada`; guarda la hora real de término. |
| `registrar_pago(p_cita_id, p_monto, p_metodo, p_tipo, p_referencia, p_notas)` | Admin y especialista | Registra un cobro. El efectivo que cobra una especialista queda `por_validar`. Los reembolsos solo los hace la administración. |
| `resolver_cobro(p_pago_id, p_aprobar)` | Admin | Confirma (`registrado`) o rechaza (`anulado`) un cobro por validar. |
| `resolver_solicitud(p_id, p_aprobar, p_respuesta, p_reemplazo, p_citas)` | Admin | Aprueba o rechaza un permiso. Al aprobarlo, reasigna las citas a la sustituta o las marca "por reasignar", y crea el bloqueo de horario. |
| `guardar_trabajador(p_id, p_nombre, p_telefono, p_email, p_puesto, p_activo, p_perfil_id, p_cambiar_perfil, p_hora_inicio, p_hora_fin, p_servicios)` | Admin | Guarda la ficha, la jornada de los 7 días y los servicios autorizados. |
| `guardar_promocion(..., p_servicios, p_sesiones)` | Admin | Guarda la promoción con sus servicios y las sesiones de cada uno. |
| `vender_paquete(p_id, p_cliente_id, p_promocion_id, p_metodo, p_referencia)` | Admin | Vende una promoción tipo paquete activa a una clienta, copiando sus sesiones. |
| `usar_sesion_paquete(p_cita_id, p_paquete_id)` | Admin | La cita usa una sesión del paquete. Con paquete nulo, la libera. |
| `contrasena_cambiada()` | Cualquier cuenta | Apaga `debe_cambiar_contrasena` de la propia cuenta. |
| `puede_atender_cita(p_cita_id)` | Interna | Admin, o la especialista asignada a la cita. |
| `saldo_cita(p_cita_id)` | Interna | Total de la cita y lo pagado (registrado + por validar − reembolsos). |
| `cerrar_sesiones_usuario(p_user_id)` | Solo el servidor (Edge Function) | Borra las sesiones de una cuenta; queda fuera en máximo una hora. |

---

## 7. Triggers y reglas del negocio

| Tabla | Trigger | Momento | Qué hace |
| --- | --- | --- | --- |
| cita_servicios | trg_validar_asignacion | Antes de insertar o editar | El servicio queda dentro del horario de la cita, la especialista está activa y autorizada para el servicio, no tiene otra cita a esa hora y no tiene un bloqueo (permiso) en ese horario. Bloquea la fila de la especialista para que dos computadoras no la reserven a la vez. |
| citas | trg_validar_actualizacion_cita | Antes de cambiar horario o estado | Al mover una cita activa, vuelve a revisar los traslapes de sus especialistas. |
| citas | trg_validar_estado_cita | Antes de editar | Pone `actualizado_en` y valida las transiciones (tabla de abajo). No deja finalizar con saldo pendiente y llena la hora real de inicio y de término. |
| citas | trg_historial_cita | Después de insertar o editar | Escribe en `historial_citas`: creada, cambio de estado o reprogramada. |
| citas | trg_liberar_sesion_cancelada | Después de cambiar el estado | Si la cita se cancela, devuelve la sesión del paquete. |
| pagos | trg_validar_pago | Antes de insertar o editar | No cobra por encima del saldo ni en citas cerradas. El reembolso no supera lo cobrado. Un pago no se edita (se anula y se registra otro) y un anulado no se reactiva. |
| citas, cita_servicios, pagos, pagos_personal, solicitudes_horario, paquetes_cliente, perfiles (solo edición) | trg_auditoria | Después de cada cambio | Copia el registro anterior y el nuevo en `auditoria`, con el usuario. |

**Transiciones de estado de una cita**

| Desde | Puede pasar a |
| --- | --- |
| pendiente | confirmada, cancelada, no_asistio |
| confirmada | pendiente, en_proceso, cancelada, no_asistio |
| en_proceso | finalizada, cancelada |
| finalizada, cancelada, no_asistio | (cerrada: ya no cambia) |

---

## 8. Realtime

La publicación `supabase_realtime` incluye 15 tablas:

> `bloqueos_horario`, `cabinas`, `categorias_servicio`, `cita_servicios`, `citas`, `clientes`, `horarios_laborales`, `pagos`, `pagos_personal`, `paquete_consumos`, `paquetes_cliente`, `promociones`, `servicios`, `solicitudes_horario`, `trabajadores`

La app escucha el canal `luna-spa-cambios`. Cuando llega un cambio, recarga la parte afectada. RLS también aplica en tiempo real: cada cuenta solo recibe los cambios que puede ver.

---

## 9. Edge Functions (servidor)

Código en `supabase/functions/`. Corren en Deno. Se despliegan con `verify_jwt = false` porque cada una revisa por su cuenta el token y que quien llama sea una administradora activa.

| Función | Entrada (JSON) | Qué hace |
| --- | --- | --- |
| `crear-cuenta-trabajador` | `{ trabajador_id, email, password }` | Crea la cuenta en Auth, su perfil con rol `trabajador` (con cambio de contraseña obligatorio) y la vincula a la ficha. Si un paso falla, deshace los anteriores. |
| `restablecer-contrasena-trabajador` | `{ trabajador_id, password }` | Pone una contraseña nueva (solo a cuentas de especialista), obliga a cambiarla al entrar y cierra sus sesiones abiertas. |

Las dos piden una contraseña de al menos 8 caracteres y devuelven mensajes legibles en español. Usan las variables de entorno `SUPABASE_URL` y `SUPABASE_SERVICE_ROLE_KEY`, que Supabase da automáticamente y nunca están en la app.

Para desplegar:

```powershell
supabase functions deploy crear-cuenta-trabajador --project-ref qrqsunhkbahoumvptxlp --no-verify-jwt
supabase functions deploy restablecer-contrasena-trabajador --project-ref qrqsunhkbahoumvptxlp --no-verify-jwt
```

---

## 10. Configuración del proyecto Supabase

| Elemento | Valor |
| --- | --- |
| Id del proyecto | `qrqsunhkbahoumvptxlp` |
| URL | `https://qrqsunhkbahoumvptxlp.supabase.co` |
| Base de datos | PostgreSQL 17 |
| Plan | Gratuito |
| Extensiones | `btree_gist` (exclusión de traslapes), `pgcrypto` y `uuid-ossp` (ids), `pg_stat_statements` (estadísticas), `supabase_vault` |
| Autenticación | Correo y contraseña. Registro público cerrado: las cuentas las crea la administración. |
| Esquemas propios | `public` (la app) y `respaldo_20261128` (copia de los datos antes de la limpieza del 28/11/2026; no expuesto a la app) |

Notas del plan gratuito:

- No incluye respaldos automáticos.
- El proyecto se pausa tras 7 días sin uso y se reactiva desde el panel.
- No incluye la protección contra contraseñas filtradas.

### Migraciones aplicadas

| Versión | Nombre | Contenido |
| --- | --- | --- |
| 20261029000000 | esquema_base | Tablas base, restricciones y configuración del spa. |
| 20261029024921 | perfiles_select_own | Cada cuenta lee su propio perfil. |
| 20261029070247 | rls_roles | Primeras políticas RLS por rol. |
| 20261117055619 | operacion_completa | Cabinas, pagos, promociones, historial, auditoría y funciones de la operación. |
| 20261117055742 | ajustes_seguridad_indices | Permisos de funciones e índices. |
| 20261117061502 | guardar_cita_resolver_solicitud | Funciones de guardado de citas y solicitudes. |
| 20261118014011 | realtime_operacion | Tablas en Realtime. |
| 20261127212222 | estado_cita_y_edicion_sin_mover | Reglas de estado y edición. |
| 20261127212302 | correcciones_revision | Correcciones de la revisión del equipo. |
| 20261127212321 | guardado_en_un_paso | Guardados atómicos y cierre de sesiones. |
| 20261127214030 | rendimiento_politicas_indices | Una política por acción e índices de llaves foráneas. |
| 20261127230000 | reglas_del_equipo | Cobros por validar, contraseña obligatoria, nombres únicos, por reasignar, paquetes con sesiones. |

Reglas para cambiar la base: ver `README.md`, sección *Base de datos*.

---

## 11. Configuración de la aplicación

| Elemento | Valor / ubicación |
| --- | --- |
| Nombre / versión | `luna_spa` 0.1.0+1 (`pubspec.yaml`) |
| Plataforma | Windows (escritorio) |
| SDK | Dart ≥ 3.12 (Flutter estable) |
| Conexión | `lib/main.dart`. `SUPABASE_URL` y `SUPABASE_PUBLISHABLE_KEY` traen por defecto los del proyecto y se pueden cambiar con `--dart-define`. |
| Sesión | Guardada cifrada con DPAPI de Windows (`flutter_secure_storage`, `lib/core/secure_session_storage.dart`). |
| Cierre por inactividad | 30 minutos sin uso, revisado cada minuto (`lib/widgets/inactivity_logout.dart`). |
| Zona horaria | Se toma de `configuracion_spa.zona_horaria`; si la computadora tiene otra, la barra superior lo avisa (`lib/core/utils/spa_clock.dart`). |
| Letra mínima | 12 px en texto y 11 px en etiquetas (`lib/core/theme/readable.dart`). |
| Moneda | Pesos mexicanos, formato `es_MX` con centavos. |

Dependencias principales:

| Paquete | Versión | Uso |
| --- | --- | --- |
| supabase_flutter | ^2.12.4 | Auth, base de datos, Realtime y Edge Functions. |
| provider | ^6.1.2 | Estado compartido. |
| flutter_secure_storage | ^11.2.0 | Sesión cifrada. |
| timezone | ^0.11.2 | Hora del spa. |
| intl | ^0.19.0 | Fechas y moneda en español. |
| google_fonts | ^6.2.1 | Tipografía. |
| flutter_lints | ^6.0.0 | Análisis estático (desarrollo). |

### Cuentas

| Tipo | Cómo se crea |
| --- | --- |
| Administración | Panel de Supabase → *Authentication → Users → Add user*, y su fila en `perfiles` con rol `administrador`. |
| Especialista | Desde la app: *Trabajadores* → menú ⋮ de la tarjeta → **Crear cuenta de acceso**. |

### Verificación

```powershell
flutter analyze
flutter test
```

Estado al 29/11/2026: análisis sin incidencias y 142 pruebas correctas.
