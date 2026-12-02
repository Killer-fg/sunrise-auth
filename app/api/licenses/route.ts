import { NextRequest } from 'next/server';
import { database } from '@/lib/supabase';
import { user,failure,sameOrigin,jsonBody,result,hash,normalizeKey,secret } from '@/lib/security';
export async function POST(req:NextRequest) {
 try {
  sameOrigin(req); const account=await user(); const body=await jsonBody(req); const db=database();
  if(body.action==='redeem') {
   if(typeof body.key!=='string'||!/^SUNRISE-(?:[A-F0-9]{8}-){4}[A-F0-9]{8}$/.test(normalizeKey(body.key))) return result({error:'Confira o formato da sua key Sunrise.'},400);
   const {data,error}=await db.rpc('sunrise_redeem',{p_user:account.id,p_hash:hash(normalizeKey(body.key))});
   if(error) throw error;
   if(data.error) return result({error:data.error==='RATE_LIMIT'?'Muitas tentativas. Aguarde 15 minutos.':'Key inválida, indisponível ou já resgatada.'},data.error==='RATE_LIMIT'?429:400);
   return result({ok:true});
  }
  if(body.action==='pair'&&typeof body.licenseId==='string') {
   const code=secret();
   const {data,error}=await db.rpc('sunrise_pair_code',{p_user:account.id,p_license:body.licenseId,p_code:hash(code)});
   if(error) throw error;
   if(data.error) return result({error:data.error==='DEVICE_ALREADY_LINKED'?'Já há um PC vinculado. Peça ao suporte para liberar a troca.':data.error==='RATE_LIMIT'?'Aguarde 15 minutos antes de gerar outro código.':'Licença indisponível.'},data.error==='RATE_LIMIT'?429:400);
   return result({code,expiresIn:300});
  }
  throw new Error('INVALID_REQUEST');
 } catch(error) { return failure(error); }
}
