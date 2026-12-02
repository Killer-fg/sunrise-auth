import { NextResponse } from 'next/server';
export async function POST(){return NextResponse.json({error:'Clientes não precisam de conta. Atualize o aplicativo e ative com sua key.'},{status:410,headers:{'Cache-Control':'no-store'}});}
