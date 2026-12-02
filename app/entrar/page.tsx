import { redirect } from 'next/navigation';
import { Shell } from '@/components/shell';
import { AdminLogin } from '@/components/admin-login';
import { configured,sessionClient } from '@/lib/supabase';
export const dynamic='force-dynamic';
export default async function Login(){if(configured()){const db=await sessionClient();const {data}=await db.auth.getUser();if(data.user?.app_metadata?.role==='admin')redirect('/admin');}return <Shell><section className="admin-entry"><div className="admin-entry-intro"><img src="/logo-sunrise.png" alt="" width={140} height={140}/><h1>O controle<br/>começa aqui.</h1><p>Gerencie acessos, licenças e os próximos passos da Sunrise.</p><a href="/">Voltar à Sunrise</a></div><div className="entry-form admin-entry-form"><h2>Acesso administrativo</h2><p>Área exclusiva da equipe Sunrise.</p><AdminLogin/><p className="config-note">É cliente? Você só precisa da sua key no aplicativo. Sem cadastro.</p></div></section></Shell>;}
