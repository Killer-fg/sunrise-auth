'use client';
import Link from 'next/link';
import {useState,useEffect}from'react';
import{usePathname}from'next/navigation';
export function SiteNavigation(){const path=usePathname(),[hash,setHash]=useState('');useEffect(()=>{const update=()=>setHash(location.hash);update();addEventListener('hashchange',update);return()=>removeEventListener('hashchange',update);},[]);const links=[['Início',''],['Time Fortnite','#time'],['Otimização','#otimizacao'],['Loja','#loja'],['Contato','#contato']];return <nav className="esports-nav" aria-label="Principal">{links.map(([name,value])=><Link key={name} className={path==='/'&&hash===value?'is-current':''} href={'/'+value} onClick={()=>setHash(value)}>{name}</Link>)}</nav>;}
