import { NextRequest } from 'next/server';
import { sessionClient, configured } from '@/lib/supabase';
import { failure, jsonBody, result, sameOrigin } from '@/lib/security';
export async function POST(req:NextRequest) {
 try {
  sameOrigin(req); if(!configured()) throw new Error('CONFIGURATION_REQUIRED');
  const body=await jsonBody(req), action=body.action;
  const supabase=await sessionClient();
  if(action==='logout') { await supabase.auth.signOut(); return result({ok:true}); }
  const identifier=typeof body.email==='string'?body.email.trim():'';
  const alias=process.env.ADMIN_LOGIN?.trim();
  const email=action==='login'&&alias&&identifier.toLowerCase()===alias.toLowerCase()?process.env.ADMIN_EMAIL||'':identifier;
  const password=typeof body.password==='string'?body.password:'';
  const site=process.env.SITE_URL || req.nextUrl.origin;
  if(action==='update') {
   const {data}=await supabase.auth.getUser(); if(!data.user) throw new Error('UNAUTHORIZED');
   if(password.length<12||password.length>128) return result({error:'Use uma senha de 12 a 128 caracteres.'},400);
   const {error}=await supabase.auth.updateUser({password});
   return error?result({error:'Não foi possível atualizar a senha.'},400):result({ok:true,message:'Senha atualizada. Você já pode voltar ao painel.'});
  }
  if(!email||email.length>254||!email.includes('@')) throw new Error('INVALID_REQUEST');
  if(action==='recover') {
   await supabase.auth.resetPasswordForEmail(email,{redirectTo:site+'/senha'});
   return result({message:'Se a conta existir, você receberá as instruções no e-mail.'});
  }
  if(action==='signup') {
   if(password.length<12||password.length>128) return result({error:'Use uma senha de 12 a 128 caracteres.'},400);
   const {error}=await supabase.auth.signUp({email,password,options:{emailRedirectTo:site+'/auth/confirm'}});
   return error?result({error:'Não foi possível cadastrar. Confira os dados ou tente novamente mais tarde.'},400):result({message:'Confira seu e-mail para confirmar o cadastro. Se já tiver conta, entre ou recupere sua senha.'});
  }
  if(action!=='login'||password.length>128||!password) throw new Error('INVALID_REQUEST');
  const {error}=await supabase.auth.signInWithPassword({email,password});
  return error?result({error:'E-mail ou senha inválidos, ou e-mail ainda não confirmado.'},401):result({ok:true});
 } catch(error) { return failure(error); }
}
