import 'server-only';
import { createHash, randomBytes } from 'node:crypto';
import { NextRequest, NextResponse } from 'next/server';
import { sessionClient,configured } from './supabase';
export const hash = (value:string) => createHash('sha256').update(value).digest('hex');
export const secret = () => randomBytes(24).toString('hex');
export const keyText = () => 'SUNRISE-' + randomBytes(20).toString('hex').toUpperCase().match(/.{8}/g)!.join('-');
export const normalizeKey = (key:string) => key.trim().toUpperCase();
export function result(data:unknown, status=200) { return NextResponse.json(data,{status,headers:{'Cache-Control':'no-store'}}); }
export async function user(admin=false) {
  if(!configured()) throw new Error('CONFIGURATION_REQUIRED');
  const supabase = await sessionClient();
  const { data, error } = await supabase.auth.getUser();
  if (error || !data.user || !data.user.email_confirmed_at) throw new Error('UNAUTHORIZED');
  if (admin && data.user.app_metadata?.role !== 'admin') throw new Error('FORBIDDEN');
  return data.user;
}
export function sameOrigin(req:NextRequest) {
  const expected = process.env.SITE_URL ? new URL(process.env.SITE_URL).origin : req.nextUrl.origin;
  if (req.headers.get('origin') !== expected) throw new Error('FORBIDDEN');
}
export async function jsonBody(req:NextRequest) {
  if (!req.headers.get('content-type')?.startsWith('application/json')) throw new Error('INVALID_REQUEST');
  const reader = req.body?.getReader();
  if (!reader) throw new Error('INVALID_REQUEST');
  const chunks:Uint8Array[]=[]; let length=0;
  for (;;) { const {done,value}=await reader.read(); if(done)break; length+=value.byteLength; if(length>8192){await reader.cancel();throw new Error('INVALID_REQUEST');} chunks.push(value); }
  const body = JSON.parse(Buffer.concat(chunks).toString('utf8'));
  if (!body || typeof body !== 'object' || Array.isArray(body)) throw new Error('INVALID_REQUEST');
  return body as Record<string,unknown>;
}
export function failure(error:unknown) {
  const message = error instanceof Error ? error.message : '';
  if(message==='UNAUTHORIZED') return result({error:'Entre na sua conta e confirme o e-mail.'},401);
  if(message==='FORBIDDEN') return result({error:'Acesso não autorizado.'},403);
  if(message==='CONFIGURATION_REQUIRED') return result({error:'O servidor ainda precisa ser configurado.'},503);
  if(message==='INVALID_REQUEST' || error instanceof SyntaxError) return result({error:'Confira os dados enviados.'},400);
  return result({error:'Não foi possível concluir. Tente novamente; se persistir, contate o suporte.'},500);
}
