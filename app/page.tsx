import { redirect } from 'next/navigation';
import { Shell } from '@/components/shell';
import { AuthForm } from '@/components/forms';
import { configured,sessionClient } from '@/lib/supabase';
export const dynamic='force-dynamic';
export default async function Home({searchParams}:{searchParams:Promise<{error?:string}>}) {
 const params=await searchParams;
 if(configured()){const supabase=await sessionClient();const {data}=await supabase.auth.getUser();if(data.user)redirect('/painel');}
 return <Shell><section className="entry"><div className="entry-brand"><img className="hero-logo" src="/logo-sunrise.png" alt="Logo Sunrise" width={256} height={256}/><h1>Seu acesso à<br/><em>Sunrise.</em></h1><p>Resgate sua key, vincule seu PC e mantenha sua licença em um só lugar.</p><div className="entry-note"><strong>Uma key. Uma conta. Um PC.</strong><span>Precisa trocar de computador? Fale com a Sunrise no Discord.</span></div></div><div className="entry-form">{params.error==='link-expirado'&&<p role="alert" className="error">O link está inválido ou expirou. Solicite outro e-mail de confirmação ou recuperação.</p>}<AuthForm/>{!configured()&&<p className="config-note">As contas serão liberadas após a configuração do servidor.</p>}</div></section></Shell>;
}
