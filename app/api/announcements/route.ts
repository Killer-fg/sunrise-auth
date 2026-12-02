import { NextRequest } from 'next/server';
import { database } from '@/lib/supabase';
import { user,failure,sameOrigin,jsonBody,result } from '@/lib/security';
export async function POST(req:NextRequest) {
 try {
  sameOrigin(req); const admin=await user(true); const body=await jsonBody(req); const db=database();
  const {data:rate,error:rateError}=await db.rpc('sunrise_rate',{p_bucket:'announcements:'+admin.id,p_limit:30,p_seconds:60});
  if(rateError)throw rateError;if(!rate)return result({error:'Aguarde um minuto antes de continuar.'},429);
  if(body.action==='create') {
   const title=typeof body.title==='string'?body.title.trim():''; const text=typeof body.body==='string'?body.body.trim():'';
   if(title.length<3||title.length>120||text.length<10||text.length>4000||typeof body.published!=='boolean')throw Error('INVALID_REQUEST');
   const {error}=await db.from('sunrise_announcements').insert({title,body:text,published:body.published,author_id:admin.id});
   if(error)throw error;return result({ok:true});
  }
  if(body.action==='visibility'&&typeof body.id==='string'&&typeof body.published==='boolean') {
   const {error}=await db.from('sunrise_announcements').update({published:body.published}).eq('id',body.id);if(error)throw error;return result({ok:true});
  }
  throw Error('INVALID_REQUEST');
 }catch(error){return failure(error);}
}
