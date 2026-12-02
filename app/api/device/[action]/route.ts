import { NextRequest } from 'next/server';
import { database } from '@/lib/supabase';
import { failure,jsonBody,result,hash,secret,normalizeKey } from '@/lib/security';
export async function POST(req:NextRequest,{params}:{params:Promise<{action:string}>}) {
 try {
  const {action}=await params; const body=await jsonBody(req); const db=database();
  if(typeof body.fingerprint!=='string'||!/^[a-f0-9]{64}$/.test(body.fingerprint)) throw new Error('INVALID_REQUEST');
  if(action==='key'){
   if(typeof body.key!=='string'||!/^SUNRISE-(?:[A-F0-9]{8}-){4}[A-F0-9]{8}$/.test(normalizeKey(body.key)))return result({error:'Confira o formato da key Sunrise.'},400);
   const token=secret();const ip=req.headers.get('x-vercel-forwarded-for')?.split(',')[0]?.trim()||'unknown';
   const {data,error}=await db.rpc('sunrise_key_activate',{p_hash:hash(normalizeKey(body.key)),p_fingerprint:body.fingerprint,p_token:hash(token),p_ip:hash(ip)});
   if(error)throw error;if(data.error)return result({error:data.error==='RATE_LIMIT'?'Muitas tentativas. Aguarde 15 minutos.':data.error==='KEY_ALREADY_USED'?'Esta key já está vinculada a outro uso. Peça ao suporte para liberar a troca de PC.':data.error==='EXPIRED'?'A licença expirou.':'Key inválida ou revogada.'},data.error==='RATE_LIMIT'?429:403);
   return result({token,licenseId:data.license_id,expiresAt:data.expires_at});
  }
  if(action==='activate') {
   if(typeof body.code!=='string'||!/^[a-f0-9]{48}$/.test(body.code.trim())) throw new Error('INVALID_REQUEST');
   // Na Vercel o cabecalho e inserido pela infraestrutura; nao use IP enviado no JSON.
   const ip=req.headers.get('x-vercel-forwarded-for')?.split(',')[0]?.trim()||'unknown';
   const token=secret(); const {data,error}=await db.rpc('sunrise_activate',{p_code:hash(body.code.trim()),p_fingerprint:body.fingerprint,p_token:hash(token),p_ip:hash(ip)});
   if(error)throw error;
   if(data.error)return result({error:data.error==='RATE_LIMIT'?'Muitas tentativas. Tente mais tarde.':'Código inválido, expirado ou PC já vinculado. Gere outro código ou procure o suporte.'},data.error==='RATE_LIMIT'?429:403);
   return result({token,licenseId:data.license_id,expiresAt:data.expires_at});
  }
  if(action==='validate'||action==='announcements'||action==='disconnect') {
   if(typeof body.token!=='string'||!/^[a-f0-9]{48}$/.test(body.token))throw new Error('INVALID_REQUEST');
   const {data,error}=await db.rpc('sunrise_validate',{p_token:hash(body.token),p_fingerprint:body.fingerprint});
   if(error)throw error;
   if(action==='disconnect'&&data.valid){
    const {error:disconnectError}=await db.from('sunrise_devices').update({token_hash:hash(secret())}).eq('token_hash',hash(body.token)).eq('fingerprint_hash',body.fingerprint);
    if(disconnectError)throw disconnectError;return result({ok:true});
   }
   if(action==='announcements'&&data.valid){
    const {data:announcements,error:feedError}=await db.from('sunrise_announcements').select('title,body,created_at').eq('published',true).order('created_at',{ascending:false}).limit(10);
    if(feedError)throw feedError;return result({announcements});
   }
   return result(data,data.error?429:data.valid?200:403);
  }
  throw new Error('INVALID_REQUEST');
 } catch(error) { return failure(error); }
}
