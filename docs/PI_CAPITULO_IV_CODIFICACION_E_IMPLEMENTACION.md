# Capítulo IV: Resultados

## Descripción y aplicación de la fase de codificación

### Descripción

La fase de codificación, también llamada de construcción o programación, es la etapa del ciclo de vida del software en la que el diseño se traduce a un lenguaje que la computadora puede ejecutar. Sommerville (2011) la describe como el proceso de convertir la especificación del sistema en un sistema ejecutable. Pressman y Maxim (2021) señalan que en esta etapa se genera el código fuente y se realizan las pruebas que permiten descubrir errores antes de entregar el producto.

En un sistema de información con base de datos, la codificación tiene dos frentes que avanzan juntos:

1. **La base de datos.** El modelo entidad-relación del diseño se transforma en objetos reales del gestor:
   - tablas, llaves primarias y foráneas, restricciones e índices, escritos en el lenguaje de definición de datos (DDL);
   - funciones, procedimientos y disparadores (triggers) que garantizan las reglas del negocio;
   - permisos de acceso para cada tipo de usuario.
2. **La aplicación.** Se programan las pantallas, la lógica y, sobre todo, el **enlace con la base de datos**: la forma en que la aplicación se conecta, se identifica, consulta, inserta y actualiza información y maneja los errores que la base le devuelve.

La fase termina cuando el código cumple los requerimientos y pasa las pruebas definidas.

### Aplicación

#### Herramientas utilizadas

| Elemento | Herramienta |
| --- | --- |
| Gestor de base de datos | PostgreSQL 17, alojado en la nube mediante Supabase |
| Lenguaje de la base de datos | SQL (DDL y DML) y PL/pgSQL para funciones y triggers |
| Lenguaje y framework de la aplicación | Dart con Flutter, compilado como aplicación de escritorio para Windows |
| Biblioteca de conexión | `supabase_flutter` (cliente oficial de Supabase) |
| Control de versiones | Git y GitHub, con una rama por integrante e integración en la rama principal |

#### Codificación de la base de datos

El modelo de datos se implementó en **24 tablas**, agrupadas en:

- cuentas y personal;
- catálogo de servicios;
- agenda de citas;
- cobros;
- promociones y paquetes;
- registro de cambios;
- configuración del spa.

Todo el esquema se escribió como **migraciones**: archivos SQL numerados que se ejecutan en orden y permiten reconstruir la base desde cero. El proyecto tiene 12 migraciones. Antes de aplicar cada una, se probó dentro de una transacción que se deshacía al final (`BEGIN … ROLLBACK`), para comprobar que no rompía datos existentes.

**1. Tablas, llaves y restricciones (DDL).** Cada tabla tiene:

- una llave primaria de tipo `uuid`;
- llaves foráneas que mantienen la integridad referencial;
- restricciones `CHECK` que impiden datos inválidos desde la propia base.

Por ejemplo, la tabla de citas:

```sql
create table public.citas (
  id uuid default gen_random_uuid() not null,
  cliente_id uuid not null,
  estado text default 'pendiente' not null,
  inicio timestamp with time zone not null,
  fin timestamp with time zone not null,
  constraint citas_pkey primary key (id),
  constraint citas_check check (inicio < fin),
  constraint citas_estado_check check (estado in
    ('pendiente','confirmada','en_proceso','finalizada','cancelada','no_asistio')),
  constraint citas_cliente_id_fkey foreign key (cliente_id) references public.clientes(id)
);
```

Las relaciones de muchos a muchos se resolvieron con tablas intermedias de llave compuesta:

- `trabajador_servicio`: qué servicios puede dar cada especialista.
- `promocion_servicios`: qué servicios incluye cada promoción.
- `paquete_cliente_servicios`: cuántas sesiones de cada servicio trae un paquete vendido.

**2. Restricción de exclusión para evitar traslapes.** El problema central del spa era la doble reservación. Se resolvió con una restricción de exclusión de PostgreSQL. Esta compara rangos de tiempo e impide que dos citas activas ocupen la misma cabina en horarios que se cruzan, aunque dos computadoras guarden en el mismo instante:

```sql
alter table public.citas
  add constraint citas_cabina_sin_traslape
  exclude using gist (cabina_id with =, tstzrange(inicio, fin, '[)') with &&)
  where (cabina_id is not null and estado in ('pendiente','confirmada','en_proceso'));
```

**3. Índices.** Se crearon índices sobre las columnas más consultadas:

- fecha de la cita;
- clienta;
- especialista;
- llaves foráneas.

Además hay índices **GiST** sobre rangos de tiempo para detectar choques de horario de forma eficiente, e índices únicos sobre `lower(btrim(nombre))` para que no se repitan nombres de especialistas ni de servicios, aunque se escriban con otras mayúsculas o con espacios.

**4. Funciones almacenadas (PL/pgSQL).** Las operaciones que modifican varias tablas a la vez se programaron como funciones dentro de la base. Así se ejecutan completas o no se ejecutan (atomicidad):

| Función | Para qué sirve |
| --- | --- |
| `guardar_cita` | Registra o edita la cita y su servicio en un solo paso, respetando lo ya cobrado. |
| `registrar_pago` | Registra el cobro. Si una especialista cobra en efectivo, queda "por validar". |
| `iniciar_cita` / `finalizar_cita` | Cambian el estado y registran la hora real de atención. |
| `resolver_solicitud` | Aprueba o rechaza un permiso, reasigna citas y bloquea la agenda. |
| `vender_paquete` / `usar_sesion_paquete` | Venden un paquete a una clienta y descuentan sesiones. |
| `saldo_cita` | Calcula el total y lo pagado de una cita. |

**5. Disparadores (triggers).** Se programaron disparadores que se ejecutan automáticamente:

- **`validar_asignacion_cita`:** antes de asignar una especialista, verifica que esté activa, que esté autorizada para el servicio, que no tenga otra cita a esa hora y que no tenga un permiso aprobado en ese horario.
- **`validar_estado_cita`:** solo permite los cambios de estado válidos (por ejemplo, de *confirmada* a *en proceso*) y no deja finalizar una cita con saldo pendiente.
- **`validar_pago`:** impide cobrar más del saldo y reembolsar más de lo cobrado.
- **`registrar_historial_cita` y `registrar_auditoria`:** guardan quién hizo cada cambio, cuándo y qué valores tenía antes, en las tablas `historial_citas` y `auditoria`.

**6. Seguridad a nivel de fila (Row Level Security).** Se activó RLS en las 24 tablas y se escribieron políticas por acción (consultar, insertar, actualizar, eliminar). Dos funciones auxiliares deciden los permisos:

- `es_admin()`: indica si la cuenta es de administración y está activa;
- `trabajador_actual()`: devuelve la ficha de la especialista que inició sesión.

Por ejemplo, una especialista solo puede consultar las citas en las que ella atiende:

```sql
create policy citas_select on public.citas for select to authenticated
using ( (select es_admin())
     or exists (select 1 from cita_servicios cs
                where cs.cita_id = citas.id
                  and cs.trabajador_id = (select trabajador_actual())) );
```

De esta forma, la seguridad no depende de la aplicación: aunque alguien la modificara, la base de datos no le entregaría información que no le corresponde.

#### Implementación del enlace entre la base de datos y la aplicación

El enlace se programó en capas. Las pantallas nunca consultan la base directamente: piden la información a una capa de servicios, y esta a una capa de acceso a datos (repositorio).

**1. Conexión.** Al iniciar, la aplicación crea la conexión con Supabase usando dos datos: la **URL del proyecto** y una **clave publicable**. La clave publicable solo identifica el proyecto; lo que cada persona puede hacer lo deciden la autenticación y RLS. La clave secreta del proyecto nunca se incluye en la aplicación.

**2. Autenticación.**

1. La persona inicia sesión con su correo y contraseña mediante Supabase Auth.
2. La aplicación consulta la tabla `perfiles` para conocer su rol (administración o especialista) y si su cuenta está activa.
3. Según el rol, abre el panel correspondiente.

La sesión se guarda cifrada en la computadora con el mecanismo de protección de datos de Windows (DPAPI) y se cierra sola tras 30 minutos sin uso.

**3. Capa de acceso a datos (repositorio).** Concentra todas las operaciones con la base y usa tres mecanismos:

- **Consultas directas a tablas** (equivalentes a `SELECT` e `INSERT`) para leer catálogos, clientas o citas. Una cita se trae junto con sus servicios y pagos en una sola consulta, aprovechando las llaves foráneas.
- **Llamadas a funciones almacenadas (RPC)** para las operaciones con reglas, como `guardar_cita` o `registrar_pago`.
- **Funciones del servidor (Edge Functions)** para lo que requiere privilegios especiales, como crear la cuenta de acceso de una especialista. Estas funciones corren en el servidor de Supabase, donde está la clave secreta.

Una capa de conversión (*mappers*) traduce los datos entre la base y la aplicación. Por ejemplo, el estado `en_proceso` de la base se muestra en pantalla como "En curso".

**4. Guardado y manejo de errores.**

- Cuando la persona guarda un cambio, se refleja de inmediato en pantalla y se envía a la base en segundo plano, en una cola ordenada.
- Si la base lo rechaza (por ejemplo, porque el horario ya está ocupado o el cobro supera el saldo), la aplicación recarga los datos reales y muestra el motivo en un mensaje comprensible para la persona usuaria.

**5. Sincronización en tiempo real.** Mediante Supabase Realtime, la aplicación recibe un aviso cada vez que otra computadora modifica alguna de las 15 tablas publicadas, y recarga solo la información afectada. Así, si en recepción se agenda una cita, la especialista la ve en su agenda sin recargar la pantalla.

**6. Zona horaria.** Las fechas se almacenan en UTC y la aplicación las muestra en la hora del spa (America/Hermosillo), tomada de la tabla `configuracion_spa`. Así no importa la configuración de cada computadora.

#### Pruebas de la codificación

Para comprobar el código se elaboraron **142 pruebas automatizadas**. Revisan:

- las reglas de citas, pagos, horarios y paquetes;
- la conversión de datos entre la base y la aplicación;
- la sincronización;
- la navegación según el rol.

Además se ejecutó el análisis estático del código sin incidencias y, después de cada migración, los asesores de seguridad y rendimiento de Supabase.

---

## Descripción y aplicación de la fase de implementación

### Descripción

La fase de implementación, también conocida como despliegue o puesta en marcha, es la etapa en la que el sistema terminado y probado se instala en el entorno real del cliente y se pone a disposición de las personas usuarias. Según Pressman y Maxim (2021), el despliegue incluye la entrega del software, el soporte y la retroalimentación del cliente. Sommerville (2011) agrega que esta fase considera la instalación, la configuración, la migración o carga de datos y la capacitación.

En un sistema con base de datos, la implementación incluye:

- **Preparar la base de datos de producción:** crear o migrar el esquema, configurar los usuarios y permisos, y cargar los datos iniciales.
- **Instalar la aplicación cliente** en las computadoras destino, verificando que cumplan los requisitos de hardware, software y red.
- **Verificar** que el sistema funcione correctamente en el entorno real.
- **Capacitar** a las personas usuarias y definir el mantenimiento, los respaldos y las actualizaciones.

### Aplicación

#### Arquitectura de despliegue

Luna Spa usa una arquitectura **cliente-servidor en la nube**:

- La **base de datos** se encuentra en Supabase (PostgreSQL 17), por lo que en el spa no se instala ningún servidor ni gestor de base de datos.
- En cada computadora del spa solo se instala la **aplicación de escritorio**, que se comunica con la base por internet mediante conexiones cifradas (HTTPS).
- Varias computadoras pueden trabajar al mismo tiempo sobre la misma información, sincronizadas en tiempo real.

#### Implementación de la base de datos

La base de datos de producción ya se encuentra implementada:

1. Se aplicaron en orden las 12 migraciones del esquema: tablas, restricciones, índices, funciones, triggers, políticas de seguridad y publicación en tiempo real.
2. Se desplegaron las dos funciones del servidor para la gestión de cuentas: crear la cuenta de una especialista y restablecer su contraseña.
3. Se verificó que la seguridad por filas (RLS) estuviera activa en las 24 tablas y se revisaron los asesores de seguridad y rendimiento de Supabase.
4. Se limpiaron los datos de prueba y se conservó un respaldo de ellos en un esquema separado.

Una vez aprobado el sistema, se realizarán los siguientes pasos:

- **Cuentas:** crear la cuenta de administración de la dueña y eliminar las cuentas de prueba.
- **Datos iniciales:** la administración los cargará desde la propia aplicación:
  - cabinas;
  - categorías y servicios con su precio y duración;
  - especialistas con su horario y los servicios que pueden dar;
  - promociones vigentes.
- **Cuentas de especialistas:** se crearán desde la aplicación. Cada especialista deberá cambiar su contraseña al entrar por primera vez.

#### Requisitos de la máquina destino

| Tipo | Requisito |
| --- | --- |
| Hardware | Computadora con procesador de 64 bits, 4 GB de RAM o más, unos 100 MB libres en disco y pantalla de al menos 1366 × 768. |
| Software | Windows 10 u 11 de 64 bits y Microsoft Visual C++ Redistributable (x64), que incluye el instalador. |
| Red | Conexión a internet estable; no requiere configuración especial del firewall, porque la aplicación solo realiza conexiones de salida por HTTPS. |

#### Instalación de la aplicación en la máquina destino

1. **Generación de la versión final.** El equipo compila la versión de producción con `flutter build windows --release`. El resultado es una carpeta con:
   - el ejecutable `LunaSpa.exe`, con el nombre y el ícono del negocio;
   - las bibliotecas que necesita para funcionar;
   - la carpeta de recursos de la aplicación.
2. **Empaquetado.** Con la herramienta Inno Setup se genera un único instalador, `LunaSpa-Setup-1.0.0.exe`, que:
   - copia los archivos a `C:\Program Files\Luna Spa`;
   - instala los componentes de Visual C++ si faltan;
   - crea los accesos directos en el escritorio y en el menú Inicio;
   - registra el desinstalador en Windows.
3. **Instalación en el spa:**
   1. Se copia el instalador a la computadora (USB o descarga).
   2. Se ejecuta con una cuenta de administrador de Windows y se sigue el asistente.
   3. Como el instalador no cuenta con firma digital comercial, Windows puede mostrar el aviso "Windows protegió su PC". Se continúa con **Más información → Ejecutar de todas formas**.
4. **Primer arranque.** Se abre Luna Spa desde el escritorio y se inicia sesión con la cuenta de administración.

#### Verificación de la instalación

| Prueba | Resultado esperado |
| --- | --- |
| Iniciar sesión como administración | Se abre el panel con los datos cargados. |
| Revisar la barra superior | Indica que la aplicación está conectada y sin aviso de zona horaria distinta. |
| Agendar y cancelar una cita de prueba | Se guarda sin errores. |
| Abrir la aplicación en una segunda computadora | La cita aparece sin recargar la pantalla. |
| Iniciar sesión como especialista | Solo ve su propia agenda y sus citas. |

#### Capacitación y puesta en marcha

- Se capacitará a la dueña y a las especialistas con apoyo del manual de usuario.
- Se recomienda un periodo de prueba de una a dos semanas, usando el sistema junto con el método actual del spa, antes de depender únicamente de él.

#### Mantenimiento

- **Base de datos:** a petición de la dueña, la administrará el equipo de desarrollo. Cualquier cambio se hará con una migración nueva, probada antes de aplicarse.
- **Actualizaciones:** se generará un nuevo instalador y se instalará sobre la versión anterior. La información no se pierde porque está almacenada en la nube.
- **Respaldos:** el proyecto usa el plan gratuito de Supabase, que no incluye respaldos automáticos, por lo que queda pendiente definir un respaldo periódico en la computadora del negocio.

---

### Referencias

Pressman, R. S., & Maxim, B. R. (2021). *Ingeniería del software: Un enfoque práctico* (9.ª ed.). McGraw-Hill.

Sommerville, I. (2011). *Ingeniería de software* (9.ª ed.). Pearson Educación.

The PostgreSQL Global Development Group. (2024). *PostgreSQL documentation*. https://www.postgresql.org/docs/

Supabase. (s. f.). *Supabase documentation*. https://supabase.com/docs
