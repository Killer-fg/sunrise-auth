import { NextRequest } from 'next/server';
import { createClient } from '@supabase/supabase-js';
import { database } from '@/lib/supabase';
import { failure,jsonBody,result,hash,secret } from '@/lib/security';
export async function POST(req:NextRequest,{params}:{params:Promise<{action:string}>}){
 try{
  const {action}=await params;if(action!=='login'&&action!=='register')throw Error('INVALID_REQUEST');
  const body=await jsonBody(req),db=database();
  const ip=req.headers.get('x-vercel-forwarded-for')?.split(',')[0]?.trim()||'unknown';
  const {data:rate,error:rateError}=await db.rpc('sunrise_rate',{p_bucket:'desktop-ip:'+hash(ip),p_limit:12,p_seconds:900});
  if(rateError)throw rateError;if(!rate)return result({error:'Muitas tentativas. Aguarde 15 minutos.'},429);
  const identifier=typeof body.login==='string'?body.login.trim():'';const password=typeof body.password==='string'?body.password:'';
  const alias=process.env.ADMIN_LOGIN;const email=action==='login'&&alias&&identifier.toLowerCase()===alias.toLowerCase()?process.env.ADMIN_EMAIL||'':identifier;
  if(!email.includes('@')||email.length>254||!password||password.length>128)throw Error('INVALID_REQUEST');
  const auth=createClient(process.env.NEXT_PUBLIC_SUPABASE_URL!,process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY!,{auth:{persistSession:false,autoRefreshToken:false}});
  if(action==='register'){
   if(password.length<12)return result({error:'Use no mínimo 12 caracteres na senha.'},400);
   const {error}=await auth.auth.signUp({email,password,options:{emailRedirectTo:(process.env.SITE_URL||req.nextUrl.origin)+'/auth/confirm'}});
   return error?result({error:'Cadastro indisponível. Confira os dados ou tente pelo site.'},400):result({message:'Confira seu e-mail para confirmar a conta. Depois resgate uma key no site e entre no painel.'});
  }
  if(typeof body.fingerprint!=='string'||!/^[a-f0-9]{64}$/.test(body.fingerprint))throw Error('INVALID_REQUEST');
  const {data,error}=await auth.auth.signInWithPassword({email,password});
  if(error||!data.user?.email_confirmed_at)return result({error:'Login ou senha inválidos, ou e-mail ainda não confirmado.'},401);
  const token=secret();const {data:activation,error:activationError}=await db.rpc('sunrise_desktop_login',{p_user:data.user.id,p_fingerprint:body.fingerprint,p_token:hash(token)});
  await auth.auth.signOut();
  if(activationError)throw activationError;
  if(activation.error)return result({error:activation.error==='RATE_LIMIT'?'Muitas tentativas. Aguarde 15 minutos.':'Nenhuma licença ativa disponível para este PC. Resgate uma key no site ou peça ao suporte para liberar a troca.'},activation.error==='RATE_LIMIT'?429:403);
  return result({token,licenseId:activation.license_id,expiresAt:activation.expires_at});
 }catch(error){return failure(error);}
}
