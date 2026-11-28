# Luna Spa

Aplicación de escritorio para Windows que centraliza la operación interna de un spa: citas, clientes, servicios y promociones, especialistas y sus horarios, cobros, pagos al personal, solicitudes de permiso y reportes. La usa el personal del spa (las clientas no entran a la app). Los datos se guardan en Supabase y se comparten entre computadoras en tiempo real.

## Cómo ejecutarla

Requisitos: Flutter con Dart 3.12 o superior, Visual Studio con las herramientas de escritorio de C++ y conexión a internet.

```powershell
flutter pub get
flutter run -d windows
```

Para tener la versión más reciente del equipo:

```powershell
git pull origin main
flutter pub get
```

El proyecto ya incluye la URL y la **clave publicable** del Supabase compartido (puede ir en la app; RLS decide qué ve cada cuenta). Las claves secretas y las contraseñas nunca se guardan en Git. Para apuntar a otro proyecto:

```powershell
flutter run -d windows --dart-define=SUPABASE_URL=https://otro-proyecto.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

Pruebas y análisis:

```powershell
flutter analyze
flutter test
```

## Roles y cuentas

| Rol | Qué puede hacer |
| --- | --- |
| Administración | Toda la operación: agenda, clientes, catálogo, especialistas, cobros, solicitudes, reportes y cuentas. |
| Especialista | Ver su agenda y sus clientes, confirmar, iniciar y finalizar sus citas, cobrarlas y pedir permisos. |

- El registro público está cerrado: las cuentas no se crean desde el login.
- **Especialistas:** la administración las registra en *Trabajadores* y, en el menú ⋮ de la tarjeta, usa **Crear cuenta de acceso** (correo y contraseña inicial) o **Restablecer contraseña**. Lo hacen las funciones del servidor de `supabase/functions/`.
- **Administración:** se crea en el panel de Supabase (*Authentication → Users → Add user*) y se le agrega su fila en `public.perfiles` con rol `administrador`.
- Cada persona puede cambiar su contraseña con **Cambiar contraseña**, en la barra lateral.
- La sesión se guarda cifrada en la computadora (DPAPI de Windows) y se cierra sola tras 30 minutos sin uso.
- El rol `recepcion` existe en la base pero todavía no tiene pantallas.

## Cómo funciona

- **Guardado:** cada acción se ve al instante en pantalla y se guarda en Supabase en segundo plano, en orden. Si la base la rechaza (horario ya ocupado, saldo pendiente, falta de permiso), la app recarga los datos reales y muestra el motivo en un aviso rojo.
- **Varias computadoras:** con Supabase Realtime, cuando una computadora guarda algo las demás se actualizan solas. La barra superior muestra el estado de la conexión y tiene un botón para actualizar a mano.
- **Hora del spa:** todas las fechas y horas usan la zona del spa (`configuracion_spa.zona_horaria`, America/Hermosillo), no la de cada computadora. Si una computadora tiene otra zona, la barra superior lo avisa.
- **Reglas en la base:** Postgres impide traslapes de especialista y de cabina, cobros por encima del saldo, finalizar con saldo pendiente y cambios de estado no permitidos, aunque dos computadoras guarden a la vez. Cada cambio de cita queda en el historial y los cambios importantes en la auditoría.
- **Montos:** en pesos mexicanos con centavos.

## Estructura

```text
lib/
  main.dart                     Arranque, Supabase, sesión y selección por rol
  core/                         Tema, formatos, ids, hora del spa, sesión cifrada
  models/                       Entidades del dominio
  data/                         Conexión con Supabase y conversiones app ↔ base
  services/                     Reglas del negocio, estado compartido y sesión
  screens/admin/                Pantallas de la administración
  screens/worker/               Pantallas de la especialista
  screens/auth/                 Inicio de sesión
  widgets/                      Controles y diálogos reutilizables
database/migrations/            Esquema completo de Supabase, en orden
supabase/functions/             Funciones del servidor (crear cuentas, restablecer contraseñas)
test/                           Pruebas automatizadas
```

## Base de datos

`database/migrations/` contiene el esquema completo como migraciones en orden: tablas, reglas de agenda y cobros, historial, auditoría, políticas RLS, Realtime y las funciones que usa la app. **Todas ya están aplicadas** en el proyecto compartido y el nombre de cada archivo coincide con su versión en Supabase.

Para cambiar la base:

1. Crear un archivo nuevo en `database/migrations/` (nunca editar uno ya aplicado).
2. Probarlo antes en una copia o dentro de una transacción que se deshace.
3. Aplicarlo **una sola vez** y renombrar el archivo con la versión que asigne Supabase.
4. Avisar al equipo: aplicar dos veces la misma migración falla a medias.

Si se cambia una función de `supabase/functions/`, hay que volver a desplegarla:

```powershell
supabase functions deploy crear-cuenta-trabajador --project-ref qrqsunhkbahoumvptxlp --no-verify-jwt
supabase functions deploy restablecer-contrasena-trabajador --project-ref qrqsunhkbahoumvptxlp --no-verify-jwt
```

(`--no-verify-jwt` porque cada función revisa por su cuenta que quien llama sea administración.)

## Estado

**Listo:** operación completa guardada en Supabase, permisos por rol, sincronización entre computadoras, cuentas de especialista desde la app (con cambio de contraseña obligatorio al entrar), hora del spa, sesión cifrada, las reglas y los ajustes visuales acordados por el equipo (cobros por validar, reembolsos, paquetes con sesiones, promociones al agendar, permisos sin sustituta, letra mínima, uso con teclado, contraste) y 142 pruebas automatizadas. `GUIA_PROYECTO.md` describe todo con más detalle.

**Pendiente:** validación del equipo, los profesores y la dueña; después, instalador de Windows, carga de datos reales y limpieza de los de prueba, cuenta de administración real, respaldos automáticos y decisión del plan de Supabase.

Notas del plan gratuito de Supabase: no tiene respaldos automáticos y el proyecto se pausa tras 7 días sin uso (se reactiva desde el panel).
