// Crea la cuenta de acceso de una especialista y la vincula a su ficha.
//
// Crear usuarios requiere la clave secreta de Supabase (service role), que
// nunca debe estar en la app. Esta función corre en el servidor de Supabase,
// donde la clave está disponible como variable de entorno, y solo atiende a
// una cuenta de administración activa.
//
// Entrada (JSON): { trabajador_id, email, password }
// Resultado: { perfil_id } o { error } con un mensaje legible.

import { createClient } from "jsr:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

function respond(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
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
  const { data: perfil } = await db
    .from("perfiles")
    .select("rol, activo")
    .eq("id", caller.user.id)
    .maybeSingle();
  if (perfil?.rol !== "administrador" || perfil?.activo !== true) {
    return respond(403, { error: "Solo la administración puede crear cuentas." });
  }

  // 2. Datos de la cuenta.
  let body: { trabajador_id?: string; email?: string; password?: string };
  try {
    body = await req.json();
  } catch {
    return respond(400, { error: "Solicitud no válida." });
  }
  const email = (body.email ?? "").trim().toLowerCase();
  const password = body.password ?? "";
  const trabajadorId = body.trabajador_id ?? "";
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) {
    return respond(400, { error: "El correo no es válido." });
  }
  if (password.length < 8) {
    return respond(400, { error: "La contraseña debe tener al menos 8 caracteres." });
  }

  const { data: trabajador } = await db
    .from("trabajadores")
    .select("id, nombre, perfil_id")
    .eq("id", trabajadorId)
    .maybeSingle();
  if (!trabajador) return respond(404, { error: "No se encontró la ficha de la especialista." });
  if (trabajador.perfil_id) {
    return respond(409, { error: "Esta especialista ya tiene una cuenta de acceso." });
  }

  // 3. Cuenta, perfil y vínculo. Si un paso falla se deshacen los anteriores.
  const { data: created, error: createError } = await db.auth.admin.createUser({
    email,
    password,
    email_confirm: true,
    user_metadata: { nombre: trabajador.nombre },
  });
  if (createError || !created?.user) {
    const taken = /already|registered|exists/i.test(createError?.message ?? "");
    return respond(taken ? 409 : 400, {
      error: taken
        ? "Ese correo ya tiene una cuenta. Usa otro correo."
        : `No se pudo crear la cuenta: ${createError?.message ?? "error desconocido"}`,
    });
  }
  const userId = created.user.id;

  const { error: profileError } = await db
    .from("perfiles")
    .insert({ id: userId, nombre: trabajador.nombre, rol: "trabajador", activo: true });
  if (profileError) {
    await db.auth.admin.deleteUser(userId);
    return respond(500, { error: `No se pudo crear el perfil: ${profileError.message}` });
  }

  const { data: linked, error: linkError } = await db
    .from("trabajadores")
    .update({ perfil_id: userId, email })
    .eq("id", trabajadorId)
    .is("perfil_id", null)
    .select("id");
  if (linkError || !linked?.length) {
    await db.from("perfiles").delete().eq("id", userId);
    await db.auth.admin.deleteUser(userId);
    return respond(409, {
      error: linkError
        ? `No se pudo vincular la cuenta: ${linkError.message}`
        : "Otra persona vinculó una cuenta a esta ficha al mismo tiempo.",
    });
  }

  return respond(200, { perfil_id: userId });
});
