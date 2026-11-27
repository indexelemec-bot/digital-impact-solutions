-- Digital Impact Solutions · Fase 1: base de datos del embudo
-- La web pública solo puede llamar a create_lead(); no lee ni modifica nada.

create type lead_stage as enum (
  'nuevo','formulario_enviado','formulario_recibido','calificado',
  'reunion_agendada','reunion_realizada','propuesta_enviada',
  'seguimiento','ganado','nutre','perdido'
);
create type lead_source as enum ('pagina_web','instagram','whatsapp','referido','publicidad','otra');

create table leads (
  id              uuid primary key default gen_random_uuid(),
  nombre          text not null,
  empresa         text,
  telefono        text not null,
  correo          text,
  servicio        text,
  tipo_empresa    text,
  web_redes       text,
  presupuesto     text,
  mensaje         text,
  fuente          lead_source not null default 'pagina_web',
  canal           text,                         -- formulario | boton_whatsapp
  etapa           lead_stage not null default 'nuevo',
  etapa_desde     timestamptz not null default now(),
  responsable_id  uuid,                         -- se enlaza a usuarios en Fase 2
  motivo_perdida  text,
  proximo_contacto date,
  consentimiento  boolean not null default false,
  utm_source text, utm_medium text, utm_campaign text, referrer text, pagina text,
  creado_en       timestamptz not null default now(),
  actualizado_en  timestamptz not null default now(),
  constraint perdido_con_motivo check (etapa <> 'perdido' or motivo_perdida is not null),
  constraint nutre_con_fecha   check (etapa <> 'nutre'   or proximo_contacto is not null)
);
create index leads_etapa_idx on leads (etapa, etapa_desde);
create index leads_creado_idx on leads (creado_en desc);
create index leads_telefono_idx on leads (telefono);

create table lead_stage_history (
  id          bigint generated always as identity primary key,
  lead_id     uuid not null references leads(id) on delete cascade,
  de_etapa    lead_stage,
  a_etapa     lead_stage not null,
  cambiado_por uuid,
  cambiado_en timestamptz not null default now()
);
create index lsh_lead_idx on lead_stage_history (lead_id, cambiado_en);

create function leads_track_stage() returns trigger
language plpgsql set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    insert into lead_stage_history (lead_id, de_etapa, a_etapa) values (new.id, null, new.etapa);
  elsif new.etapa is distinct from old.etapa then
    new.etapa_desde := now();
    insert into lead_stage_history (lead_id, de_etapa, a_etapa, cambiado_por)
    values (new.id, old.etapa, new.etapa, auth.uid());
  end if;
  if tg_op = 'UPDATE' then new.actualizado_en := now(); end if;
  return new;
end $$;
create trigger leads_stage_ins after insert on leads for each row execute function leads_track_stage();
create trigger leads_stage_upd before update on leads for each row execute function leads_track_stage();

alter table leads enable row level security;
alter table lead_stage_history enable row level security;
revoke all on leads, lead_stage_history from anon, authenticated;
-- Sin políticas para anon: la web no puede leer prospectos. El panel (Fase 2) añade las suyas.

-- Única puerta de entrada pública.
create function create_lead(p jsonb) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_id uuid;
  v_tel text := regexp_replace(coalesce(p->>'telefono',''), '\D', '', 'g');
  v_fuente lead_source := case when p->>'fuente' = 'whatsapp' then 'whatsapp' else 'pagina_web' end;
begin
  if length(trim(coalesce(p->>'nombre',''))) < 2 then raise exception 'nombre requerido'; end if;
  if length(v_tel) < 10 or length(v_tel) > 15 then raise exception 'telefono invalido'; end if;
  if coalesce((p->>'consentimiento')::boolean, false) is not true then raise exception 'consentimiento requerido'; end if;

  -- Mismo teléfono en los últimos 10 minutos: se completa el registro, no se duplica.
  select id into v_id from leads
   where telefono = v_tel and creado_en > now() - interval '10 minutes'
   order by creado_en desc limit 1;

  if v_id is not null then
    update leads set
      empresa      = coalesce(nullif(left(p->>'empresa',160),''), empresa),
      correo       = coalesce(nullif(left(p->>'correo',200),''), correo),
      servicio     = coalesce(nullif(left(p->>'servicio',120),''), servicio),
      tipo_empresa = coalesce(nullif(left(p->>'tipo_empresa',120),''), tipo_empresa),
      web_redes    = coalesce(nullif(left(p->>'web_redes',200),''), web_redes),
      presupuesto  = coalesce(nullif(left(p->>'presupuesto',80),''), presupuesto),
      mensaje      = coalesce(nullif(left(p->>'mensaje',2000),''), mensaje)
    where id = v_id;
    return v_id;
  end if;

  insert into leads (nombre, empresa, telefono, correo, servicio, tipo_empresa, web_redes, presupuesto,
                     mensaje, fuente, canal, consentimiento, utm_source, utm_medium, utm_campaign, referrer, pagina)
  values (left(trim(p->>'nombre'),160), nullif(left(p->>'empresa',160),''), v_tel, nullif(left(p->>'correo',200),''),
          nullif(left(p->>'servicio',120),''), nullif(left(p->>'tipo_empresa',120),''), nullif(left(p->>'web_redes',200),''),
          nullif(left(p->>'presupuesto',80),''), nullif(left(p->>'mensaje',2000),''), v_fuente,
          nullif(left(p->>'canal',40),''), true,
          left(p->>'utm_source',120), left(p->>'utm_medium',120), left(p->>'utm_campaign',160),
          left(p->>'referrer',400), left(p->>'pagina',200))
  returning id into v_id;
  return v_id;
end $$;

revoke all on function create_lead(jsonb) from public;
revoke all on function leads_track_stage() from public, anon, authenticated;
grant execute on function create_lead(jsonb) to anon, authenticated;
