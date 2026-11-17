-- Ajustes tras revisar los avisos de Supabase.
-- 1. saldo_cita ya no se expone como RPC: cualquier cuenta podía consultar el
--    saldo de cualquier cita. Los triggers que la usan pasan a security
--    definer para seguir llamándola.
-- 2. Índices para las búsquedas más frecuentes por llave foránea.

alter function public.validar_estado_cita() security definer;
alter function public.validar_pago() security definer;
revoke execute on function public.saldo_cita(uuid) from public, anon, authenticated;

create index if not exists idx_historial_citas_cita on public.historial_citas (cita_id, creado_en);
create index if not exists idx_solicitudes_trabajador on public.solicitudes_horario (trabajador_id, inicio);
create index if not exists idx_trabajador_servicio_servicio on public.trabajador_servicio (servicio_id);
create index if not exists idx_cita_servicios_servicio on public.cita_servicios (servicio_id);
create index if not exists idx_notas_atencion_cliente on public.notas_atencion (cliente_id, creado_en desc);
