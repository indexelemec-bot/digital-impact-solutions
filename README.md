# Digital Impact Solutions — landing

Landing estática (HTML/CSS/JS, sin build). Fase 1 del plan web + CRM.

- `index.html`: página completa. Configuración en el objeto `CFG` al final (WhatsApp, Supabase).
- `img/`: logo e imágenes.
- `db/001_embudo.sql`: esquema del embudo (prospectos, etapas, historial, RPC pública `create_lead`). Aún no aplicado.

Mientras `CFG.supabaseUrl` esté vacío, el formulario no guarda: envía los datos por WhatsApp.
La página lleva `noindex` hasta el lanzamiento.
