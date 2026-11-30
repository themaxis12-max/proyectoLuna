# Luna Spa — Fases de codificación e implementación

Documento para la memoria del proyecto. Para cada fase se explica en qué consiste (descripción) y cómo se llevó a cabo en Luna Spa (aplicación).

El detalle de tablas, relaciones y configuración está en `docs/MANUAL_TECNICO_BASE_DE_DATOS.md`.

---

## Fase de codificación

### Descripción

La fase de codificación convierte el diseño (pantallas aprobadas, modelo de datos y reglas del negocio) en un programa que funciona. Abarca:

- elegir las tecnologías,
- organizar el código por capas,
- escribir la interfaz y la lógica,
- construir la base de datos,
- conectar la aplicación con la base,
- comprobar con pruebas automatizadas que todo cumple lo especificado.

### Aplicación en el proyecto

#### Tecnologías elegidas

| Parte | Tecnología | Motivo |
| --- | --- | --- |
| Aplicación | Flutter (lenguaje Dart) para Windows | Una sola base de código, interfaz fiel al diseño y aplicación nativa de escritorio. |
| Base de datos | Supabase (PostgreSQL 17 en la nube) | Base relacional real, con autenticación, seguridad por filas y tiempo real incluidos, sin administrar un servidor propio. |
| Comunicación | Librería oficial `supabase_flutter` | Conecta la app con la base, la autenticación, el tiempo real y las funciones del servidor. |
| Estado de la app | `provider` | Comparte los datos entre todas las pantallas y las actualiza cuando cambian. |
| Control de versiones | Git y GitHub | Cada integrante trabaja en su rama; lo validado se integra en `main`. |

#### Organización del código por capas

```text
lib/
  screens/   ← Pantallas (lo que ve la persona)
  widgets/   ← Componentes y formularios reutilizables
  services/  ← Reglas del negocio y estado compartido (SpaDataService, AuthService)
  data/      ← Enlace con la base de datos (repositorio y conversiones)
  models/    ← Entidades del dominio: cita, cliente, servicio, pago, etc.
  core/      ← Tema, formatos, hora del spa, sesión cifrada
```

Cada capa solo habla con la de abajo. Las pantallas nunca consultan la base directamente: piden los datos a los servicios, y los servicios al repositorio. Así, si la base cambia, solo se modifica la capa `data/`.

#### Cómo se implementó el enlace entre la base de datos y la aplicación

El enlace se construyó en seis piezas.

**1. Inicialización de la conexión (`lib/main.dart`)**

Al abrir la app, antes de mostrar cualquier pantalla, se inicializa el cliente de Supabase con dos datos:

- la **URL del proyecto**;
- la **clave publicable**. Esta clave puede ir dentro de la app: solo identifica el proyecto y no da acceso a nada por sí sola.

```dart
await Supabase.initialize(
  url: const String.fromEnvironment('SUPABASE_URL', defaultValue: 'https://qrqsunhkbahoumvptxlp.supabase.co'),
  anonKey: const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY', defaultValue: 'sb_publishable_...'),
  authOptions: FlutterAuthClientOptions(localStorage: SecureSessionStorage()),
);
```

Los dos valores se pueden cambiar al compilar con `--dart-define`, por ejemplo para apuntar a un proyecto de pruebas. La clave secreta del proyecto **nunca** está en la aplicación.

**2. Autenticación y sesión (`lib/services/auth_service.dart`, `lib/core/secure_session_storage.dart`)**

1. La persona escribe su correo y contraseña; `AuthService` los envía a Supabase Auth (`signInWithPassword`).
2. Con la sesión abierta, consulta la tabla `perfiles` para saber su **rol** (administración o especialista) y si la cuenta está **activa**. Según el rol se abre el panel de administración o el portal de la especialista.
3. La sesión se guarda **cifrada con DPAPI de Windows**: solo el mismo usuario de Windows puede leerla. Por omisión Supabase la guardaría en texto plano.
4. Tras 30 minutos sin uso, la sesión se cierra sola.
5. Si la administración creó o restableció la contraseña, la app obliga a cambiarla antes de entrar.

**3. Repositorio: la única puerta a la base (`lib/data/`)**

- `spa_repository.dart` define una **interfaz** con todas las operaciones que necesita la app: cargar los datos, guardar una cita, registrar un pago, vender un paquete, etc.
- `supabase_spa_repository.dart` es la **implementación** con Supabase. Usa tres mecanismos:

| Mecanismo | Uso en la app | Ejemplo |
| --- | --- | --- |
| Consultas a tablas (`from(...).select()`) | Leer datos y guardar registros simples | Cargar clientes, servicios y citas con sus servicios y pagos en una sola consulta. |
| Funciones de la base (`rpc(...)`) | Operaciones que tocan varias tablas o tienen reglas | `guardar_cita`, `registrar_pago`, `iniciar_cita`, `finalizar_cita`, `resolver_solicitud`, `vender_paquete`. |
| Funciones del servidor (`functions.invoke(...)`) | Lo que requiere la clave secreta | Crear la cuenta de una especialista y restablecer su contraseña. |

- `db_mappers.dart` **traduce** entre los dos mundos. La base guarda `estado = 'en_proceso'` y montos en `numeric`; la app muestra "En curso" y trabaja con sus modelos. Cada tabla tiene su función de conversión de ida y de vuelta.

Gracias a la interfaz, las pruebas automatizadas usan un repositorio falso en memoria y no necesitan internet.

**4. Carga y guardado de datos (`lib/services/spa_data_service.dart`)**

- **Carga inicial:** al iniciar sesión se lanzan en paralelo las consultas de todas las tablas y la pantalla se llena con el resultado. RLS garantiza que una especialista solo reciba sus propias citas, clientas y pagos.
- **Guardado inmediato en pantalla:** cuando la persona guarda algo, el cambio se ve al instante. En segundo plano se envía a la base, en una **cola en orden**, para que dos cambios seguidos no se crucen.
- **Si la base rechaza el cambio**, por ejemplo por un horario ya ocupado o porque el cobro supera el saldo:
  - la app recarga los datos reales y descarta lo que no se guardó;
  - muestra el motivo en un aviso rojo, traducido del error técnico a un mensaje claro.

**5. Sincronización entre computadoras (Supabase Realtime)**

- La app abre un canal (`luna-spa-cambios`) que recibe un aviso cada vez que **otra** computadora cambia algo en la base.
- Los avisos se agrupan durante 0.8 segundos y luego se recarga solo lo necesario. Si el cambio fue en una cita, sus servicios o sus pagos, se recarga solo esa cita; si fue en otra tabla, se recarga todo.
- Si en ese momento hay un cambio propio sin terminar de guardar, la recarga se pospone para no borrarlo de la pantalla.
- La barra superior muestra el estado de la conexión y tiene un botón para actualizar a mano.

**6. Las reglas del negocio viven en la base**

La app valida los formularios para avisar pronto, pero la última palabra la tiene PostgreSQL. Así las reglas se cumplen aunque dos computadoras guarden al mismo tiempo:

- **Restricciones:** no hay dos citas en la misma cabina a la misma hora; los montos son positivos; los estados son válidos.
- **Triggers:**
  - una especialista no puede tener dos citas que se crucen;
  - debe estar autorizada para el servicio;
  - no se finaliza una cita con saldo pendiente;
  - cada cambio queda en el historial y en la auditoría.
- **Seguridad por filas (RLS):** cada consulta se filtra según quién la hace. Aunque alguien modificara la app, la base no le entregaría datos que no le corresponden.
- **Zona horaria del spa:** las fechas se guardan en UTC y la app las muestra en la hora del spa (America/Hermosillo), sin importar la configuración de cada computadora.

#### Construcción de la base de datos

El esquema se escribió como **migraciones SQL numeradas** en `database/migrations/`; hoy son 12. Cada migración se probó primero dentro de una transacción que se deshace y después se aplicó una sola vez al proyecto. Así cualquier persona puede reconstruir la base desde cero en el mismo orden.

#### Verificación durante la codificación

- **142 pruebas automatizadas** (`flutter test`) cubren:
  - reglas de citas, pagos y horarios;
  - conversiones entre la app y la base;
  - sincronización;
  - hora del spa;
  - navegación por rol;
  - reglas acordadas por el equipo.
- **Análisis estático** (`flutter analyze`) sin incidencias.
- Revisión de los asesores de seguridad y rendimiento de Supabase después de cada migración.

---

## Fase de implementación

### Descripción

La fase de implementación pone el sistema terminado en manos de quien lo va a usar. Abarca:

- preparar el entorno de producción,
- generar el instalador,
- instalarlo en las computadoras del negocio,
- configurar las cuentas reales,
- cargar los datos iniciales,
- verificar que todo funciona,
- capacitar a las personas usuarias,
- definir cómo se dará mantenimiento y se publicarán actualizaciones.

### Aplicación en el proyecto

> **Estado:** el instalador, las cuentas reales y la carga de datos se harán una vez aprobada la aplicación. Esta sección describe el procedimiento acordado.

#### 1. Requisitos de la computadora destino

| Requisito | Detalle |
| --- | --- |
| Sistema operativo | Windows 10 u 11 de 64 bits. |
| Internet | Obligatorio: los datos están en Supabase. Basta una conexión normal de oficina. |
| Espacio en disco | Unos 100 MB. |
| Pantalla | Resolución mínima recomendada de 1366 × 768. |
| Componentes | Microsoft Visual C++ Redistributable (x64); el instalador lo incluye. |
| Usuario de Windows | De preferencia uno por persona: la sesión guardada solo la puede leer el mismo usuario de Windows. |

No se instala ninguna base de datos ni servidor en la computadora del spa: todo está en la nube.

#### 2. Preparación del entorno de producción (lo hace el equipo)

1. **Base de datos:** el proyecto de Supabase ya tiene aplicadas las 12 migraciones, con RLS activo y las funciones del servidor desplegadas.
2. **Limpieza:** se borran las cuentas de prueba y el esquema de respaldo temporal `respaldo_20261128`.
3. **Cuenta de administración real:** se crea desde el panel de Supabase (*Authentication → Users → Add user*) y se agrega su fila en `perfiles` con rol `administrador`.
4. **Datos iniciales** cargados por la administración desde la app:
   - nombres de las cabinas;
   - categorías y servicios con precio y duración;
   - especialistas con su horario y los servicios que pueden dar;
   - promociones vigentes.
5. **Cuentas de especialistas:** desde *Trabajadores* → menú ⋮ → **Crear cuenta de acceso**. Cada especialista cambia su contraseña al entrar por primera vez.

#### 3. Generación del instalador (lo hace el equipo)

1. Integrar la versión aprobada en la rama `main` y marcarla con una etiqueta, por ejemplo `v1.0.0`.
2. Compilar la versión de producción:

   ```powershell
   flutter build windows --release
   ```

   El resultado queda en `build\windows\x64\runner\Release\`:

   | Archivo / carpeta | Contenido |
   | --- | --- |
   | `LunaSpa.exe` | La aplicación, con el ícono y el nombre de Luna Spa. |
   | `flutter_windows.dll` | Motor de Flutter. |
   | `flutter_secure_storage_windows_plugin.dll`, `app_links_plugin.dll`, `url_launcher_windows_plugin.dll` | Complementos: sesión cifrada y enlaces. |
   | `data\` | Recursos de la app: código compilado, fuentes y textos. |

   Los archivos y la carpeta tienen que ir juntos: `LunaSpa.exe` no funciona solo.
3. Empaquetar la carpeta con **Inno Setup** (gratuito) en un único `LunaSpa-Setup-1.0.0.exe` que:
   - copia los archivos a `C:\Program Files\Luna Spa\`;
   - instala el Visual C++ Redistributable si falta;
   - crea los accesos directos "Luna Spa" en el escritorio y en el menú Inicio;
   - registra el desinstalador en *Configuración → Aplicaciones*.

#### 4. Instalación en la máquina destino

1. Copiar `LunaSpa-Setup-1.0.0.exe` a la computadora del spa (USB o descarga).
2. Ejecutarlo con un usuario con permisos de administrador de Windows.
3. Como el instalador no tiene firma digital, Windows puede mostrar "Windows protegió su PC". Se elige **Más información → Ejecutar de todas formas**. Es normal en programas sin certificado comercial.
4. Seguir el asistente: aceptar la carpeta de instalación y marcar el acceso directo en el escritorio.
5. Al terminar, abrir **Luna Spa** desde el escritorio. No hace falta configurar el firewall: la app solo hace conexiones de salida por HTTPS.

#### 5. Primer arranque y verificación

| Paso | Resultado esperado |
| --- | --- |
| Abrir la app | Aparece la pantalla de inicio de sesión de Luna Spa. |
| Iniciar sesión con la cuenta de administración | Se abre el panel de administración con los datos cargados. |
| Revisar la barra superior | Indica que la app está conectada y no muestra aviso de zona horaria distinta. |
| Agendar una cita de prueba y cancelarla | Se guarda sin errores. |
| Abrir la app en una segunda computadora, si la hay | La cita de prueba aparece sola, sin recargar. |
| Iniciar sesión como especialista | Solo ve su agenda y sus citas. |
| Cerrar sesión y volver a abrir la app | Pide iniciar sesión de nuevo. |

#### 6. Capacitación y arranque

- Sesión con la dueña (administración) y con las especialistas, apoyada en el manual de usuario.
- Periodo de prueba recomendado de una a dos semanas, usando la app junto con el método actual del spa antes de depender solo de ella.

#### 7. Mantenimiento y actualizaciones

- **Base de datos:** la administran los integrantes del equipo, a petición de la dueña. Cualquier cambio se hace con una migración nueva, probada antes de aplicarse. Regla: agregar, no quitar, para no romper versiones anteriores de la app.
- **Publicar una versión nueva:**
  1. Probar en la rama de desarrollo.
  2. Integrar en `main` con una nueva etiqueta.
  3. Generar el instalador.
  4. Instalarlo encima del anterior: los datos no se pierden porque están en la nube.

  Está planeado agregar un aviso de "versión nueva disponible" dentro de la app.
- **Respaldos:** el proyecto usa el plan gratuito de Supabase, que no hace respaldos automáticos. El respaldo periódico en la computadora de la dueña queda pendiente de definir.
- **Desinstalar:** *Configuración → Aplicaciones → Luna Spa → Desinstalar*. Solo se borra el programa; los datos siguen en Supabase.
- **Contraseñas:**
  - Si una especialista olvida la suya, la administración la restablece desde la app.
  - Si la administración olvida la suya, el equipo la restablece desde el panel de Supabase.
