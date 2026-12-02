import type { Metadata } from 'next';
import './style.css';
export const metadata:Metadata={title:'Sunrise',description:'Sunrise. Ajustes do Windows, controle do seu acesso e comunidade.',robots:{index:false,follow:false},icons:{icon:'/logo-sunrise.png'}};
export default function Layout({children}:{children:React.ReactNode}) {return <html lang="pt-BR"><body><a className="skip" href="#main">Pular para o conteúdo</a>{children}</body></html>;}
