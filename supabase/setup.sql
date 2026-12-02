-- Execute uma vez no SQL Editor de um projeto Supabase novo.
-- Somente a API Next.js com Secret Key pode consultar/escrever estas tabelas.
begin;
create table public.sunrise_licenses (
 id uuid primary key default gen_random_uuid(), key_hash text not null unique,
 key_hint text not null, label text not null default '',
 account_id uuid references auth.users(id) on delete set null,
 redeemed_at timestamptz, expires_at timestamptz,
 duration_days integer check(duration_days between 1 and 3650),
 revoked_at timestamptz, created_at timestamptz not null default now(),
 check (length(key_hash)=64)
);
create index sunrise_license_account on public.sunrise_licenses(account_id);
create table public.sunrise_device_codes (
 code_hash text primary key, license_id uuid not null unique references public.sunrise_licenses(id) on delete cascade,
 expires_at timestamptz not null, consumed_at timestamptz
);
create table public.sunrise_devices (
 license_id uuid primary key references public.sunrise_licenses(id) on delete cascade,
 fingerprint_hash text not null, token_hash text not null unique,
 activated_at timestamptz not null default now(), last_seen_at timestamptz not null default now()
);
create table public.sunrise_limits (
 bucket text primary key, hits integer not null, resets_at timestamptz not null
);
alter table public.sunrise_licenses enable row level security;
alter table public.sunrise_device_codes enable row level security;
alter table public.sunrise_devices enable row level security;
alter table public.sunrise_limits enable row level security;
revoke all on public.sunrise_licenses,public.sunrise_device_codes,public.sunrise_devices,public.sunrise_limits from anon,authenticated;
grant all on public.sunrise_licenses,public.sunrise_device_codes,public.sunrise_devices,public.sunrise_limits to service_role;

create function public.sunrise_rate(p_bucket text,p_limit integer,p_seconds integer)
returns boolean language plpgsql security invoker set search_path='' as $$
declare v_hits integer;
begin
 insert into public.sunrise_limits(bucket,hits,resets_at) values(p_bucket,1,now()+make_interval(secs=>p_seconds))
 on conflict(bucket) do update set
 hits=case when sunrise_limits.resets_at<=now() then 1 else sunrise_limits.hits+1 end,
 resets_at=case when sunrise_limits.resets_at<=now() then now()+make_interval(secs=>p_seconds) else sunrise_limits.resets_at end
 returning hits into v_hits;
 return v_hits<=p_limit;
end $$;

create function public.sunrise_redeem(p_user uuid,p_hash text)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare v public.sunrise_licenses%rowtype;
begin
 if not public.sunrise_rate('redeem:'||p_user::text,10,900) then return jsonb_build_object('error','RATE_LIMIT'); end if;
 select * into v from public.sunrise_licenses where key_hash=p_hash for update;
 if not found or v.revoked_at is not null then return jsonb_build_object('error','INVALID_KEY'); end if;
 if v.account_id=p_user and (v.expires_at is null or v.expires_at>now()) then return jsonb_build_object('id',v.id); end if;
 if v.redeemed_at is not null then return jsonb_build_object('error','INVALID_KEY'); end if;
 update public.sunrise_licenses set account_id=p_user,redeemed_at=now(),
 expires_at=case when duration_days is null then null else now()+make_interval(days=>duration_days) end where id=v.id;
 return jsonb_build_object('id',v.id);
end $$;

create function public.sunrise_pair_code(p_user uuid,p_license uuid,p_code text)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare v public.sunrise_licenses%rowtype;
begin
 if not public.sunrise_rate('pair:'||p_user::text,6,900) then return jsonb_build_object('error','RATE_LIMIT'); end if;
 select * into v from public.sunrise_licenses where id=p_license and account_id=p_user for update;
 if not found or v.revoked_at is not null or (v.expires_at is not null and v.expires_at<=now()) then return jsonb_build_object('error','NO_LICENSE'); end if;
 if exists(select 1 from public.sunrise_devices where license_id=v.id) then return jsonb_build_object('error','DEVICE_ALREADY_LINKED'); end if;
 insert into public.sunrise_device_codes(code_hash,license_id,expires_at) values(p_code,v.id,now()+interval '5 minutes')
 on conflict(license_id) do update set code_hash=excluded.code_hash,expires_at=excluded.expires_at,consumed_at=null;
 return jsonb_build_object('ok',true);
end $$;

create function public.sunrise_activate(p_code text,p_fingerprint text,p_token text,p_ip text)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare c public.sunrise_device_codes%rowtype; v public.sunrise_licenses%rowtype;
begin
 if not public.sunrise_rate('activation-global',2000,3600) then return jsonb_build_object('error','RATE_LIMIT'); end if;
 if not public.sunrise_rate('activation:'||p_ip,12,900) then return jsonb_build_object('error','RATE_LIMIT'); end if;
 select * into c from public.sunrise_device_codes where code_hash=p_code;
 if not found or c.consumed_at is not null or c.expires_at<=now() then return jsonb_build_object('error','INVALID_CODE'); end if;
 select * into v from public.sunrise_licenses where id=c.license_id for update;
 -- Mesma ordem de locks de pair_code/reset_device: licenca antes de codigo.
 select * into c from public.sunrise_device_codes where code_hash=p_code for update;
 if not found or c.consumed_at is not null or c.expires_at<=now() or c.license_id<>v.id then return jsonb_build_object('error','INVALID_CODE'); end if;
 if v.revoked_at is not null or (v.expires_at is not null and v.expires_at<=now()) then return jsonb_build_object('error','NO_LICENSE'); end if;
 if exists(select 1 from public.sunrise_devices where license_id=v.id) then return jsonb_build_object('error','DEVICE_ALREADY_LINKED'); end if;
 insert into public.sunrise_devices(license_id,fingerprint_hash,token_hash) values(v.id,p_fingerprint,p_token);
 update public.sunrise_device_codes set consumed_at=now() where code_hash=p_code;
 return jsonb_build_object('ok',true,'license_id',v.id,'expires_at',v.expires_at);
end $$;

create function public.sunrise_validate(p_token text,p_fingerprint text)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare d public.sunrise_devices%rowtype; v public.sunrise_licenses%rowtype;
begin
 select * into d from public.sunrise_devices where token_hash=p_token and fingerprint_hash=p_fingerprint;
 if not found then return jsonb_build_object('valid',false); end if;
 if not public.sunrise_rate('validate:'||d.license_id::text,120,60) then return jsonb_build_object('error','RATE_LIMIT'); end if;
 select * into v from public.sunrise_licenses where id=d.license_id;
 if v.revoked_at is not null or v.account_id is null or (v.expires_at is not null and v.expires_at<=now()) then return jsonb_build_object('valid',false); end if;
 update public.sunrise_devices set last_seen_at=now() where license_id=d.license_id;
 return jsonb_build_object('valid',true,'license_id',v.id,'expires_at',v.expires_at);
end $$;

create function public.sunrise_reset_device(p_license uuid)
returns void language plpgsql security invoker set search_path='' as $$
begin
 perform id from public.sunrise_licenses where id=p_license for update;
 delete from public.sunrise_devices where license_id=p_license;
 delete from public.sunrise_device_codes where license_id=p_license;
end $$;
revoke all on function public.sunrise_rate(text,integer,integer),public.sunrise_redeem(uuid,text),public.sunrise_pair_code(uuid,uuid,text),public.sunrise_activate(text,text,text,text),public.sunrise_validate(text,text),public.sunrise_reset_device(uuid) from public,anon,authenticated;
grant execute on function public.sunrise_rate(text,integer,integer),public.sunrise_redeem(uuid,text),public.sunrise_pair_code(uuid,uuid,text),public.sunrise_activate(text,text,text,text),public.sunrise_validate(text,text),public.sunrise_reset_device(uuid) to service_role;
commit;
