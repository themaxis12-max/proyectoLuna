-- Avisos en tiempo real: cuando una computadora guarda un cambio, las demás
-- con sesión abierta reciben el aviso y recargan sus datos.
-- Supabase Realtime respeta RLS: cada cuenta solo recibe los cambios de las
-- filas que puede ver (de un borrado solo llega el id).
-- No se publican auditoría, historial ni perfiles.

alter publication supabase_realtime add table
  public.clientes,
  public.categorias_servicio,
  public.servicios,
  public.trabajadores,
  public.trabajador_servicio,
  public.horarios_laborales,
  public.bloqueos_horario,
  public.cabinas,
  public.citas,
  public.cita_servicios,
  public.pagos,
  public.solicitudes_horario,
  public.promociones,
  public.promocion_servicios,
  public.pagos_personal;
