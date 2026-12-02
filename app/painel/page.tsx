import { redirect } from 'next/navigation';
import { configured,sessionClient } from '@/lib/supabase';
export const dynamic='force-dynamic';
export default async function LegacyPanel(){if(configured()){const auth=await sessionClient();const {data}=await auth.auth.getUser();if(data.user?.app_metadata?.role==='admin')redirect('/admin');}redirect('/');}
