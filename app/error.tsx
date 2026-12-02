'use client';
export default function ErrorPage({reset}:{reset:()=>void}){return <main className="setup"><h1>Não conseguimos carregar esta página.</h1><p>Tente novamente. Se o problema continuar, confira as variáveis do servidor e a configuração do banco.</p><button className="button" onClick={reset}>Tentar novamente</button><a className="text-button" href="/">Voltar ao início</a></main>;}
