import { database } from '@/lib/supabase';
import { date } from '@/lib/types';
import { AnnouncementForm,AnnouncementVisibility } from './announcements-form';
export async function Announcements({admin=false}:{admin?:boolean}){
 const db=database();let query=db.from('sunrise_announcements').select('id,title,body,published,created_at').order('created_at',{ascending:false}).limit(20);
 if(!admin)query=query.eq('published',true);const {data,error}=await query;
 return <section className="announcements"><div className="section-heading"><h2>{admin?'Comunicados do time':'Mural da Sunrise'}</h2><span>{admin?'Gerenciamento':'Novidades e avisos do time'}</span></div>{error?<p className="config-note">O mural ainda não está disponível.{admin?' Execute supabase/announcements.sql no projeto conectado.':''}</p>:<>{admin&&<section className="panel"><h3>Novo comunicado</h3><AnnouncementForm/></section>}{data.length===0?<div className="empty"><p>Nenhum comunicado {admin?'cadastrado':'publicado'} por enquanto.</p></div>:data.map(item=><article className="announcement" key={item.id}><div className="license-heading"><h3>{item.title}</h3><time dateTime={item.created_at}>{date(item.created_at)}</time></div><p>{item.body}</p>{admin&&<div><small>{item.published?'Publicado':'Rascunho'} · </small><AnnouncementVisibility id={item.id} published={item.published}/></div>}</article>)}</>}</section>;
}
