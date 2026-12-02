// Credenciais recebidas SOMENTE pelo stdin, nunca por argumento ou arquivo fonte.
import { createClient } from '@supabase/supabase-js';
const chunks=[];for await(const chunk of process.stdin)chunks.push(chunk);
const input=JSON.parse(Buffer.concat(chunks).toString('utf8'));
const url=process.env.NEXT_PUBLIC_SUPABASE_URL,key=process.env.SUPABASE_SECRET_KEY;
const email=process.env.ADMIN_EMAIL,username=process.env.ADMIN_LOGIN;
if(!url||!key||!email||!username)throw Error('Configure as variaveis de servidor e o alias antes de criar o administrador.');
if(typeof input.password!=='string'||input.password.length<12||input.password.length>128)throw Error('A senha deve ter de 12 a 128 caracteres.');
const db=createClient(url,key,{auth:{persistSession:false,autoRefreshToken:false}});
const {data,error}=await db.auth.admin.createUser({email,password:input.password,email_confirm:true,app_metadata:{role:'admin'},user_metadata:{username}});
if(error)throw Error('Nao foi possivel criar. Confira a configuracao e se a conta ja existe. Nenhuma conta existente foi promovida ou teve sua senha alterada.');
input.password='';
console.log('Administrador criado: '+username+' | id='+data.user.id);
