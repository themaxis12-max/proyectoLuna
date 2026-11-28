# Luna Spa: guía del proyecto

Este documento explica qué es Luna Spa, cómo está construido, qué hace hoy y qué falta para entregarlo a la dueña del spa. Para instalar y ejecutar la app, ver `README.md`.

## Propósito

Luna Spa es una aplicación de escritorio para la operación interna de un spa. Centraliza citas, clientes, servicios, promociones y paquetes, especialistas y sus horarios, cobros, pagos al personal, solicitudes de permiso y reportes. Las clientas no usan la aplicación: el personal registra las reservaciones que llegan por los canales habituales del spa.

Perfiles activos:

- **Administración:** toda la operación.
- **Especialista:** su agenda, la atención de sus citas, sus cobros y sus solicitudes de permiso.

## Tecnologías

| Elemento | Uso |
| --- | --- |
| Flutter y Dart | Aplicación de escritorio e interfaz. |
| Provider | Estado compartido de sesión y datos. |
| Supabase Auth | Inicio de sesión con correo y contraseña. |
| Supabase Database (Postgres) | Todos los datos de la operación y las reglas del negocio. |
| Row Level Security (RLS) | Qué puede ver y cambiar cada rol. |
| Supabase Realtime | Actualización automática entre computadoras. |
| Supabase Edge Functions | Crear cuentas y restablecer contraseñas de especialistas. |
| timezone, Intl, Google Fonts | Hora del spa, formatos de fecha y moneda, tipografía. |

La entrega está enfocada en **Windows**.

## Estructura del proyecto

```text
lib/
  main.dart                     Arranque, Supabase, sesión y selección por rol
  core/                         Tema, letra mínima, formatos, hora del spa, sesión cifrada
  models/                       Entidades del dominio
  data/                         Conexión con Supabase y conversiones app ↔ base
  services/                     Reglas del negocio, estado compartido, sesión y caja
  screens/admin/                Pantallas de la administración
  screens/worker/               Pantallas de la especialista
  screens/auth/                 Inicio de sesión
  widgets/                      Controles y diálogos reutilizables
database/migrations/            Esquema completo de Supabase, en orden
supabase/functions/             Funciones del servidor
test/                           Pruebas automatizadas
```

## Autenticación y cuentas

Para entrar se necesita una cuenta en Supabase Auth y su fila activa en `public.perfiles` con rol `administrador` o `trabajador`. Según el rol se abre el panel de administración o el portal de la especialista.

- El registro público está cerrado y el login no tiene accesos de demostración.
- La administración crea la cuenta de cada especialista desde *Trabajadores* (menú ⋮ → **Crear cuenta de acceso**) y puede **Restablecer contraseña**. En los dos casos la especialista debe cambiar la contraseña al entrar.
- La cuenta de administración se crea en el panel de Supabase.
- Cada persona puede cambiar su contraseña desde la barra lateral.
- La sesión se guarda cifrada (DPAPI de Windows) y se cierra sola tras 30 minutos sin uso.
- El rol `recepcion` existe en la base, pero no tiene pantallas.

## Funcionalidad

### Panel de administración

| Módulo | Qué hace |
| --- | --- |
| Inicio | Indicadores del día, próximas citas y avisos: cobros por validar y citas por reasignar. |
| Citas | Alta, edición, reprogramación, cancelación, estados, filtros y búsqueda; promoción o sesión de paquete al agendar. |
| Agenda | Vista diaria y semanal por especialista. |
| Clientes | Alta, edición, historial y paquetes vendidos. |
| Servicios | Catálogo, promociones y paquetes con sesiones por servicio. |
| Trabajadores | Fichas, especialidades, horarios, cuentas de acceso, pausa y pagos al personal. |
| Solicitudes | Aprobar o rechazar permisos, con o sin sustituta. |
| Reportes | Caja, métodos de pago, servicios y resumen operativo. |

### Portal de la especialista

| Módulo | Qué hace |
| --- | --- |
| Inicio | Resumen de la jornada y próximas citas. |
| Agenda | Sus citas: confirmar, iniciar, finalizar y cobrar. |
| Solicitudes | Permisos, ausencias o cambios de horario. |

### Reglas del negocio

Las reglas importantes las aplica la base de datos, aunque dos computadoras guarden a la vez:

- Sin traslapes de especialista ni de cabina; la cabina se asigna sola.
- Jornada, bloqueos por permiso y especialidades de cada especialista.
- Estados de cita: pendiente, confirmada, en curso, finalizada, cancelada y no asistió.
- No se cobra por encima del saldo ni se finaliza con saldo pendiente.
- Anticipo sugerido del 30 %.
- El efectivo que cobra una especialista queda **por validar** hasta que la administración lo confirma o lo rechaza.
- Los reembolsos los registra solo la administración y no superan lo cobrado.
- Nombres de especialistas y servicios sin repetir.
- Un permiso aprobado sin sustituta deja las citas **por reasignar**.
- Al pausar a una especialista se avisa de sus citas próximas.
- Paquetes: se venden a una clienta y cada cita usa una sesión; si la cita se cancela, la sesión regresa.
- Promociones de descuento: se aplican al agendar una cita nueva y quedan anotadas en la cita.
- Historial de cada cita y auditoría de los cambios importantes.

## Datos

Todo se guarda en Supabase. Cada acción se ve al instante en pantalla y se guarda en segundo plano; si la base la rechaza, la app recarga los datos reales y muestra el motivo. Las demás computadoras se actualizan solas. Las fechas y horas usan la zona del spa (America/Hermosillo).

## Pruebas

`test/` cubre reglas del negocio, conversión de datos, sincronización, hora del spa, montos, navegación por rol y las reglas acordadas por el equipo (`team_rules_test.dart`).

```powershell
flutter analyze
flutter test
```

Última verificación: análisis sin incidencias y 142 pruebas correctas.

## Pendiente para la entrega

1. Validación del equipo, los profesores y la dueña.
2. Limpiar los datos de prueba y cargar usuarios de prueba acordes al negocio.
3. Crear la cuenta de administración real.
4. Respaldos automáticos en la computadora de la dueña.
5. Instalador de Windows.
6. Decidir el plan de Supabase: el gratuito no tiene respaldos, se pausa tras 7 días sin uso y no incluye la protección contra contraseñas filtradas.

Regla 6 del documento del equipo: quedó fuera por decisión del equipo.

## Archivos clave

- `README.md`: instalación, ejecución y cómo cambiar la base.
- `lib/main.dart`: arranque, sesión y selección por rol.
- `lib/services/auth_service.dart`: inicio de sesión, perfiles y contraseñas.
- `lib/services/spa_data_service.dart`: reglas y estado de la operación.
- `lib/data/supabase_spa_repository.dart`: lectura, guardado y tiempo real con Supabase.
- `database/migrations/`: esquema completo de la base.
- `supabase/functions/`: funciones del servidor.
