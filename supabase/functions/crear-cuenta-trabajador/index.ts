// Crea la cuenta de acceso de una especialista y la vincula a su ficha.
//
// Crear usuarios requiere la clave secreta de Supabase (service role), que
// nunca debe estar en la app. Esta función corre en el servidor de Supabase,
// donde la clave está disponible como variable de entorno, y solo atiende a
// una cuenta de administración activa.
//
// Entrada (JSON): { trabajador_id, email, password }
// Resultado: { perfil_id } o { error } con un mensaje legible.
//
// La app es de escritorio: no necesita CORS, así que no se habilita. Los
// errores internos se registran en el servidor y la app recibe un mensaje
// general.

import { createClient } from "jsr:@supabase/supabase-js@2";

const GENERIC_ERROR = "No se pudo crear la cuenta. Intenta de nuevo en un momento.";

function respond(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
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
    const message = createError?.message ?? "";
    if (/already|registered|exists/i.test(message)) {
      return respond(409, { error: "Ese correo ya tiene una cuenta. Usa otro correo." });
    }
    if (/weak|pwned|known|characters/i.test(message)) {
      return respond(400, {
        error: "Esa contraseña es muy débil o aparece en filtraciones conocidas. Elige otra.",
      });
    }
    console.error("crear-cuenta-trabajador: createUser", createError);
    return respond(500, { error: GENERIC_ERROR });
  }
  const userId = created.user.id;

  const { error: profileError } = await db
    .from("perfiles")
    // La contraseña la puso la administración: se pide cambiarla al entrar.
    .insert({
      id: userId,
      nombre: trabajador.nombre,
      rol: "trabajador",
      activo: true,
      debe_cambiar_contrasena: true,
    });
  if (profileError) {
    await db.auth.admin.deleteUser(userId);
    console.error("crear-cuenta-trabajador: perfil", profileError);
    return respond(500, { error: GENERIC_ERROR });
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
    if (linkError) {
      console.error("crear-cuenta-trabajador: vincular", linkError);
      return respond(500, { error: GENERIC_ERROR });
    }
    return respond(409, {
      error: "Otra persona vinculó una cuenta a esta ficha al mismo tiempo.",
    });
  }

  return respond(200, { perfil_id: userId });
});
