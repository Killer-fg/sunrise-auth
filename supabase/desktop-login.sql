begin;
create function public.sunrise_desktop_login(p_user uuid,p_fingerprint text,p_token text)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare v public.sunrise_licenses%rowtype; d public.sunrise_devices%rowtype;
begin
 if not public.sunrise_rate('desktop-account:'||p_user::text,12,900) then return jsonb_build_object('error','RATE_LIMIT'); end if;
 select l.* into v from public.sunrise_licenses l where l.account_id=p_user
 and l.revoked_at is null and (l.expires_at is null or l.expires_at>now())
 and not exists(select 1 from public.sunrise_devices x where x.license_id=l.id and x.fingerprint_hash<>p_fingerprint)
 order by l.created_at limit 1 for update of l;
 if not found then return jsonb_build_object('error','NO_AVAILABLE_LICENSE'); end if;
 select * into d from public.sunrise_devices where license_id=v.id;
 if found and d.fingerprint_hash<>p_fingerprint then return jsonb_build_object('error','NO_AVAILABLE_LICENSE'); end if;
 insert into public.sunrise_devices(license_id,fingerprint_hash,token_hash) values(v.id,p_fingerprint,p_token)
 on conflict(license_id) do update set token_hash=excluded.token_hash,last_seen_at=now();
 delete from public.sunrise_device_codes where license_id=v.id;
 return jsonb_build_object('ok',true,'license_id',v.id,'expires_at',v.expires_at);
end $$;
revoke all on function public.sunrise_desktop_login(uuid,text,text) from public,anon,authenticated;
grant execute on function public.sunrise_desktop_login(uuid,text,text) to service_role;
commit;
