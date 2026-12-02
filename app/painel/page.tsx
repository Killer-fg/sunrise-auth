import { Announcements } from '@/components/announcements';
import { redirect } from 'next/navigation';
import Link from 'next/link';
import { Shell,Setup } from '@/components/shell';
import { Logout,Pair,Redeem } from '@/components/forms';
import { configured,sessionClient,database } from '@/lib/supabase';
import { License,licenseStatus,date } from '@/lib/types';
export const dynamic='force-dynamic';
export default async function Dashboard(){
 if(!configured())return <Setup/>;
 const supabase=await sessionClient();const {data:{user}}=await supabase.auth.getUser();if(!user||!user.email_confirmed_at)redirect('/');
 const db=database();const [licenses,devices]=await Promise.all([
  db.from('sunrise_licenses').select('id,key_hint,label,account_id,redeemed_at,expires_at,revoked_at,duration_days,created_at').eq('account_id',user.id).order('created_at',{ascending:false}),
  db.from('sunrise_devices').select('license_id,activated_at,last_seen_at,sunrise_licenses!inner(account_id)').eq('sunrise_licenses.account_id',user.id),
 ]);
 if(licenses.error||devices.error)throw Error('Não foi possível consultar as licenças. Confira a configuração do banco.');
 const admin=user.app_metadata?.role==='admin';
 return <Shell admin={admin}><div className="page-heading"><div><h1>Minha licença</h1><p>{user.email}</p></div><Logout/></div><div className="dashboard"><section className="panel redeem"><h2>Tem uma key?</h2><p>Resgate uma vez. Depois, sua licença fica vinculada à sua conta.</p><Redeem/></section><section className="licenses"><h2>Seus acessos</h2>{!licenses.data?.length?<div className="empty"><strong>Você ainda não resgatou uma licença.</strong><p>Já recebeu sua key? Use o campo ao lado. Para obter acesso, fale com a Sunrise.</p><a className="text-button" href="https://discord.gg/e62xhmZXgk">Falar com a Sunrise</a></div>:licenses.data.map((raw)=>{const l=raw as License;const device=devices.data?.find(d=>d.license_id===l.id);const active=licenseStatus(l)==='Ativa';return <article className="license" key={l.id}><div className="license-heading"><strong>SUNRISE TWEAKS</strong><span className={active?'status active':'status'}>{licenseStatus(l)}</span></div><p>Key terminada em <code>{l.key_hint}</code></p><dl><div><dt>Validade</dt><dd>{date(l.expires_at)}</dd></div><div><dt>Computador</dt><dd>{device?'PC vinculado':'Aguardando ativação'}</dd></div></dl>{active&&(device?<p className="subtle">Seu PC já está vinculado. Para trocar, procure o suporte no Discord.</p>:<Pair id={l.id}/>)}</article>;})}</section></div>{admin&&<p className="admin-link">Você tem acesso administrativo. <Link href="/admin">Gerenciar keys e licenças</Link></p>}<Announcements/></Shell>;
}
