# Luna Spa

Prototipo Flutter Desktop para Windows. Requiere Flutter y Visual Studio con herramientas de escritorio instaladas.

```powershell
flutter pub get
flutter run -d windows
```

El proyecto ya incluye la URL y la **clave publicable** de Supabase. No hace falta pasar `--dart-define` para usar el proyecto compartido. Para apuntar a otra instancia:

```powershell
flutter run -d windows --dart-define=SUPABASE_URL=https://otro-proyecto.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

Cada compañero debe usar su propia cuenta de Supabase Auth con una fila del mismo UUID en `public.perfiles`. Los roles admitidos por la app son `administrador` y `trabajador`; `recepcion` aún no tiene interfaz. Las contraseñas y claves secretas nunca se guardan en Git.

La autenticación y el rol son reales. Las pantallas de citas, clientes, pagos y horarios de esta rama aún usan datos **de demostración en memoria**: sus cambios no se guardan en Supabase ni se comparten entre equipos. La carpeta `database/migrations/` guarda el esquema completo de Supabase como migraciones en orden (tablas, reglas de agenda y pagos, historial, auditoría y políticas RLS); los nombres coinciden con las versiones aplicadas en el proyecto compartido. Para consultar horarios o crear solicitudes reales como trabajador, debe existir una fila en `public.trabajadores` asociada a su `perfil_id`.

Para incorporar trabajo nuevo de `main`, los compañeros pueden ejecutar `git pull origin main` desde su clon antes de modificar archivos.
