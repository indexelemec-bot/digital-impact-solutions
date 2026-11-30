// Aviso por correo de cada prospecto de la landing.
// Variables de entorno en Vercel:
//   RESEND_API_KEY  (obligatoria; sin ella responde 503 y la página usa el respaldo de WhatsApp)
//   LEAD_TO         destinatario; por defecto el correo de la agencia
//   LEAD_FROM       remitente de un dominio verificado en Resend

const TO = process.env.LEAD_TO || "sdigitalimpact@gmail.com";
const FROM = process.env.LEAD_FROM || "Web Digital Impact Solutions <notificaciones@digitalimpactsolutions.org>";

const esc = (v) => String(v ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
const clip = (v, n) => String(v ?? "").trim().slice(0, n);

module.exports = async (req, res) => {
  if (req.method !== "POST") return res.status(405).json({ ok: false });
  if (!process.env.RESEND_API_KEY) return res.status(503).json({ ok: false, error: "sin_configurar" });

  let b = req.body;
  if (typeof b === "string") { try { b = JSON.parse(b); } catch (_) { b = null; } }
  if (!b || typeof b !== "object") return res.status(400).json({ ok: false });
  if (b.sitio) return res.status(200).json({ ok: true }); // campo trampa para bots

  const nombre = clip(b.nombre, 160);
  const tel = clip(b.telefono, 40).replace(/\D/g, "");
  if (nombre.length < 2 || tel.length < 10 || tel.length > 15 || b.consentimiento !== true) {
    return res.status(400).json({ ok: false, error: "datos_invalidos" });
  }
  const correo = clip(b.correo, 200);
  const filas = [
    ["Nombre", nombre],
    ["Empresa", clip(b.empresa, 160)],
    ["WhatsApp", tel],
    ["Correo", correo],
    ["Servicio de interés", clip(b.servicio, 120)],
    ["Tipo de empresa", clip(b.tipo_empresa, 120)],
    ["Web o redes", clip(b.web_redes, 200)],
    ["Presupuesto", clip(b.presupuesto, 80)],
    ["Mensaje", clip(b.mensaje, 2000)],
    ["Origen", b.canal === "boton_whatsapp" ? "Botón de WhatsApp" : "Formulario de cotización"],
    ["Campaña", [b.utm_source, b.utm_medium, b.utm_campaign].filter(Boolean).map((x) => clip(x, 120)).join(" / ")],
  ].filter(([, v]) => v);

  const html =
    `<div style="font-family:Arial,sans-serif;font-size:15px;color:#140c0d">` +
    `<h2 style="margin:0 0 14px;color:#6d0f20">Nuevo prospecto desde la página web</h2>` +
    `<table cellpadding="0" cellspacing="0" style="border-collapse:collapse">` +
    filas.map(([k, v]) => `<tr><td style="padding:7px 16px 7px 0;color:#6f6264;vertical-align:top;white-space:nowrap">${esc(k)}</td><td style="padding:7px 0;white-space:pre-wrap">${esc(v)}</td></tr>`).join("") +
    `</table>` +
    `<p style="margin:20px 0 0"><a href="https://wa.me/${tel.length === 10 ? "1" + tel : tel}" style="background:#6d0f20;color:#fff;padding:11px 18px;text-decoration:none;font-weight:bold">Escribirle por WhatsApp</a></p>` +
    `</div>`;
  const text = filas.map(([k, v]) => `${k}: ${v}`).join("\n");

  try {
    const r = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: { Authorization: `Bearer ${process.env.RESEND_API_KEY}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        from: FROM,
        to: [TO],
        subject: `Nuevo prospecto: ${nombre}${b.empresa ? " · " + clip(b.empresa, 80) : ""}`,
        html,
        text,
        ...(/^\S+@\S+\.\S+$/.test(correo) ? { reply_to: correo } : {}),
      }),
    });
    if (!r.ok) return res.status(502).json({ ok: false, error: "correo_rechazado" });
    return res.status(200).json({ ok: true });
  } catch (_) {
    return res.status(502).json({ ok: false, error: "correo_fallo" });
  }
};
