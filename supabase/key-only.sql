begin;
alter table public.sunrise_licenses add column allow_rebind boolean not null default false;
create function public.sunrise_key_activate(p_hash text,p_fingerprint text,p_token text,p_ip text)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare v public.sunrise_licenses%rowtype; d public.sunrise_devices%rowtype;
begin
 if not public.sunrise_rate('key-global',2000,3600) or not public.sunrise_rate('key-ip:'||p_ip,12,900) then return jsonb_build_object('error','RATE_LIMIT'); end if;
 select * into v from public.sunrise_licenses where key_hash=p_hash for update;
 if not found or v.revoked_at is not null then return jsonb_build_object('error','INVALID_KEY'); end if;
 if v.expires_at is not null and v.expires_at<=now() then return jsonb_build_object('error','EXPIRED'); end if;
 select * into d from public.sunrise_devices where license_id=v.id;
 if found and d.fingerprint_hash<>p_fingerprint then return jsonb_build_object('error','KEY_ALREADY_USED'); end if;
 if not found and v.redeemed_at is not null and not v.allow_rebind then return jsonb_build_object('error','KEY_ALREADY_USED'); end if;
 if v.redeemed_at is null then
  update public.sunrise_licenses set redeemed_at=now(),expires_at=case when duration_days is null then null else now()+make_interval(days=>duration_days) end where id=v.id returning * into v;
 end if;
 insert into public.sunrise_devices(license_id,fingerprint_hash,token_hash) values(v.id,p_fingerprint,p_token)
 on conflict(license_id) do update set token_hash=excluded.token_hash,last_seen_at=now();
 update public.sunrise_licenses set allow_rebind=false where id=v.id;
 return jsonb_build_object('ok',true,'license_id',v.id,'expires_at',v.expires_at);
end $$;
create or replace function public.sunrise_validate(p_token text,p_fingerprint text)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare d public.sunrise_devices%rowtype; v public.sunrise_licenses%rowtype;
begin
 select * into d from public.sunrise_devices where token_hash=p_token and fingerprint_hash=p_fingerprint;
 if not found then return jsonb_build_object('valid',false); end if;
 if not public.sunrise_rate('validate:'||d.license_id::text,120,60) then return jsonb_build_object('error','RATE_LIMIT'); end if;
 select * into v from public.sunrise_licenses where id=d.license_id;
 if v.revoked_at is not null or v.redeemed_at is null or (v.expires_at is not null and v.expires_at<=now()) then return jsonb_build_object('valid',false); end if;
 update public.sunrise_devices set last_seen_at=now() where license_id=d.license_id;
 return jsonb_build_object('valid',true,'license_id',v.id,'expires_at',v.expires_at);
end $$;
create or replace function public.sunrise_reset_device(p_license uuid)
returns void language plpgsql security invoker set search_path='' as $$
begin
 perform id from public.sunrise_licenses where id=p_license for update;
 delete from public.sunrise_devices where license_id=p_license;
 delete from public.sunrise_device_codes where license_id=p_license;
 update public.sunrise_licenses set allow_rebind=true where id=p_license;
end $$;
revoke all on function public.sunrise_key_activate(text,text,text,text) from public,anon,authenticated;
grant execute on function public.sunrise_key_activate(text,text,text,text) to service_role;
commit;
