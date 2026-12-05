import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return json({ error: "Method not allowed." }, 405);
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    if (!supabaseUrl || !serviceRoleKey || !anonKey) {
      throw new Error("Supabase environment variables are not configured.");
    }

    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return json({ error: "Missing authorization header." }, 401);
    }

    const caller = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authHeader } },
      auth: { persistSession: false },
    });
    const { data: userData, error: userError } = await caller.auth.getUser();
    if (userError || !userData.user) {
      return json({ error: "Invalid or expired session." }, 401);
    }

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false },
    });

    const { data: callerProfile, error: profileError } = await admin
      .from("profiles")
      .select("role, is_active")
      .eq("id", userData.user.id)
      .maybeSingle();
    if (profileError) throw profileError;
    if (
      !callerProfile ||
      callerProfile.role !== "admin" ||
      !callerProfile.is_active
    ) {
      return json(
        { error: "Only administrators can create accounts." },
        403,
      );
    }

    const body = await req.json();
    const email = String(body.email ?? "").trim().toLowerCase();
    const password = String(body.password ?? "");
    const fullName = String(body.fullName ?? "").trim();
    const employeeCode = String(body.employeeCode ?? "").trim();
    const position = body.position ? String(body.position).trim() : null;
    const department = body.department ? String(body.department).trim() : null;
    const role = body.role === "admin" ? "admin" : "employee";

    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) {
      return json({ error: "A valid email is required." }, 400);
    }
    if (password.length < 6) {
      return json(
        { error: "Password must be at least 6 characters." },
        400,
      );
    }
    if (!fullName || !employeeCode) {
      return json(
        { error: "Full name and employee ID are required." },
        400,
      );
    }

    const { data: created, error: createError } = await admin.auth.admin
      .createUser({
        email,
        password,
        email_confirm: true,
        user_metadata: {
          full_name: fullName,
          employee_code: employeeCode,
          position,
          department,
          role,
        },
      });

    if (createError) {
      const message = createError.message.toLowerCase();
      const codeTaken = message.includes("employee_code") ||
        message.includes("duplicate key");
      const emailTaken = !codeTaken &&
        (message.includes("already") || message.includes("email"));
      return json(
        {
          error: codeTaken
            ? "That employee ID is already in use."
            : emailTaken
            ? "An account with this email already exists."
            : createError.message,
        },
        400,
      );
    }

    const userId = created.user?.id;
    if (!userId) {
      throw new Error("User was created but no id was returned.");
    }

    const { error: upsertError } = await admin.from("profiles").upsert(
      {
        id: userId,
        email,
        full_name: fullName,
        employee_code: employeeCode,
        position,
        department,
        role,
        is_active: true,
      },
      { onConflict: "id" },
    );

    if (upsertError) {
      await admin.auth.admin.deleteUser(userId);
      const duplicate = upsertError.message
        .toLowerCase()
        .includes("duplicate");
      return json(
        {
          error: duplicate
            ? "That employee ID is already in use."
            : upsertError.message,
        },
        400,
      );
    }

    return json({ id: userId }, 200);
  } catch (error) {
    return json(
      {
        error: error instanceof Error ? error.message : String(error),
      },
      500,
    );
  }
});
