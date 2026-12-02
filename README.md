# Sunrise

Site público Sunrise, login exclusivo para administradores e ativação do aplicativo somente por key. **Cliente não cria conta, não informa e-mail e não usa senha.**

## Fluxo atual

- `/`: apresentação pública, download, Discord, animação do sol e transições fade ao rolar.
- `/entrar`: login administrativo. O servidor verifica também a permissão, além da interface.
- `/admin`: gerar keys, consultar totais reais, revogar acesso, liberar troca de PC e publicar comunicados.
- Aplicativo 1.4: ativação com key, consulta da licença e mural do time.
- Cadastro e login de clientes nas rotas antigas foram desativados. Os dados antigos foram preservados.

A validade começa na primeira ativação. A mesma key pode reativar o mesmo PC/usuário Windows, girando o token e invalidando o anterior. Outra máquina só é aceita depois de o administrador liberar a troca.

## Banco e administrador

Projeto Supabase: Sunrise Tweaks, referência `qsgnwwarliaxhdlafusj`, separado do GENZ. Schema de licenças, comunicados e ativação por key já aplicado.

A conta `gabriells9@admin.sunrise.invalid` está confirmada e recebeu a permissão de administrador. Saia e entre novamente para atualizar a sessão. A senha não está nos arquivos nem no GitHub.

`ADMIN_LOGIN=gabriells9` e `ADMIN_EMAIL=gabriells9@admin.sunrise.invalid` mapeiam o nome para essa conta. O endereço interno não recebe recuperação por e-mail; configure um e-mail real na conta e na variável caso queira recuperação.

## Vercel

Use os valores públicos de `.env.example`. `SUPABASE_SECRET_KEY` deve ser **Secret**, somente no servidor e sem prefixo NEXT_PUBLIC_. URL, Publishable Key, SITE_URL e alias são Config. Depois de alterar variáveis, faça redeploy.

No Supabase Auth, desative **Allow new users to sign up** no dashboard para impedir também cadastros diretamente no provedor; as rotas de cadastro do site e aplicativo já foram bloqueadas. Crie administradores adicionais via dashboard/API administrativa e atribua `app_metadata.role=admin` por um operador autorizado. Não há promoção automática pelo nome de usuário.

## Instalação em outro banco novo

Execute uma vez: `supabase/setup.sql`, `supabase/announcements.sql`, `supabase/desktop-login.sql` e `supabase/key-only.sql`, nessa ordem. Não reaplique scripts já instalados. No banco indicado acima, todos já foram aplicados.

RLS ativo e ausência de policies para anon/authenticated são intencionais: acesso direto às tabelas/funções privilegiadas é revogado; a API do servidor autoriza cada operação.

## Aplicativo

`desktop/` contém a versão 1.4. O download público está em `public/downloads/Sunrise.zip`. Preserve `dados` ao atualizar. Não envie backups pessoais ou credenciais do servidor ao cliente.

O vínculo usa hash de MachineGuid+SID e token protegido por DPAPI. A validação é online, na abertura e antes dos ajustes. PowerShell é editável e esse mecanismo não torna o cliente inviolável. Nenhum ajuste do otimizador foi executado no computador do solicitante.

## Design

Preto, branco e amarelo da marca. Entrada do sol, fades de leitura e feedback rápido no painel. Conteúdo visível sem JavaScript. Respeita `prefers-reduced-motion` e não mantém loops de efeitos.

## Domínio próprio

Você pode usar `sunrise.genzapps.site`, preservando o domínio principal. Adicione o subdomínio em Vercel > Settings > Domains e configure, no provedor DNS, o CNAME exato indicado pela Vercel. Não adivinhe o destino nem troque os nameservers sem necessidade.

Após confirmar DNS/HTTPS, atualize SITE_URL, redirecionamentos de autenticação e a URL do aplicativo antes de redistribuir. O domínio não foi conectado nesta entrega.

## Desenvolvimento e verificação

Node >=22 (recomendado 24), `npm ci`, configure `.env.local` e execute `npm run dev`. Produção: `npm run build`. Banco temporário: `node tests/licenses.mjs`.

Os testes usam PostgreSQL/PGlite em memória e cobrem key sem conta, bloqueio de outro PC, troca autorizada, rotação de token, expiração/revogação, limites e permissões. Não executam o otimizador. O fluxo completo em produção depende da configuração real da implantação.

Referência: https://vercel.com/docs/domains/working-with-domains/add-a-domain
