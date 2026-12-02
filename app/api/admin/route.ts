import { NextRequest } from 'next/server';
import { database } from '@/lib/supabase';
import { user,failure,sameOrigin,jsonBody,result,hash,keyText } from '@/lib/security';
export async function POST(req:NextRequest) {
 try {
  sameOrigin(req); const admin=await user(true); const body=await jsonBody(req); const db=database();
  const {data:rate,error:rateError}=await db.rpc('sunrise_rate',{p_bucket:'admin:'+admin.id,p_limit:60,p_seconds:60});
  if(rateError) throw rateError; if(!rate) return result({error:'Muitas ações. Aguarde um minuto.'},429);
  if(body.action==='create') {
   const count=Number(body.count), days=body.days===null?null:Number(body.days);
   if(!Number.isInteger(count)||count<1||count>25||days!==null&&(!Number.isInteger(days)||days<1||days>3650)) throw new Error('INVALID_REQUEST');
   const label=typeof body.label==='string'?body.label.trim().slice(0,100):'';
   const keys=Array.from({length:count},keyText);
   const {error}=await db.from('sunrise_licenses').insert(keys.map(key=>({key_hash:hash(key),key_hint:key.slice(-8),label,duration_days:days})));
   if(error) throw error;
   return result({keys});
  }
  if(typeof body.id!=='string'||!/^[-0-9a-f]{36}$/.test(body.id)) throw new Error('INVALID_REQUEST');
  if(body.action==='revoke') {
   const {error}=await db.from('sunrise_licenses').update({revoked_at:new Date().toISOString()}).eq('id',body.id);if(error)throw error;
   return result({ok:true});
  }
  if(body.action==='reset') {
   const {error}=await db.rpc('sunrise_reset_device',{p_license:body.id});if(error)throw error;
   return result({ok:true});
  }
  throw new Error('INVALID_REQUEST');
 } catch(error) { return failure(error); }
}
