import { NextRequest,NextResponse } from 'next/server';
import { sessionClient,configured } from '@/lib/supabase';
export async function GET(req:NextRequest) {
 const token_hash=req.nextUrl.searchParams.get('token_hash'), type=req.nextUrl.searchParams.get('type');
 const target=new URL('/',process.env.SITE_URL||req.nextUrl.origin);
 if(configured()&&token_hash&&(type==='email'||type==='recovery')) {
  const supabase=await sessionClient(); const {error}=await supabase.auth.verifyOtp({token_hash,type});
  if(!error) { target.pathname=type==='recovery'?'/senha':'/painel'; return NextResponse.redirect(target); }
 }
 target.searchParams.set('error','link-expirado'); return NextResponse.redirect(target);
}
