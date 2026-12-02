import type { Metadata } from 'next';
import './style.css';
export const metadata:Metadata={title:'Sunrise Auth | SUNRISE TWEAKS',description:'Ative sua licença Sunrise Tweaks e gerencie seu acesso.',robots:{index:false,follow:false},icons:{icon:'/logo-sunrise.png'}};
export default function Layout({children}:{children:React.ReactNode}) {return <html lang="pt-BR"><body><a className="skip" href="#main">Pular para o conteúdo</a>{children}</body></html>;}
