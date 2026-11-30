# Digital Impact Solutions — landing

Landing estática (HTML/CSS/JS, sin build). Fase 1 del plan web + CRM.

- `index.html`: página completa. Configuración en el objeto `CFG` al final (WhatsApp, Supabase).
- `img/`: logo e imágenes.
- `db/001_embudo.sql`: esquema del embudo (prospectos, etapas, historial, RPC pública `create_lead`). Aplicado en el proyecto Supabase `xacsastytilvkqrsxrjw` (org Paginas Web 1).

Si el guardado falla, el formulario cae al respaldo: envía los datos por WhatsApp.
La página es indexable (canonical: digitalimpactsolutions.org). Supabase está desactivado por decisión del cliente; los prospectos llegan por correo.

## Aviso por correo
`api/lead.js` envía cada prospecto por correo con Resend. Requiere la variable `RESEND_API_KEY` en Vercel
(opcionales: `LEAD_TO`, `LEAD_FROM`). Sin la llave responde 503 y la página usa el respaldo de WhatsApp.
