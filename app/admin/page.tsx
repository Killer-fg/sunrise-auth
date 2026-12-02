import { Announcements } from '@/components/announcements';
import { redirect } from 'next/navigation';
import { Shell,Setup } from '@/components/shell';
import { CreateKeys,LicenseActions,Logout } from '@/components/forms';
import { configured,sessionClient,database } from '@/lib/supabase';
import { License,licenseStatus,date } from '@/lib/types';
export const dynamic='force-dynamic';
export default async function Admin({searchParams}:{searchParams:Promise<{page?:string}>}){
 if(!configured())return <Setup/>;
 const auth=await sessionClient();const {data:{user}}=await auth.auth.getUser();if(!user||user.app_metadata?.role!=='admin')redirect('/entrar');
 const params=await searchParams;const page=Math.max(1,Math.min(10000,Math.floor(Number(params.page)||1))),start=(page-1)*30,db=database();
 const [licenses,total,used,revoked,devices]=await Promise.all([
 db.from('sunrise_licenses').select('id,key_hint,label,account_id,redeemed_at,expires_at,revoked_at,duration_days,created_at',{count:'exact'}).order('created_at',{ascending:false}).range(start,start+29),
 db.from('sunrise_licenses').select('id',{count:'exact',head:true}),
 db.from('sunrise_licenses').select('id',{count:'exact',head:true}).not('redeemed_at','is',null),
 db.from('sunrise_licenses').select('id',{count:'exact',head:true}).not('revoked_at','is',null),
 db.from('sunrise_devices').select('license_id',{count:'exact',head:true})]);
 if([licenses,total,used,revoked,devices].some(r=>r.error))throw Error('Não foi possível consultar as licenças.');
 const count=licenses.count||0;
 return <Shell admin><div className="admin-layout"><aside className="admin-sidebar"><span>Seu espaço de controle</span><nav aria-label="Painel administrativo"><a href="#visao" className="active">Visão geral</a><a href="#gerar">Gerar keys</a><a href="#licencas">Licenças</a><a href="#comunicados">Comunicados</a></nav><div><strong>Sunrise</strong><small>Administração</small><Logout/></div></aside><div className="admin-content"><div className="page-heading" id="visao"><div><h1>Bom ter você por aqui.</h1><p>Acessos, keys e comunicados. Tudo no seu controle.</p></div><span className="admin-badge">Administrador</span></div><div className="admin-stats">{[['Keys criadas',total.count],['Keys ativadas',used.count],['PCs vinculados',devices.count],['Keys revogadas',revoked.count]].map(([label,value])=><div key={String(label)}><span>{label}</span><strong>{value??0}</strong></div>)}</div><section className="admin-generate" id="gerar"><CreateKeys/><div className="admin-explainer"><h2>Gerou. Entregou.<br/>Ativou.</h2><p>Seu cliente recebe a key e ativa o aplicativo no PC. Sem cadastro, e-mail ou senha.</p><p>A validade começa na primeira ativação. Para trocar de computador, libere o vínculo na lista abaixo.</p><a href="#licencas" className="text-button">Ver minhas licenças</a></div></section><section className="registry" id="licencas"><div className="section-heading"><div><h2>Suas licenças</h2><p>Consulte as ativações e gerencie o acesso.</p></div><span>{count} no total</span></div>{!licenses.data?.length?<div className="empty"><strong>Nenhuma key por aqui ainda.</strong><p>Gere seu primeiro lote no formulário acima.</p></div>:<div className="table-wrap"><table><thead><tr><th>Key / identificação</th><th>Estado</th><th>Validade</th><th>Gerenciamento</th></tr></thead><tbody>{licenses.data.map(raw=>{const l=raw as License;return <tr key={l.id}><td><code>…{l.key_hint}</code><small>{l.label||'Sem identificação'}</small></td><td><span className={licenseStatus(l)==='Ativa'?'status active':'status'}>{licenseStatus(l)}</span></td><td>{l.redeemed_at?date(l.expires_at):l.duration_days?l.duration_days+' dias após ativação':'Sem expiração'}</td><td><LicenseActions id={l.id} revoked={Boolean(l.revoked_at)}/></td></tr>;})}</tbody></table></div>}<nav className="pagination" aria-label="Paginação de licenças">{page>1&&<a href={'/admin?page='+(page-1)+'#licencas'}>Anterior</a>}<span>Página {page}</span>{start+30<count&&<a href={'/admin?page='+(page+1)+'#licencas'}>Próxima</a>}</nav></section><div id="comunicados"><Announcements admin/></div></div></div></Shell>;
}
