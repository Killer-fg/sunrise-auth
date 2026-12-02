# Sunrise Auth

## Atualização: painel integrado e comunicados

- `/painel` permite cadastrar/entrar, resgatar keys e ler o mural do time.
- `/admin` permite gerar/revogar keys e salvar comunicados como rascunho ou publicados.
- `desktop/` contém o Sunrise Tweaks **1.3 com acesso integrado**, pronto para distribuir após configurar o servidor. Ele mostra Entrar/Criar conta antes dos ajustes, usa `[C] Minha conta` e `[M] Mural`, e valida a licença também antes de liberar alterações. A senha não é salva no computador.
- Nenhum otimizador ou login PowerShell foi executado no seu PC.

Para atualizar o banco existente, execute `supabase/announcements.sql` e `supabase/desktop-login.sql` **uma vez**, depois de `setup.sql`. Não reaplique `setup.sql` em um banco já inicializado. A compilação funciona sem credenciais, mas contas/keys/anúncios reais exigem o banco e as variáveis da Vercel configurados.

### Login administrativo por usuário

O alias solicitado é `gabriells9`. Configure no servidor:

```text
ADMIN_LOGIN=gabriells9
ADMIN_EMAIL=gabriells9@admin.sunrise.invalid
```

Esse e-mail interno serve para a autenticação pelo alias. Não recebe recuperação por e-mail. Se preferir recuperação, substitua por um e-mail real sob seu controle antes de criar a conta. A conta não é criada apenas por configurar o alias, e ninguém se torna admin ao se cadastrar com esse nome.

Com as variáveis reais do banco em `.env.local`, o script `scripts/create-admin.mjs` cria uma **conta nova** e já atribui `app_metadata.role=admin`. Recebe a senha pelo stdin; não há senha padrão ou senha armazenada no código. No PowerShell, execute dentro do projeto:

```powershell
$adminSecret = Read-Host 'Senha do administrador' -AsSecureString
$adminPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($adminSecret)
try {
    @{password=[Runtime.InteropServices.Marshal]::PtrToStringBSTR($adminPointer)} |
      ConvertTo-Json -Compress |
      node --env-file=.env.local scripts/create-admin.mjs
} finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($adminPointer)
    $adminSecret.Dispose()
}
```

O script não promove nem muda senhas de contas já existentes. A senha enviada no chat **não foi colocada nos arquivos ou no GitHub**. Criar a conta real depende do acesso ao novo Supabase e de sua configuração; o projeto local não finge que essa etapa já ocorreu.

### Publicação e entrega

O endereço informado é `https://sunrise-auth-alpha.vercel.app`. Use-o em `SITE_URL`, nos redirecionamentos do Supabase e na configuração do cliente. As atualizações no GitHub podem disparar o redeploy automático da Vercel, mas o banco/variáveis precisam ser conectados separadamente.

Distribua somente os arquivos de `desktop/`, após configurar/testar o servidor. Preserve a pasta `dados` ao atualizar a ferramenta de alguém. Não envie o projeto do servidor nem Secret Keys ao cliente. O login direto exige licença ativa: o administrador pode gerar uma key para sua própria conta caso também queira usar o otimizador. Sair da conta invalida o token e mantém o vínculo do PC; somente o admin libera troca de computador.

Portal de licenças do SUNRISE TWEAKS, preparado para Vercel com Next.js e Supabase. Usa a logo original e a identidade preta, amarela e branca. Não é uma integração com o serviço comercial KeyAuth: é um sistema próprio da Sunrise.

## O que já existe

- Cadastro por e-mail/senha, confirmação de e-mail, login, recuperação e troca de senha.
- Área do cliente: resgate único da key, estado da licença e código temporário para vincular um PC.
- Administração: gerar até 25 keys por lote, validade após resgate, revogar licença e liberar troca de PC.
- Validade de 30 dias, 365 dias ou sem expiração. Keys completas aparecem somente após a geração.
- Keys e tokens com aleatoriedade criptográfica, armazenados no banco somente como hashes.
- Resgate e ativação protegidos por transações/locks, limites de tentativas persistentes e um PC por licença.
- RLS e permissões que impedem o acesso direto de usuários às tabelas e funções privilegiadas.
- Módulo PowerShell para integrar à ferramenta, com token local protegido por DPAPI e validação online.

O site ainda precisa de um projeto Supabase e das variáveis reais antes de aceitar contas. Sem configuração, a tela inicial apresenta a marca e informa que as contas ainda não estão liberadas. Não há banco falso nem login de administrador padrão.

## Publicar na Vercel

1. Crie um projeto Supabase novo. No SQL Editor, execute **uma vez** `supabase/setup.sql`. Não execute esse arquivo em um banco de outro produto sem revisar os nomes antes.
2. No Supabase, mantenha o provedor de autenticação Email ativado e a confirmação de e-mail habilitada. Configure um SMTP próprio para enviar e-mails aos clientes; o serviço de e-mail de teste pode ter limites/restrições.
3. Suba a pasta deste projeto para um repositório Git seu. Não inclua `node_modules`, `.next` ou arquivos `.env` reais. `package-lock.json` está incluído para fixar as dependências.
4. Importe o repositório na Vercel. Framework: **Next.js**. Diretório raiz: a pasta que contém este `package.json`. Node.js: **24.x**, ou uma versão compatível >=22. Install: `npm ci`. Build: `npm run build`.
5. Configure as variáveis abaixo. A Secret Key deve usar o tipo **Secret** e existir somente no servidor. Nunca use prefixo `NEXT_PUBLIC_` nela.
6. Faça o deploy. Defina a URL final em `SITE_URL` e faça redeploy quando alterar uma variável.
7. Em Supabase Auth > URL Configuration, defina Site URL como a mesma URL HTTPS e cadastre os destinos de redirecionamento para `/auth/confirm` e `/senha`.
8. Ajuste os dois templates de e-mail conforme a próxima seção.
9. Crie e confirme sua conta pelo site. Promova somente essa conta a administrador pelo SQL abaixo. Saia e entre novamente.

| Variável | Valor |
|---|---|
| `NEXT_PUBLIC_SUPABASE_URL` | URL do seu projeto Supabase |
| `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` | Publishable Key do Supabase |
| `SUPABASE_SECRET_KEY` | Secret Key do Supabase, somente servidor; a antiga Service Role também é compatível |
| `SITE_URL` | Origem HTTPS exata, sem caminho, por exemplo `https://sunrise-seu-projeto.vercel.app` |

`SITE_URL` é usado em redirecionamentos e proteção de origem. Abra o site pela URL configurada. Se quiser usar uma preview da Vercel, configure a URL correspondente naquele ambiente; não desative a proteção para contornar um erro.

## Templates de e-mail

No Supabase, edite Auth > Email Templates. Preserve a identidade desejada no conteúdo HTML e use estes destinos nos links:

**Confirm signup:**

```html
<a href="{{ .SiteURL }}/auth/confirm?token_hash={{ .TokenHash }}&type=email">Confirmar minha conta</a>
```

**Reset password:**

```html
<a href="{{ .SiteURL }}/auth/confirm?token_hash={{ .TokenHash }}&type=recovery">Redefinir minha senha</a>
```

O endpoint verifica o token e estabelece a sessão. O fluxo de recuperação abre `/senha`. Links inválidos ou expirados voltam ao início com aviso. O cadastro e a recuperação dependem da entrega de e-mail do seu Supabase/SMTP.

## Sua conta de administrador

Depois de cadastrar e confirmar SUA conta, substitua o e-mail abaixo e execute no SQL Editor do seu Supabase:

```sql
update auth.users
set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb)
    || '{"role":"admin"}'::jsonb
where lower(email) = lower('SEU-EMAIL-AQUI');
```

Confira que somente a conta correta foi atualizada. Saia/entre no site e acesse `/admin`.

Não existe "o primeiro cadastro vira admin". Usuários comuns não podem se promover. A autorização usa `app_metadata` retornado pela autenticação do servidor, não dados editáveis pelo usuário. Para remover acesso administrativo, retire a chave `role` de `raw_app_meta_data` no SQL Editor e revogue as sessões da conta em Auth.

## Fluxo de entrega ao cliente

1. Admin gera uma key e copia a key completa antes de sair da tela. Ela não poderá ser recuperada depois pelo banco; só o hash e os últimos caracteres ficam armazenados.
2. Cliente cria/confirma a conta, entra e resgata a key uma vez. A validade começa nesse resgate, quando aplicável.
3. Cliente gera um código para ativar seu PC. Expira em 5 minutos e é consumido uma vez. Gerar outro invalida o anterior.
4. A ferramenta integrada recebe o código e obtém um token para aquele PC/usuário Windows.
5. A ferramenta valida online a cada abertura. Licença revogada ou expirada é negada na próxima validação. Uma janela já aberta não é encerrada retroativamente.
6. Troca de PC: administrador usa **Liberar troca de PC**. O token anterior deixa de funcionar; o cliente gera outro código.

Um usuário pode ter mais de uma licença; cada uma admite um PC. Uma key já resgatada não é transferida para outra conta. Repetir o resgate na mesma conta é idempotente enquanto ela estiver ativa, para permitir recuperar respostas perdidas. Se a conta for removida do Supabase, a key já consumida não fica disponível para novo resgate.

## Integrar ao otimizador

Veja `integracao/COMO-INTEGRAR.txt`. Configure a URL HTTPS em `Sunrise-License.ps1`, copie o módulo junto ao otimizador e adicione a chamada de validação descrita no guia. Não coloque a Secret Key em nenhum arquivo distribuído.

O Sunrise 1.2 anterior não foi bloqueado automaticamente: primeiro publique e configure o servidor para evitar impedir seu próprio acesso. Nenhum ajuste ou teste do otimizador foi executado no seu PC nesta entrega.

Tokens locais são protegidos por DPAPI para o usuário Windows atual. O identificador é um hash de MachineGuid+SID; não é uma prova criptográfica de hardware, e clientes modificados podem falsificá-lo. O módulo requer internet e falha fechado se não conseguir validar. PowerShell é editável: alguém pode remover a chamada de licença. A validação em servidor controla o uso autorizado, mas não torna os arquivos invioláveis.

## Desenvolvimento e conferências

```sh
npm ci
cp .env.example .env.local
# preencha as variáveis do SEU projeto de desenvolvimento
npm run dev
```

No Windows, copie `.env.example` para `.env.local` pelo Explorador ou PowerShell. Use um Supabase separado para desenvolvimento. O site inicia em `http://127.0.0.1:3000`; configure esse endereço em `SITE_URL` local e nos redirecionamentos de desenvolvimento.

```sh
npm run build
npm run typecheck
node tests/licenses.mjs
```

O teste de licenças usa PostgreSQL/PGlite temporário em memória, sem conta Supabase e sem gravar no Windows. Confere SQL, resgate por duas contas, repetição idempotente, vínculo, código consumido, revogação, expiração, troca de PC, limite de tentativas e proibição de acesso direto. Não substitui o teste completo com e-mail, cookies e banco Supabase reais. Esse teste completo depende da configuração das suas contas.

## Operação

- Não distribua esta pasta de servidor aos clientes. Envie o otimizador e o módulo de licença com a URL pública, sem credenciais do banco.
- Use MFA na Vercel e no Supabase, e limite quem acessa as variáveis e o SQL Editor.
- A revogação é intencionalmente de mão única no painel. Se precisar corrigir uma revogação, faça isso administrativamente no banco, após conferir a licença.
- O registro de limites de tentativas não é apagado automaticamente. Pode limpar periodicamente janelas antigas com `delete from public.sunrise_limits where resets_at < now() - interval '2 days';`. Use o SQL Editor ou configure uma rotina no seu banco.
- A página `/privacidade` explica os dados usados tecnicamente. Acrescente os dados de contato, identificação do responsável e as políticas comerciais que você definir antes da distribuição ao público.
- Este projeto não inclui pagamentos, loja, envio automático de keys ou dependência do produto comercial KeyAuth.

## Referências

- [Supabase SSR](https://supabase.com/docs/guides/auth/server-side/creating-a-client)
- [Supabase e Next.js](https://supabase.com/docs/guides/auth/server-side/nextjs)
- [Next.js](https://nextjs.org/docs/app/getting-started/installation)
- [Variáveis Secret na Vercel](https://vercel.com/changelog/environment-variables-now-use-config-and-secret-types)
