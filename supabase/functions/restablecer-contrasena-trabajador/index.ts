// Asigna una contraseña nueva a la cuenta de una especialista (cuando la
// olvidó) y cierra las sesiones que tuviera abiertas. Solo la administración
// puede usarla, y solo sobre cuentas con rol trabajador: no sirve para
// cambiar la contraseña de otra administradora.
//
// Cambiar la contraseña de otra persona requiere la clave secreta de
// Supabase, que solo existe aquí, en el servidor.
//
// La app es de escritorio: no necesita CORS, así que no se habilita.
// Los errores internos se registran en el servidor y la app recibe un
// mensaje general.
//
// Entrada (JSON): { trabajador_id, password }
// Resultado: { ok: true } o { error } con un mensaje legible.

import { createClient } from "jsr:@supabase/supabase-js@2";

function respond(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

// Registra el detalle técnico y devuelve un mensaje general.
function fail(step: string, detail: unknown) {
  console.error(`restablecer-contrasena-trabajador: ${step}`, detail);
  return respond(500, {
    error: "No se pudo cambiar la contraseña. Intenta de nuevo en un momento.",
  });
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return respond(405, { error: "Método no permitido." });

  const db = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false, autoRefreshToken: false } },
  );

  // 1. Quien llama debe ser una administradora activa.
  const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
  const { data: caller, error: callerError } = await db.auth.getUser(token);
  if (callerError || !caller?.user) {
    return respond(401, { error: "Tu sesión expiró. Vuelve a iniciar sesión." });
  }
  const { data: admin } = await db
    .from("perfiles")
    .select("rol, activo")
    .eq("id", caller.user.id)
    .maybeSingle();
  if (admin?.rol !== "administrador" || admin?.activo !== true) {
    return respond(403, { error: "Solo la administración puede restablecer contraseñas." });
  }

  // 2. Datos.
  let body: { trabajador_id?: string; password?: string };
  try {
    body = await req.json();
  } catch {
    return respond(400, { error: "Solicitud no válida." });
  }
  const password = body.password ?? "";
  if (password.length < 8) {
    return respond(400, { error: "La contraseña debe tener al menos 8 caracteres." });
  }

  // 3. Solo cuentas de especialista vinculadas a su ficha.
  const { data: trabajador } = await db
    .from("trabajadores")
    .select("perfil_id")
    .eq("id", body.trabajador_id ?? "")
    .maybeSingle();
  if (!trabajador?.perfil_id) {
    return respond(404, { error: "Esta especialista no tiene cuenta de acceso." });
  }
  const { data: perfil } = await db
    .from("perfiles")
    .select("rol")
    .eq("id", trabajador.perfil_id)
    .maybeSingle();
  if (perfil?.rol !== "trabajador") {
    return respond(403, { error: "Solo se restablecen contraseñas de especialistas." });
  }

  const { error } = await db.auth.admin.updateUserById(trabajador.perfil_id, {
    password,
  });
  if (error) {
    // Los avisos de contraseña débil sí se muestran: ayudan a elegir otra.
    if (/weak|pwned|known|characters/i.test(error.message)) {
      return respond(400, {
        error: "Esa contraseña es muy débil o aparece en filtraciones conocidas. Elige otra.",
      });
    }
    return fail("updateUserById", error);
  }

  // 4. La contraseña la puso la administración: se pide cambiarla al entrar
  //    (migración reglas_del_equipo).
  const { error: flagError } = await db
    .from("perfiles")
    .update({ debe_cambiar_contrasena: true })
    .eq("id", trabajador.perfil_id);
  if (flagError) {
    // La contraseña ya cambió: se avisa en el registro sin fallar.
    console.error("restablecer-contrasena-trabajador: marcar cambio obligatorio", flagError);
  }

  // 5. Quien tuviera la sesión abierta queda fuera (función en la base,
  //    migración guardado_en_un_paso).
  const { error: signOutError } = await db.rpc("cerrar_sesiones_usuario", {
    p_user_id: trabajador.perfil_id,
  });
  if (signOutError) {
    // La contraseña ya cambió: se avisa en el registro sin fallar.
    console.error("restablecer-contrasena-trabajador: cerrar_sesiones_usuario", signOutError);
  }
  return respond(200, { ok: true });
});
