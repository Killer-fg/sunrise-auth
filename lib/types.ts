export type License={id:string;key_hint:string;label:string;account_id:string|null;redeemed_at:string|null;expires_at:string|null;revoked_at:string|null;duration_days:number|null;created_at:string};
export function licenseStatus(l:License){return l.revoked_at?'Revogada':l.expires_at&&new Date(l.expires_at).getTime()<=Date.now()?'Expirada':l.redeemed_at?'Ativa':'Aguardando resgate';}
export function date(value:string|null){return value?new Intl.DateTimeFormat('pt-BR',{dateStyle:'medium',timeZone:'America/Sao_Paulo'}).format(new Date(value)):'Sem expiração';}
