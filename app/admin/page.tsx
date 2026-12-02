import { Announcements } from '@/components/announcements';
import { redirect } from 'next/navigation';
import { Shell,Setup } from '@/components/shell';
import { CreateKeys,LicenseActions,Logout } from '@/components/forms';
import { configured,sessionClient,database } from '@/lib/supabase';
import { License,licenseStatus,date } from '@/lib/types';
export const dynamic='force-dynamic';
export default async function Admin({searchParams}:{searchParams:Promise<{page?:string}>}){
 if(!configured())return <Setup/>;
 const supabase=await sessionClient();const {data:{user}}=await supabase.auth.getUser();if(!user)redirect('/');
 if(user.app_metadata?.role!=='admin')return <Shell><section className="setup"><h1>Acesso reservado.</h1><p>Sua conta não tem permissão para administrar licenças.</p><a className="button" href="/painel">Voltar à minha licença</a></section></Shell>;
 const params=await searchParams;const page=Math.max(1,Math.min(10000,Number(params.page)||1));const start=(Math.floor(page)-1)*30;
 const {data,error,count}=await database().from('sunrise_licenses').select('id,key_hint,label,account_id,redeemed_at,expires_at,revoked_at,duration_days,created_at',{count:'exact'}).order('created_at',{ascending:false}).range(start,start+29);
 if(error)throw Error('Não foi possível consultar licenças. Confira o setup SQL.');
 return <Shell admin><div className="page-heading"><div><h1>Controle de acesso</h1><p>Crie keys, acompanhe os resgates e gerencie os computadores vinculados.</p></div><Logout/></div><div className="admin-grid"><CreateKeys/><section className="registry"><div className="section-heading"><h2>Licenças</h2><span>{count||0} no total</span></div>{!data?.length?<div className="empty"><strong>Sua primeira key começa aqui.</strong><p>Escolha quantidade e validade para gerar um lote.</p></div>:<div className="table-wrap"><table><thead><tr><th>Key / identificação</th><th>Estado</th><th>Validade</th><th>Ações</th></tr></thead><tbody>{data.map(raw=>{const l=raw as License;return <tr key={l.id}><td><code>…{l.key_hint}</code><small>{l.label||'Sem identificação'}</small><small>{l.account_id?'Conta: '+l.account_id.slice(0,8)+'…':'Ainda não resgatada'}</small></td><td>{licenseStatus(l)}</td><td>{l.redeemed_at?date(l.expires_at):l.duration_days?l.duration_days+' dias após resgate':'Sem expiração'}</td><td><LicenseActions id={l.id} revoked={Boolean(l.revoked_at)}/></td></tr>;})}</tbody></table></div>}<nav className="pagination" aria-label="Paginação de licenças">{page>1&&<a href={'/admin?page='+(page-1)}>Anterior</a>}<span>Página {Math.floor(page)}</span>{count&&start+30<count?<a href={'/admin?page='+(page+1)}>Próxima</a>:null}</nav></section></div><Announcements admin/></Shell>;
}
